// SPDX-License-Identifier: MIT
#include "privacybackend.h"

#include "dpkgstatus.h"

#include <QDebug>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QLocale>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTimer>
#include <QVariantMap>
#include <optional>

namespace
{
std::optional<PrivacyBackend::Config> &testingConfig()
{
    static std::optional<PrivacyBackend::Config> value;
    return value;
}

// Lista de textos nao vazios; ok vira false se algo no valor nao e isso.
QStringList toStrings(const QJsonValue &value, bool *ok)
{
    QStringList out;
    if (!value.isArray()) {
        *ok = false;
        return out;
    }
    for (const QJsonValue &v : value.toArray()) {
        if (!v.isString() || v.toString().isEmpty()) {
            *ok = false;
            return {};
        }
        out << v.toString();
    }
    return out;
}

// Comando sem shell: o programa e so um nome (procurado no PATH), e nenhum argumento tem quebra de linha ou NUL.
bool validArgv(const QStringList &argv)
{
    static const QRegularExpression program(QStringLiteral("^[a-z0-9][a-z0-9._-]*$"));
    if (argv.isEmpty() || !program.match(argv.first()).hasMatch()) {
        return false;
    }
    for (const QString &arg : argv) {
        if (arg.contains(QLatin1Char('\n')) || arg.contains(QLatin1Char('\r')) || arg.contains(QChar(0))) {
            return false;
        }
    }
    return true;
}

QStringList lowered(const QStringList &list)
{
    QStringList out;
    for (const QString &s : list) {
        out << s.toLower();
    }
    return out;
}

// Valor de `key` no texto de um arquivo de configuracao (KEY=valor ou key: valor); o ultimo vale, como no shell.
bool findKey(QFile *file, const QString &key, const QString &separator, QString *value)
{
    bool found = false;
    while (!file->atEnd()) {
        const QString line = QString::fromUtf8(file->readLine()).trimmed();
        if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) {
            continue;
        }
        const int at = line.indexOf(separator);
        if (at <= 0 || line.left(at).trimmed() != key) {
            continue;
        }
        QString v = line.mid(at + 1).trimmed();
        if (v.startsWith(QLatin1Char('"')) || v.startsWith(QLatin1Char('\''))) {
            const int end = v.indexOf(v.at(0), 1);
            v = end > 0 ? v.mid(1, end - 1) : v.mid(1);
        } else {
            const int hash = v.indexOf(QLatin1String(" #"));
            if (hash >= 0) {
                v = v.left(hash).trimmed();
            }
        }
        *value = v;
        found = true;
    }
    return found;
}
} // namespace

PrivacyBackend::Config PrivacyBackend::defaultConfig()
{
    if (testingConfig()) {
        return *testingConfig();
    }
    Config c;
    // O recurso do modulo QML: data/coletores.json (CMakeLists.txt, RESOURCES).
    c.collectorsFile = QStringLiteral(":/qt/qml/Danos/Settings/data/coletores.json");
    c.dpkgStatus = QStringLiteral("/var/lib/dpkg/status");
    c.pkexec = QStringLiteral("/usr/bin/pkexec");
#ifdef DANOS_PRIVACY_HELPER_PATH
    c.helper = QStringLiteral(DANOS_PRIVACY_HELPER_PATH);
#endif
    return c;
}

void PrivacyBackend::useForTesting(const Config &config)
{
    testingConfig() = config;
}

void PrivacyBackend::resetForTesting()
{
    testingConfig().reset();
}

PrivacyBackend::PrivacyBackend(QObject *parent)
    : PrivacyBackend(defaultConfig(), parent)
{
}

PrivacyBackend::PrivacyBackend(const Config &config, QObject *parent)
    : QObject(parent)
    , m_config(config)
{
    m_available = load();
    if (m_available) {
        startRead();
    }
}

PrivacyBackend::~PrivacyBackend()
{
    // Os processos de leitura e de desligamento morrem com a pagina. O auxiliar (pkexec) nao e filho daqui: segue ate o fim.
    const auto processes = findChildren<QProcess *>();
    for (QProcess *p : processes) {
        p->disconnect();
        if (p->state() != QProcess::NotRunning) {
            p->kill();
            p->waitForFinished(1000);
        }
    }
}

bool PrivacyBackend::load()
{
    QFile f(m_config.collectorsFile);
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning().noquote() << "danos-settings: privacy: could not read" << m_config.collectorsFile;
        return false;
    }
    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &parseError);
    const QJsonObject root = doc.object();
    if (parseError.error != QJsonParseError::NoError || root.value(QLatin1String("version")).toInt() != 1
        || !root.value(QLatin1String("collectors")).isArray()) {
        qWarning() << "danos-settings: privacy: unsupported coletores.json";
        return false;
    }
    QSet<QString> seen;
    for (const QJsonValue &entry : root.value(QLatin1String("collectors")).toArray()) {
        const QJsonObject obj = entry.toObject();
        Collector c;
        c.id = obj.value(QLatin1String("id")).toString();
        c.name = obj.value(QLatin1String("name")).toObject();
        c.sends = obj.value(QLatin1String("sends")).toObject();
        c.package = obj.value(QLatin1String("package")).toString();
        c.isoDefault = obj.value(QLatin1String("isoDefault")).toString();
        c.needsAdmin = obj.value(QLatin1String("needsAdmin")).toBool();
        const QJsonObject read = obj.value(QLatin1String("read")).toObject();
        bool ok = true;
        if (read.contains(QLatin1String("argv"))) {
            c.readArgv = toStrings(read.value(QLatin1String("argv")), &ok);
        } else {
            c.readFiles << read.value(QLatin1String("file")).toString();
            if (read.contains(QLatin1String("fallbackFile"))) {
                c.readFiles << read.value(QLatin1String("fallbackFile")).toString();
            }
            c.key = read.value(QLatin1String("key")).toString();
            if (read.contains(QLatin1String("separator"))) {
                c.separator = read.value(QLatin1String("separator")).toString();
            }
            c.missing = read.value(QLatin1String("missing")).toString();
            ok = ok && !c.key.isEmpty() && !c.readFiles.contains(QString()) && (c.separator == QLatin1String("=") || c.separator == QLatin1String(":"));
        }
        c.on = lowered(toStrings(read.value(QLatin1String("on")), &ok));
        c.off = lowered(toStrings(read.value(QLatin1String("off")), &ok));
        c.disableArgv = toStrings(obj.value(QLatin1String("disable")).toObject().value(QLatin1String("argv")), &ok);
        const bool readArgvOk = c.readArgv.isEmpty() || validArgv(c.readArgv);
        const bool valid = ok && !c.id.isEmpty() && !seen.contains(c.id) && !c.name.isEmpty() && !c.sends.isEmpty() && !c.package.isEmpty()
            && !c.on.isEmpty() && !c.off.isEmpty() && readArgvOk && validArgv(c.disableArgv) && (c.readArgv.isEmpty() == !c.readFiles.isEmpty());
        if (!valid) {
            qWarning().noquote() << "danos-settings: privacy: invalid collector" << c.id;
            m_items.clear();
            return false;
        }
        seen.insert(c.id);
        m_items << c;
    }
    if (m_items.isEmpty()) {
        qWarning() << "danos-settings: privacy: empty list of collectors";
        return false;
    }
    return true;
}

QVariantList PrivacyBackend::collectors() const
{
    const QString language = QLocale().name().startsWith(QLatin1String("pt")) ? QStringLiteral("pt-BR") : QStringLiteral("en-US");
    QVariantList out;
    for (const Collector &c : m_items) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), c.id);
        m.insert(QStringLiteral("name"), c.name.value(language).toString());
        m.insert(QStringLiteral("sends"), c.sends.value(language).toString());
        m.insert(QStringLiteral("isoDefault"), c.isoDefault);
        m.insert(QStringLiteral("needsAdmin"), c.needsAdmin);
        m.insert(QStringLiteral("state"), c.state);
        m.insert(QStringLiteral("result"), c.result);
        out << m;
    }
    return out;
}

bool PrivacyBackend::canDisableAll() const
{
    if (!m_available || m_reading || m_busy) {
        return false;
    }
    for (const Collector &c : m_items) {
        if (c.state == QLatin1String("on") || c.state == QLatin1String("unknown")) {
            return true;
        }
    }
    return false;
}

QProcess *PrivacyBackend::makeProcess(const QString &program, const QStringList &args)
{
    auto *p = new QProcess(this);
    p->setProgram(program);
    p->setArguments(args);
    // Saida de texto estavel: as palavras de estado do systemctl e do kreadconfig nao dependem do idioma, mas nao custa fixar.
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("LC_ALL"), QStringLiteral("C"));
    p->setProcessEnvironment(env);
    p->setStandardInputFile(QProcess::nullDevice());
    p->setStandardErrorFile(QProcess::nullDevice());
    return p;
}

void PrivacyBackend::refresh()
{
    if (!m_available || m_reading || m_busy) {
        return;
    }
    startRead();
}

void PrivacyBackend::startRead()
{
    m_reading = true;
    // O 1 e uma guarda: uma falha de partida pode concluir um processo antes de os outros comecarem.
    m_pending = 1;
    for (int i = 0; i < m_items.size(); ++i) {
        if (!m_items.at(i).readArgv.isEmpty()) {
            startProbe(i);
        } else {
            m_items[i].state = fileState(m_items.at(i));
        }
    }
    Q_EMIT changed();
    if (--m_pending == 0) {
        finishRead();
    }
}

void PrivacyBackend::finishRead()
{
    m_reading = false;
    if (m_busy) {
        computeResults();
        m_busy = false;
    }
    Q_EMIT changed();
}

void PrivacyBackend::startProbe(int index)
{
    const QString program = QStandardPaths::findExecutable(m_items.at(index).readArgv.first());
    if (program.isEmpty()) {
        conclude(index, QString());
        return;
    }
    QProcess *p = makeProcess(program, m_items.at(index).readArgv.mid(1));
    ++m_pending;
    connect(p, &QProcess::finished, this, [this, index, p](int, QProcess::ExitStatus status) {
        // So a saida importa: systemctl is-enabled sai com codigo diferente de zero para "disabled". Morto por sinal = sem leitura.
        probeDone(index, p, status == QProcess::NormalExit ? QString::fromUtf8(p->readAllStandardOutput()).section(QLatin1Char('\n'), 0, 0) : QString());
    });
    connect(p, &QProcess::errorOccurred, this, [this, index, p](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            probeDone(index, p, QString());
        }
    });
    QTimer::singleShot(m_config.probeTimeoutMs, p, [p]() {
        if (p->state() != QProcess::NotRunning) {
            p->kill();
        }
    });
    p->start();
}

void PrivacyBackend::probeDone(int index, QProcess *process, const QString &line)
{
    if (process->property("done").toBool()) {
        return;
    }
    process->setProperty("done", true);
    process->deleteLater();
    conclude(index, line);
    if (--m_pending == 0) {
        finishRead();
    }
}

// Estado a partir da saida do programa de leitura: so o que o coletores.json lista como on ou off vale; o resto e "unknown",
// a menos que o pacote nem esteja instalado ("absent").
void PrivacyBackend::conclude(int index, const QString &line)
{
    Collector &c = m_items[index];
    const QString value = line.trimmed().toLower();
    if (!value.isEmpty() && c.on.contains(value)) {
        c.state = QStringLiteral("on");
    } else if (!value.isEmpty() && c.off.contains(value)) {
        c.state = QStringLiteral("off");
    } else if (DpkgStatus::query(m_config.dpkgStatus, c.package) == DpkgStatus::Package::NotInstalled) {
        c.state = QStringLiteral("absent");
    } else {
        c.state = QStringLiteral("unknown");
    }
}

QString PrivacyBackend::fileState(const Collector &c) const
{
    bool anyFile = false;
    for (const QString &path : c.readFiles) {
        if (!QFileInfo::exists(path)) {
            continue;
        }
        anyFile = true;
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) {
            return QStringLiteral("unknown"); // existe e nao da para ler: nunca "off"
        }
        QString value;
        if (findKey(&f, c.key, c.separator, &value)) {
            const QString v = value.toLower();
            return c.on.contains(v) ? QStringLiteral("on") : c.off.contains(v) ? QStringLiteral("off") : QStringLiteral("unknown");
        }
    }
    if (!anyFile) {
        const DpkgStatus::Package pkg = DpkgStatus::query(m_config.dpkgStatus, c.package);
        if (pkg == DpkgStatus::Package::NotInstalled) {
            return QStringLiteral("absent");
        }
        if (pkg == DpkgStatus::Package::Unknown) {
            return QStringLiteral("unknown");
        }
    }
    // Sem a chave (ou sem o arquivo de um pacote instalado): vale o padrao que o coletores.json declara para o pacote.
    return c.missing.isEmpty() ? QStringLiteral("unknown") : c.missing;
}

bool PrivacyBackend::disableAll()
{
    if (!canDisableAll()) {
        return false;
    }
    m_busy = true;
    m_outcome.clear();
    m_userQueue.clear();
    m_needHelper = false;
    for (int i = 0; i < m_items.size(); ++i) {
        Collector &c = m_items[i];
        c.before = c.state;
        c.result.clear();
        c.attempted = false;
        c.attemptOk = false;
        if (c.state == QLatin1String("on") || c.state == QLatin1String("unknown")) {
            if (c.needsAdmin) {
                m_needHelper = true;
            } else {
                m_userQueue << i;
            }
        }
    }
    Q_EMIT changed();
    nextUserDisable();
    return true;
}

// Um coletor sem administrador por vez, com a conta do usuario: o comando e o do coletores.json, em lista de argumentos.
void PrivacyBackend::nextUserDisable()
{
    while (!m_userQueue.isEmpty()) {
        const int index = m_userQueue.takeFirst();
        Collector &c = m_items[index];
        c.attempted = true;
        const QString program = QStandardPaths::findExecutable(c.disableArgv.first());
        if (program.isEmpty()) {
            continue;
        }
        QProcess *p = makeProcess(program, c.disableArgv.mid(1));
        auto done = [this, index, p](bool ok) {
            if (p->property("done").toBool()) {
                return;
            }
            p->setProperty("done", true);
            p->deleteLater();
            m_items[index].attemptOk = ok;
            nextUserDisable();
        };
        connect(p, &QProcess::finished, this, [done](int code, QProcess::ExitStatus status) { done(status == QProcess::NormalExit && code == 0); });
        connect(p, &QProcess::errorOccurred, this, [done](QProcess::ProcessError error) {
            if (error == QProcess::FailedToStart) {
                done(false);
            }
        });
        QTimer::singleShot(m_config.disableTimeoutMs, p, [p]() {
            if (p->state() != QProcess::NotRunning) {
                p->kill();
            }
        });
        p->start();
        return;
    }
    startHelper();
}

// A acao de administrador: pkexec com UM argumento, o caminho do auxiliar. Nada do que o usuario ve ou digita vai para o auxiliar.
void PrivacyBackend::startHelper()
{
    if (!m_needHelper) {
        startRead();
        return;
    }
    if (m_config.pkexec.isEmpty() || m_config.helper.isEmpty() || !QFileInfo(m_config.pkexec).isExecutable() || !QFileInfo(m_config.helper).isExecutable()) {
        m_outcome = QStringLiteral("helperMissing");
        startRead();
        return;
    }
    // Sem pai: se a pagina fechar no meio (o Shell destroi o backend ao trocar de pagina), o auxiliar termina o que comecou.
    auto *p = new QProcess;
    p->setProgram(m_config.pkexec);
    p->setArguments({m_config.helper});
    p->setStandardInputFile(QProcess::nullDevice());
    p->setStandardErrorFile(QProcess::nullDevice());
    auto done = [this, p](int code, bool normal) {
        if (p->property("done").toBool()) {
            return;
        }
        p->setProperty("done", true);
        helperDone(code, normal, p->readAllStandardOutput());
    };
    connect(p, &QProcess::finished, this, [done](int code, QProcess::ExitStatus status) { done(code, status == QProcess::NormalExit); });
    connect(p, &QProcess::errorOccurred, this, [done](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            done(-1, false);
        }
    });
    connect(p, &QProcess::finished, p, &QObject::deleteLater);
    connect(p, &QProcess::errorOccurred, p, [p](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            p->deleteLater();
        }
    });
    QTimer::singleShot(m_config.helperTimeoutMs, p, [p]() {
        if (p->state() != QProcess::NotRunning) {
            p->kill();
        }
    });
    p->start();
}

void PrivacyBackend::helperDone(int exitCode, bool normalExit, const QByteArray &output)
{
    // O auxiliar sai com 0 (tudo certo) ou 1 (algum coletor falhou) e imprime "<id>=<ok|absent|failed>" por coletor. O pkexec
    // sai com 126 (sem autorizacao: senha recusada ou janela fechada) ou 127 (nao pode pedir a senha ou executar).
    if (!normalExit) {
        m_outcome = QStringLiteral("failed");
    } else if (exitCode == 126 || exitCode == 127) {
        m_outcome = QStringLiteral("denied");
    } else if (exitCode == 0 || exitCode == 1) {
        m_outcome = QStringLiteral("done");
        QHash<QString, QString> reported;
        for (const QString &line : QString::fromUtf8(output).split(QLatin1Char('\n'))) {
            const int eq = line.indexOf(QLatin1Char('='));
            if (eq > 0) {
                reported.insert(line.left(eq).trimmed(), line.mid(eq + 1).trimmed());
            }
        }
        for (Collector &c : m_items) {
            if (c.needsAdmin && (c.before == QLatin1String("on") || c.before == QLatin1String("unknown"))) {
                const QString status = reported.value(c.id);
                c.attempted = true;
                c.attemptOk = status == QLatin1String("ok") || status == QLatin1String("absent");
            }
        }
    } else {
        m_outcome = QStringLiteral("failed");
    }
    startRead();
}

// Resultado por coletor, depois de ler o estado de novo. Nunca afirma "desligado" sem ter lido "off".
void PrivacyBackend::computeResults()
{
    for (Collector &c : m_items) {
        if (c.before == QLatin1String("off")) {
            c.result = QStringLiteral("unchanged");
        } else if (c.state == QLatin1String("absent") || c.before == QLatin1String("absent")) {
            c.result = QStringLiteral("absent");
        } else if (c.state == QLatin1String("off")) {
            c.result = QStringLiteral("disabled");
        } else if (!c.attempted) {
            // So "cancelado" se a senha foi mesmo negada; auxiliar ausente ou com falha nao e cancelamento.
            c.result = m_outcome == QLatin1String("denied") ? QStringLiteral("cancelled") : QStringLiteral("failed");
        } else {
            c.result = c.attemptOk ? QStringLiteral("unverified") : QStringLiteral("failed");
        }
    }
    if (m_outcome.isEmpty()) {
        m_outcome = QStringLiteral("done");
    }
}
