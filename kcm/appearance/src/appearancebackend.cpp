// SPDX-License-Identifier: MIT
#include "appearancebackend.h"

#include <QElapsedTimer>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonValue>
#include <QStandardPaths>
#include <QtMath>

#include <cmath>
#include <functional>

namespace
{
// Ordem de exibicao das cores de destaque (decisao do dono: azul, violeta, rosa, verde,
// laranja). Os nomes e as cores vem de design/tokens.json; aqui so a ordem.
const QStringList kAccentOrder = {
    QStringLiteral("blue"),
    QStringLiteral("violet"),
    QStringLiteral("pink"),
    QStringLiteral("green"),
    QStringLiteral("orange"),
};

QString modeKey(bool dark)
{
    return dark ? QStringLiteral("dark") : QStringLiteral("light");
}

QColor hexOf(const QJsonValue &mode)
{
    const QColor color(mode.toObject().value(QLatin1String("hex")).toString());
    return color;
}
} // namespace

AppearanceBackend::AppearanceBackend(QString program, int undoTimeoutMs, QObject *parent)
    : QObject(parent)
    , m_program(std::move(program))
    , m_undoTimeoutMs(undoTimeoutMs)
{
    // Mesmo caminho do CLI (danos-appearance): so leitura aqui.
    m_tokensPath = qEnvironmentVariable("DANOS_TOKENS", QStringLiteral("/usr/share/danos/tokens.json"));

    m_cliTimer.setSingleShot(true);
    connect(&m_cliTimer, &QTimer::timeout, this, &AppearanceBackend::onCliTimeout);
    m_expire.setSingleShot(true);
    m_tick.setInterval(1000);
    // Sem escolha em 10 s, reverte (decisao do dono, ADR 0005).
    connect(&m_expire, &QTimer::timeout, this, &AppearanceBackend::revert);
    connect(&m_tick, &QTimer::timeout, this, [this] { Q_EMIT undoChanged(); });
}

AppearanceBackend::~AppearanceBackend()
{
    m_cliTimer.stop();
    m_expire.stop();
    m_tick.stop();
    // Comando em curso: o estado real do CLI e incerto.
    const bool uncertain = (m_process != nullptr) || m_busy;
    if (m_process) {
        m_process->disconnect(this);
        m_process->kill();
        m_process->waitForFinished(1000);
        delete m_process;
        m_process = nullptr;
    }
    if (!m_undoActive) {
        return;
    }
    // Pagina fechada sem Manter nem Reverter: vale a decisao do dono (reverter sem escolha).
    // Sem laco de eventos aqui, entao roda em sequencia, cada comando com limite de tempo.
    const QList<QStringList> commands = uncertain ? allCommandsFor(m_snapshot) : commandsFor(m_state, m_snapshot);
    // O limite vale para o conjunto dos comandos do Reverter (mais ate 1,5 s para encerrar um comando em curso).
    QElapsedTimer budget;
    budget.start();
    for (const QStringList &args : commands) {
        const int left = kShutdownRevertMs - static_cast<int>(budget.elapsed());
        if (left <= 0) {
            break;
        }
        QProcess process;
        process.start(m_program, args);
        if (!process.waitForFinished(left)) {
            process.kill();
            process.waitForFinished(500);
            break;
        }
    }
}

int AppearanceBackend::blurLevel() const
{
    int best = 0;
    for (int i = 1; i < 3; ++i) {
        if (std::abs(kBlurLevels[i] - m_state.blurStrength) < std::abs(kBlurLevels[best] - m_state.blurStrength)) {
            best = i;
        }
    }
    return best;
}

int AppearanceBackend::undoSecondsLeft() const
{
    if (!m_undoActive) {
        return 0;
    }
    // Com a janela pausada (CLI aplicando uma mudanca) a contagem recomeca cheia.
    // O QTimer pode devolver um pouco mais que o intervalo logo apos iniciar: limita a ele.
    const int ms = m_expire.isActive() ? qMin(m_expire.remainingTime(), m_undoTimeoutMs) : m_undoTimeoutMs;
    return qCeil(ms / 1000.0);
}

bool AppearanceBackend::parseStatus(const QString &output, State &state, bool *autoBlurDisabled)
{
    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(output.trimmed().toUtf8(), &parseError);
    if (parseError.error != QJsonParseError::NoError || !doc.isObject()) {
        return false;
    }
    const QJsonObject obj = doc.object();
    const QJsonValue version = obj.value(QLatin1String("version"));
    const QJsonValue theme = obj.value(QLatin1String("theme"));
    const QJsonValue blur = obj.value(QLatin1String("blur"));
    const QJsonValue accent = obj.value(QLatin1String("accent"));
    const QJsonValue strength = obj.value(QLatin1String("blur_strength"));
    // Versao 1 do formato; outra versao significa que o CLI mudou de forma incompativel.
    if (!version.isDouble() || version.toInt() != 1 || !strength.isDouble()) {
        return false;
    }
    const QString themeValue = theme.toString();
    const QString blurValue = blur.toString();
    const QString accentValue = accent.toString();
    const int strengthValue = strength.toInt();
    if ((themeValue != QLatin1String("dark") && themeValue != QLatin1String("light"))
        || (blurValue != QLatin1String("on") && blurValue != QLatin1String("off"))
        || accentValue.isEmpty() || strengthValue < 1 || strengthValue > 15) {
        return false;
    }
    state.dark = (themeValue == QLatin1String("dark"));
    state.glass = (blurValue == QLatin1String("on"));
    state.accent = accentValue;
    state.blurStrength = strengthValue;
    if (autoBlurDisabled) {
        // Campo aditivo: um CLI sem ele conta como false.
        *autoBlurDisabled = obj.value(QLatin1String("auto_blur_disabled")).toBool(false);
    }
    return true;
}

QList<QStringList> AppearanceBackend::commandsFor(const State &from, const State &to)
{
    QList<QStringList> commands;
    if (from.dark != to.dark) {
        commands.append({to.dark ? QStringLiteral("dark") : QStringLiteral("light")});
    }
    if (from.glass != to.glass) {
        commands.append({QStringLiteral("blur"), to.glass ? QStringLiteral("on") : QStringLiteral("off")});
    }
    if (from.accent != to.accent) {
        commands.append({QStringLiteral("accent"), to.accent});
    }
    if (from.blurStrength != to.blurStrength) {
        commands.append({QStringLiteral("blur-strength"), QString::number(to.blurStrength)});
    }
    return commands;
}

QList<QStringList> AppearanceBackend::allCommandsFor(const State &to)
{
    return {
        {to.dark ? QStringLiteral("dark") : QStringLiteral("light")},
        {QStringLiteral("blur"), to.glass ? QStringLiteral("on") : QStringLiteral("off")},
        {QStringLiteral("accent"), to.accent},
        {QStringLiteral("blur-strength"), QString::number(to.blurStrength)},
    };
}

void AppearanceBackend::loadTokens()
{
    m_colors.clear();
    m_radius.clear();
    QStringList accents;
    QFile file(m_tokensPath);
    if (file.open(QIODevice::ReadOnly)) {
        const QJsonObject root = QJsonDocument::fromJson(file.readAll()).object();
        const QJsonObject colors = root.value(QLatin1String("color")).toObject();
        const QJsonObject variants = root.value(QLatin1String("accent-variants")).toObject();
        for (const bool dark : {true, false}) {
            const QString mode = modeKey(dark);
            for (auto it = colors.begin(); it != colors.end(); ++it) {
                const QColor color = hexOf(it.value().toObject().value(mode));
                if (color.isValid()) {
                    m_colors.insert(mode + QLatin1Char('/') + it.key(), color);
                }
            }
            for (const QString &name : kAccentOrder) {
                const QColor color = hexOf(variants.value(name).toObject().value(mode));
                if (color.isValid()) {
                    m_colors.insert(mode + QLatin1String("/accent:") + name, color);
                }
            }
        }
        for (const QString &name : kAccentOrder) {
            if (m_colors.contains(modeKey(true) + QLatin1String("/accent:") + name)
                && m_colors.contains(modeKey(false) + QLatin1String("/accent:") + name)) {
                accents.append(name);
            }
        }
        const QJsonObject radius = root.value(QLatin1String("radius")).toObject();
        for (auto it = radius.begin(); it != radius.end(); ++it) {
            m_radius.insert(it.key(), it.value().toInt());
        }
    }
    m_accents = accents;
    Q_EMIT tokensChanged();
}

QColor AppearanceBackend::tokenColor(const QString &name, bool dark) const
{
    return m_colors.value(modeKey(dark) + QLatin1Char('/') + name);
}

QColor AppearanceBackend::accentColor(const QString &name, bool dark) const
{
    return m_colors.value(modeKey(dark) + QLatin1String("/accent:") + name);
}

int AppearanceBackend::tokenRadius(const QString &name) const
{
    return m_radius.value(name, 0);
}

void AppearanceBackend::refresh()
{
    loadTokens();
    run(Op::Refresh, {{QStringLiteral("status"), QStringLiteral("--json")}}, m_state);
}

void AppearanceBackend::change(const std::function<void(State &)> &edit)
{
    // Durante um Desfazer ou a primeira leitura nao ha o que mudar.
    if (!m_loaded || (m_busy && m_op != Op::Change)) {
        return;
    }
    State candidate = m_busy ? (m_hasPending ? m_pending : m_target) : m_state;
    edit(candidate);
    if (m_busy) {
        // Serializa: so o ultimo valor de cada campo sobrevive; as intermediarias somem.
        m_hasPending = (candidate != m_target);
        m_pending = candidate;
        return;
    }
    if (candidate == m_state) {
        return;
    }
    run(Op::Change, commandsFor(m_state, candidate), candidate);
}

void AppearanceBackend::setDark(bool dark)
{
    change([dark](State &s) { s.dark = dark; });
}

void AppearanceBackend::setGlass(bool glass)
{
    // RF14: sem aceleracao 3D o vidro fica desligado; nao ha como ligar daqui.
    if (glass && glassBlocked()) {
        return;
    }
    change([glass](State &s) { s.glass = glass; });
}

void AppearanceBackend::setAccent(const QString &name)
{
    if (!m_accents.contains(name)) {
        return;
    }
    change([name](State &s) { s.accent = name; });
}

void AppearanceBackend::setBlurLevel(int level)
{
    // Nenhum valor fora de 4, 8 e 12 chega ao CLI. Com o vidro desligado nao ha o que ajustar.
    if (level < 0 || level > 2) {
        return;
    }
    change([level](State &s) {
        if (s.glass) {
            s.blurStrength = kBlurLevels[level];
        }
    });
}

void AppearanceBackend::keep()
{
    if (m_busy || !m_undoActive) {
        return;
    }
    stopUndoWindow();
}

void AppearanceBackend::revert()
{
    if (m_busy || !m_undoActive) {
        return;
    }
    const QList<QStringList> commands = commandsFor(m_state, m_snapshot);
    if (commands.isEmpty()) {
        stopUndoWindow();
        return;
    }
    run(Op::Revert, commands, m_snapshot);
}

void AppearanceBackend::clearError()
{
    setError(QString(), QString());
}

void AppearanceBackend::run(Op op, const QList<QStringList> &commands, const State &target)
{
    if (m_busy) {
        return;
    }
    // Um refresh que falha nao apaga o erro de uma acao anterior; as acoes limpam.
    if (op != Op::Refresh) {
        setError(QString(), QString());
    }
    if (op == Op::Change) {
        // Guarda o ponto de partida da primeira mudanca: Reverter volta a ele.
        if (!m_undoActive) {
            m_snapshot = m_state;
            m_undoActive = true;
            Q_EMIT undoChanged();
        }
    }
    if (op != Op::Refresh) {
        pauseUndoWindow();
    }
    m_op = op;
    m_queue = commands;
    m_commandsDone = 0;
    m_target = target;
    m_hasPending = false;
    setBusy(true);
    startNext();
}

void AppearanceBackend::startNext()
{
    if (m_queue.isEmpty()) {
        finishOk();
        return;
    }
    const QStringList args = m_queue.takeFirst();
    m_process = new QProcess(this);
    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            fail(QStringLiteral("cli-missing"), m_program);
        }
    });
    connect(m_process, &QProcess::finished, this, &AppearanceBackend::onFinished);
    m_process->start(m_program, args);
    m_cliTimer.start(m_cliTimeoutMs);
}

void AppearanceBackend::onCliTimeout()
{
    if (!m_process) {
        return;
    }
    // CLI travado: encerra o processo (sem esperar o sinal finished) e trata como falha.
    m_process->disconnect(this);
    m_process->kill();
    m_process->waitForFinished(500);
    fail(QStringLiteral("cli-timeout"), m_program);
}

void AppearanceBackend::onFinished(int exitCode, QProcess::ExitStatus status)
{
    m_cliTimer.stop();
    QProcess *process = m_process;
    if (!process) {
        return;
    }
    const QString out = QString::fromUtf8(process->readAllStandardOutput());
    const QString err = QString::fromUtf8(process->readAllStandardError()).trimmed();
    if (status != QProcess::NormalExit || exitCode != 0) {
        fail(QStringLiteral("cli-failed"), err);
        return;
    }
    process->deleteLater();
    m_process = nullptr;
    ++m_commandsDone;

    if (m_op == Op::Refresh) {
        State parsed;
        bool autoDisabled = false;
        if (!parseStatus(out, parsed, &autoDisabled)) {
            fail(QStringLiteral("bad-status"), out.trimmed());
            return;
        }
        m_target = parsed;
        // RF14: o CLI diz que o vidro esta desligado por falta de 3D; nao ha como ligar daqui.
        m_glassBlocked = autoDisabled && !parsed.glass;
    }
    startNext();
}

void AppearanceBackend::finishOk()
{
    switch (m_op) {
    case Op::Refresh:
        m_loaded = true;
        setState(m_target);
        // Uma leitura depois de falha parcial deixa a janela pausada: retoma ou fecha.
        if (m_undoActive && !m_expire.isActive()) {
            resumeOrCloseUndoWindow();
        }
        break;
    case Op::Change:
        setState(m_target);
        if (m_hasPending && m_pending != m_state) {
            // Mudanca pedida durante a anterior: aplica o resultado final e reinicia a janela depois.
            const State next = m_pending;
            m_hasPending = false;
            m_op = Op::Change;
            m_queue = commandsFor(m_state, next);
            m_commandsDone = 0;
            m_target = next;
            startNext();
            return;
        }
        m_hasPending = false;
        startUndoWindow();
        break;
    case Op::Revert:
        setState(m_target);
        stopUndoWindow();
        break;
    }
    setBusy(false);
}

void AppearanceBackend::fail(const QString &kind, const QString &detail)
{
    m_cliTimer.stop();
    if (m_process) {
        m_process->disconnect(this);
        m_process->deleteLater();
        m_process = nullptr;
    }
    m_queue.clear();
    m_hasPending = false;
    const Op op = m_op;
    setError(kind, detail);
    setBusy(false);
    // A interface volta ao valor real, desfazendo o gesto que falhou.
    Q_EMIT stateChanged();
    if (op == Op::Revert) {
        // Pode ter aplicado so metade: fecha a janela e le o estado real.
        stopUndoWindow();
        refresh();
    } else if (op == Op::Change && m_undoActive) {
        if (m_commandsDone > 0 || kind == QLatin1String("cli-timeout")) {
            // Parte dos comandos pode ter sido aplicada (ou o CLI travou no meio de um): o motor nao sabe o
            // estado real. Le de novo;
            // a janela retoma (ou fecha) quando a leitura terminar.
            refresh();
        } else {
            resumeOrCloseUndoWindow();
        }
    } else if (op == Op::Refresh && m_undoActive && !m_expire.isActive()) {
        // A releitura depois de uma falha parcial tambem falhou: sem o CLI nao ha como reverter.
        stopUndoWindow();
    }
}

void AppearanceBackend::setBusy(bool busy)
{
    if (m_busy != busy) {
        m_busy = busy;
        Q_EMIT busyChanged();
    }
}

void AppearanceBackend::setError(const QString &kind, const QString &detail)
{
    if (m_error != kind || m_errorDetail != detail) {
        m_error = kind;
        m_errorDetail = detail;
        Q_EMIT errorChanged();
    }
}

void AppearanceBackend::setState(const State &state)
{
    // Sempre avisa: a interface precisa voltar ao valor real se a acao falhou.
    m_state = state;
    Q_EMIT stateChanged();
}

void AppearanceBackend::startUndoWindow()
{
    m_undoActive = true;
    m_expire.start(m_undoTimeoutMs);
    m_tick.start();
    Q_EMIT undoChanged();
}

void AppearanceBackend::resumeOrCloseUndoWindow()
{
    // Se nada difere do ponto de partida, nao ha o que reverter; senao o estado atual segue em teste
    // e a contagem recomeca.
    if (m_state == m_snapshot) {
        stopUndoWindow();
    } else {
        startUndoWindow();
    }
}

void AppearanceBackend::pauseUndoWindow()
{
    m_expire.stop();
    m_tick.stop();
}

void AppearanceBackend::stopUndoWindow()
{
    m_expire.stop();
    m_tick.stop();
    if (m_undoActive) {
        m_undoActive = false;
        Q_EMIT undoChanged();
    }
}
