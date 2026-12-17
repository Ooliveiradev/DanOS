// SPDX-License-Identifier: MIT
#include "appearancebackend.h"

#include <QtMath>

AppearanceBackend::AppearanceBackend(QString program, int undoTimeoutMs, QObject *parent)
    : QObject(parent)
    , m_program(std::move(program))
    , m_undoTimeoutMs(undoTimeoutMs)
{
    m_expire.setSingleShot(true);
    m_tick.setInterval(1000);
    connect(&m_expire, &QTimer::timeout, this, &AppearanceBackend::stopUndoWindow);
    connect(&m_tick, &QTimer::timeout, this, [this] { Q_EMIT undoChanged(); });
}

int AppearanceBackend::undoSecondsLeft() const
{
    if (!m_undoActive) {
        return 0;
    }
    return qCeil(m_expire.remainingTime() / 1000.0);
}

bool AppearanceBackend::parseStatus(const QString &output, State &state)
{
    bool haveTheme = false;
    bool haveGlass = false;
    State parsed;
    const QStringList lines = output.split(QLatin1Char('\n'));
    for (const QString &raw : lines) {
        const QString line = raw.trimmed();
        // O CLI imprime "Tema: dark|light" e "Vidro fosco: on|off".
        if (line.startsWith(QLatin1String("Tema:"))) {
            const QString value = line.mid(5).trimmed();
            if (value == QLatin1String("dark") || value == QLatin1String("light")) {
                parsed.dark = (value == QLatin1String("dark"));
                haveTheme = true;
            }
        } else if (line.startsWith(QLatin1String("Vidro fosco:"))) {
            const QString value = line.mid(12).trimmed();
            if (value == QLatin1String("on") || value == QLatin1String("off")) {
                parsed.glass = (value == QLatin1String("on"));
                haveGlass = true;
            }
        }
    }
    if (!haveTheme || !haveGlass) {
        return false;
    }
    state = parsed;
    return true;
}

void AppearanceBackend::refresh()
{
    run(Op::Refresh, {{QStringLiteral("status")}}, m_state);
}

void AppearanceBackend::setDark(bool dark)
{
    if (m_busy || dark == m_state.dark) {
        return;
    }
    State target = m_state;
    target.dark = dark;
    run(Op::Change, {{dark ? QStringLiteral("dark") : QStringLiteral("light")}}, target);
}

void AppearanceBackend::setGlass(bool glass)
{
    if (m_busy || glass == m_state.glass) {
        return;
    }
    State target = m_state;
    target.glass = glass;
    run(Op::Change, {{QStringLiteral("blur"), glass ? QStringLiteral("on") : QStringLiteral("off")}}, target);
}

void AppearanceBackend::undo()
{
    if (m_busy || !m_undoActive) {
        return;
    }
    QList<QStringList> commands;
    if (m_snapshot.dark != m_state.dark) {
        commands.append({m_snapshot.dark ? QStringLiteral("dark") : QStringLiteral("light")});
    }
    if (m_snapshot.glass != m_state.glass) {
        commands.append({QStringLiteral("blur"), m_snapshot.glass ? QStringLiteral("on") : QStringLiteral("off")});
    }
    if (commands.isEmpty()) {
        stopUndoWindow();
        return;
    }
    run(Op::Undo, commands, m_snapshot);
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
    m_op = op;
    m_queue = commands;
    m_target = target;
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
}

void AppearanceBackend::onFinished(int exitCode, QProcess::ExitStatus status)
{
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

    if (m_op == Op::Refresh) {
        State parsed;
        if (!parseStatus(out, parsed)) {
            fail(QStringLiteral("bad-status"), out.trimmed());
            return;
        }
        m_target = parsed;
    }
    startNext();
}

void AppearanceBackend::finishOk()
{
    switch (m_op) {
    case Op::Refresh:
        m_loaded = true;
        setState(m_target);
        break;
    case Op::Change:
        // Mantem o ponto de partida da primeira mudanca: Desfazer volta a ele.
        if (!m_undoActive) {
            m_snapshot = m_state;
        }
        setState(m_target);
        startUndoWindow();
        break;
    case Op::Undo:
        setState(m_target);
        stopUndoWindow();
        break;
    }
    setBusy(false);
}

void AppearanceBackend::fail(const QString &kind, const QString &detail)
{
    if (m_process) {
        m_process->disconnect(this);
        m_process->deleteLater();
        m_process = nullptr;
    }
    m_queue.clear();
    const Op op = m_op;
    setError(kind, detail);
    setBusy(false);
    // A interface volta ao valor real, desfazendo o gesto que falhou.
    Q_EMIT stateChanged();
    if (op == Op::Undo) {
        // Pode ter aplicado so metade: fecha a janela e le o estado real.
        stopUndoWindow();
        refresh();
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

void AppearanceBackend::stopUndoWindow()
{
    m_expire.stop();
    m_tick.stop();
    if (m_undoActive) {
        m_undoActive = false;
        Q_EMIT undoChanged();
    }
}
