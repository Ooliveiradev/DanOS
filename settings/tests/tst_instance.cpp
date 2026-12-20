// SPDX-License-Identifier: MIT
// Testes do processo real (CF22, #149): --help, --version, instancia unica e encerramento sem
// processo residente. Roda o executavel `danos-settings` em `offscreen` contra o barramento de
// sessao do teste (o CI roda o ctest dentro de `dbus-run-session`; fora do CI, rode assim
// tambem para nao falar com a sua sessao).
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDir>
#include <QElapsedTimer>
#include <QFileInfo>
#include <QProcess>
#include <QProcessEnvironment>
#include <QTest>
#include <memory>

#ifdef APPEARANCE_E2E
#include "appearanceenv.h"
#endif

namespace
{
const QString kBinary = QStringLiteral(APP_BINARY);
// KDBusService em modo Unique: dominio da organizacao invertido + nome do app = o id do app
// (org.danos.settings, ADR 0006).
const QString kService = QStringLiteral(APP_ID);

QProcessEnvironment appEnvironment()
{
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("QT_QPA_PLATFORM"), QStringLiteral("offscreen"));
    env.insert(QStringLiteral("QT_QUICK_BACKEND"), QStringLiteral("software"));
    // Textos de origem (en-US), independentes do idioma da maquina que roda o teste.
    env.insert(QStringLiteral("LANGUAGE"), QStringLiteral("en_US"));
    env.insert(QStringLiteral("LC_ALL"), QStringLiteral("C.UTF-8"));
    return env;
}

// Quantos processos em execucao tem este executavel (Linux: /proc/<pid>/exe).
int runningInstances()
{
    int count = 0;
    const QString wanted = QFileInfo(kBinary).canonicalFilePath();
    const QStringList pids = QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &pid : pids) {
        bool numeric = false;
        pid.toInt(&numeric);
        if (!numeric) {
            continue;
        }
        const QFileInfo exe(QStringLiteral("/proc/%1/exe").arg(pid));
        if (exe.isSymLink() && exe.symLinkTarget() == wanted) {
            ++count;
        }
    }
    return count;
}

bool serviceRegistered()
{
    return QDBusConnection::sessionBus().interface()->isServiceRegistered(kService);
}
} // namespace

class TstInstance : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void cleanup();

    void helpPrintsAndExitsWithoutOpeningAWindow();
    void versionPrintsAndExits();
    void unknownOptionFails();
    void looseArgumentFails();
    void secondRunHandsOverToTheFirstAndExits();
    void simultaneousRunsLeaveOneInstance();
    void unknownPageIsReportedAndStillOpens();
    void quitLeavesNoProcessBehind();
    void canStartAgainAfterQuit();
    // CF24 (#151): o app de verdade, com o plugin real da Aparencia e o duble do CLI.
    void privacyPageOpensFromTheAppResources();
    void appearancePageLoadsTheKcmAndReadsTheCliState();
    void updatesPageLoadsFromTheAppResources();

private:
    std::unique_ptr<QProcess> start(const QStringList &arguments);
    QByteArray runToEnd(const QStringList &arguments, int *exitCode, QByteArray *err = nullptr);
    void waitForRegistration(bool expected);
    void askToQuit();
    // Espera o erro padrao da primeira instancia ter `needle` (acumula em m_firstErr).
    bool waitForFirstError(const QString &needle);

    std::unique_ptr<QProcess> m_first;
    std::unique_ptr<QProcess> m_second;
    QByteArray m_firstErr;
#ifdef APPEARANCE_E2E
    AppearanceEnv m_appearance;
#endif
};

void TstInstance::initTestCase()
{
    QVERIFY2(QFileInfo::exists(kBinary), qPrintable(kBinary));
    QVERIFY2(QDBusConnection::sessionBus().isConnected(), "sem barramento de sessao: rode com `dbus-run-session -- ctest`");
    QVERIFY2(!serviceRegistered(), "ja existe uma instancia aberta desta sessao");
#ifdef APPEARANCE_E2E
    const QString envError = m_appearance.setUp();
    QVERIFY2(envError.isEmpty(), qPrintable(envError));
#endif
}

void TstInstance::cleanup()
{
    if (m_first && m_first->state() != QProcess::NotRunning) {
        m_first->kill();
        m_first->waitForFinished(5000);
    }
    if (m_second && m_second->state() != QProcess::NotRunning) {
        m_second->kill();
        m_second->waitForFinished(5000);
    }
    m_first.reset();
    m_second.reset();
    m_firstErr.clear();
}

std::unique_ptr<QProcess> TstInstance::start(const QStringList &arguments)
{
    auto p = std::make_unique<QProcess>();
    p->setProcessEnvironment(appEnvironment());
    p->start(kBinary, arguments);
    return p;
}

QByteArray TstInstance::runToEnd(const QStringList &arguments, int *exitCode, QByteArray *err)
{
    auto p = start(arguments);
    if (!p->waitForFinished(30000)) {
        p->kill();
        p->waitForFinished(5000);
        *exitCode = -1000;
        return {};
    }
    *exitCode = p->exitStatus() == QProcess::NormalExit ? p->exitCode() : -1;
    if (err) {
        *err = p->readAllStandardError();
    }
    return p->readAllStandardOutput();
}

void TstInstance::waitForRegistration(bool expected)
{
    QTRY_COMPARE_WITH_TIMEOUT(serviceRegistered(), expected, 30000);
}

bool TstInstance::waitForFirstError(const QString &needle)
{
    QElapsedTimer clock;
    clock.start();
    m_first->setReadChannel(QProcess::StandardError);
    while (clock.elapsed() < 30000) {
        m_first->waitForReadyRead(100);
        m_firstErr += m_first->readAllStandardError();
        if (QString::fromUtf8(m_firstErr).contains(needle)) {
            return true;
        }
    }
    return false;
}

void TstInstance::askToQuit()
{
    // O KDBusService exporta o QCoreApplication em /MainApplication, com o slot quit().
    QDBusMessage quit = QDBusMessage::createMethodCall(kService, QStringLiteral("/MainApplication"), QStringLiteral("org.qtproject.Qt.QCoreApplication"),
                                                       QStringLiteral("quit"));
    QDBusConnection::sessionBus().call(quit, QDBus::NoBlock);
}

void TstInstance::helpPrintsAndExitsWithoutOpeningAWindow()
{
    int rc = -1;
    const QString out = QString::fromUtf8(runToEnd({QStringLiteral("--help")}, &rc));
    QCOMPARE(rc, 0);
    const QString text = out.simplified();
    QVERIFY2(text.contains(QStringLiteral("--page")), qPrintable(out));
    QVERIFY2(text.contains(QStringLiteral("--version")), qPrintable(out));
    QVERIFY2(text.contains(QStringLiteral("appearance")), qPrintable(out)); // ids validos
    QVERIFY2(!serviceRegistered(), "--help nao pode registrar a instancia");
    QCOMPARE(runningInstances(), 0);
}

void TstInstance::versionPrintsAndExits()
{
    int rc = -1;
    const QString out = QString::fromUtf8(runToEnd({QStringLiteral("--version")}, &rc));
    QCOMPARE(rc, 0);
    QVERIFY2(out.startsWith(QStringLiteral(EXE_NAME " ")) && out.contains(QStringLiteral(APP_VERSION)), qPrintable(out));
    QCOMPARE(runningInstances(), 0);
}

void TstInstance::unknownOptionFails()
{
    int rc = -1;
    QByteArray err;
    runToEnd({QStringLiteral("--bogus")}, &rc, &err);
    QVERIFY2(rc != 0 && rc != -1000, qPrintable(QString::number(rc)));
    QVERIFY2(!err.isEmpty(), "falta a mensagem de erro");
    QVERIFY(!serviceRegistered());
}

void TstInstance::looseArgumentFails()
{
    int rc = -1;
    QByteArray err;
    runToEnd({QStringLiteral("appearance")}, &rc, &err);
    QCOMPARE(rc, 2);
    QVERIFY2(QString::fromUtf8(err).contains(QStringLiteral("appearance")), qPrintable(QString::fromUtf8(err)));
    QVERIFY(!serviceRegistered());
}

void TstInstance::secondRunHandsOverToTheFirstAndExits()
{
    m_first = start({QStringLiteral("--page"), QStringLiteral("appearance")});
    waitForRegistration(true);
    QCOMPARE(runningInstances(), 1);
    const QString owner = QDBusConnection::sessionBus().interface()->serviceOwner(kService).value();

    // A segunda execucao entrega os argumentos e termina com 0, sem abrir outro app.
    int rc = -1;
    QByteArray err;
    runToEnd({QStringLiteral("--page"), QStringLiteral("appearance")}, &rc, &err);
    QCOMPARE(rc, 0);
    QCOMPARE(m_first->state(), QProcess::Running);
    QCOMPARE(runningInstances(), 1);
    QCOMPARE(QDBusConnection::sessionBus().interface()->serviceOwner(kService).value(), owner);
    QVERIFY2(!QString::fromUtf8(err).contains(QStringLiteral("Unknown page")), err.constData()); // id valido: nenhum aviso

    // Sem argumentos tambem so ativa a janela existente.
    runToEnd({}, &rc);
    QCOMPARE(rc, 0);
    QCOMPARE(runningInstances(), 1);
    QCOMPARE(m_first->state(), QProcess::Running);

    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
}

void TstInstance::simultaneousRunsLeaveOneInstance()
{
    // Corrida: duas execucoes lancadas ao mesmo tempo, sem esperar o registro. Uma ganha o nome
    // no barramento e fica aberta; a outra entrega os argumentos a ela e termina com 0.
    m_first = start({QStringLiteral("--page"), QStringLiteral("appearance")});
    m_second = start({QStringLiteral("--page"), QStringLiteral("appearance")});
    waitForRegistration(true);
    // Quem terminou e a que perdeu a corrida.
    QTRY_VERIFY_WITH_TIMEOUT(m_first->state() == QProcess::NotRunning || m_second->state() == QProcess::NotRunning, 60000);
    QProcess *loser = m_first->state() == QProcess::NotRunning ? m_first.get() : m_second.get();
    QProcess *winner = loser == m_first.get() ? m_second.get() : m_first.get();
    QCOMPARE(loser->exitStatus(), QProcess::NormalExit);
    QCOMPARE(loser->exitCode(), 0);
    QCOMPARE(winner->state(), QProcess::Running);
    QCOMPARE(runningInstances(), 1);

    askToQuit();
    QVERIFY(winner->waitForFinished(30000));
    waitForRegistration(false);
    QCOMPARE(runningInstances(), 0);
}

void TstInstance::unknownPageIsReportedAndStillOpens()
{
    // Primeira execucao com id invalido: avisa no terminal e abre a primeira pagina.
    m_first = start({QStringLiteral("--page"), QStringLiteral("nope")});
    waitForRegistration(true);
    QVERIFY2(waitForFirstError(QStringLiteral("Unknown page \"nope\"")), m_firstErr.constData());
    QCOMPARE(m_first->state(), QProcess::Running);

    // Segunda execucao com outro id invalido: o aviso sai no terminal dela e a primeira
    // instancia recebeu o pedido (registra o aviso no proprio erro padrao).
    int rc = -1;
    QByteArray secondErr;
    runToEnd({QStringLiteral("--page"), QStringLiteral("other")}, &rc, &secondErr);
    QCOMPARE(rc, 0);
    QVERIFY2(QString::fromUtf8(secondErr).contains(QStringLiteral("Unknown page \"other\"")), secondErr.constData());
    QVERIFY2(waitForFirstError(QStringLiteral("Unknown page \"other\"")), m_firstErr.constData());
    QCOMPARE(runningInstances(), 1);

    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
}

void TstInstance::quitLeavesNoProcessBehind()
{
    m_first = start({});
    waitForRegistration(true);
    QCOMPARE(runningInstances(), 1);

    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
    QCOMPARE(m_first->exitStatus(), QProcess::NormalExit);
    QCOMPARE(m_first->exitCode(), 0);
    // O nome some do barramento e nenhum processo do app sobra.
    waitForRegistration(false);
    QCOMPARE(runningInstances(), 0);
}

void TstInstance::canStartAgainAfterQuit()
{
    // Nada ficou registrado: uma nova execucao vira a primeira instancia, nao uma "segunda".
    m_first = start({});
    waitForRegistration(true);
    QCOMPARE(runningInstances(), 1);
    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
    waitForRegistration(false);
    QCOMPARE(runningInstances(), 0);
}

// CF18 (#142): `danos-settings --page privacy` abre a pagina QML propria do recurso do app (qrc:) e o PrivacyBackend (criado pelo
// Shell) le a lista de coletores do recurso, em C++ (sem XMLHttpRequest nem QML_XHR_ALLOW_FILE_READ). Uma URL errada do
// catalogo, um backend desconhecido ou um recurso faltando aparece no erro padrao ("failed to load", "has no backend" ou
// "danos-settings: privacy"). O teste so afirma a ausencia desses avisos depois de o app ficar de pe.
void TstInstance::privacyPageOpensFromTheAppResources()
{
    m_first = start({QStringLiteral("--page"), QStringLiteral("privacy")});
    waitForRegistration(true);
    QTest::qWait(3000);
    QCOMPARE(m_first->state(), QProcess::Running);
    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
    waitForRegistration(false);
    const QString err = QString::fromUtf8(m_firstErr) + QString::fromUtf8(m_first->readAllStandardError());
    QVERIFY2(!err.contains(QStringLiteral("failed to load")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("coletores.json")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("has no backend")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("danos-settings: privacy")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("XMLHttpRequest")), qPrintable(err));
}

void TstInstance::appearancePageLoadsTheKcmAndReadsTheCliState()
{
#ifdef APPEARANCE_E2E
    // `danos-settings --page appearance`: catalogo de producao, plugin real do KCM (achado pelo id) e o
    // duble do CLI no PATH. A pagina carregada le o estado pelo CLI; o app nao grava appearance.conf.
    m_appearance.reset(QStringLiteral("light"), QStringLiteral("on"), QStringLiteral("violet"), 8);
    m_first = start({QStringLiteral("--page"), QStringLiteral("appearance")});
    waitForRegistration(true);
    QTRY_VERIFY_WITH_TIMEOUT(m_appearance.calls().contains(QStringLiteral("status --json")), 30000);

    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
    waitForRegistration(false);
    const QString err = QString::fromUtf8(m_first->readAllStandardError());
    QVERIFY2(!err.contains(QStringLiteral("failed to load")), qPrintable(err));
    // So leitura: nenhuma mudanca foi pedida, e o arquivo real do CLI nao existe.
    for (const QString &call : m_appearance.calls()) {
        QVERIFY2(call.startsWith(QLatin1String("status")), qPrintable(call));
    }
    QCOMPARE(m_appearance.value(QStringLiteral("THEME")), QStringLiteral("light"));
    QVERIFY(!QFile::exists(m_appearance.realConfPath()));
#else
    QSKIP("sem o plugin do KCM de Aparencia (veja DANOS_SETTINGS_APPEARANCE_KCM)");
#endif
}

// CF35 (#162): o app de verdade abre a pagina Atualizacoes pelo endereco qrc do catalogo de producao e o
// `updatesBackend` do main.cpp chega a ela. Sem o Discover (o conteiner nao o tem) ela fica indisponivel, sem erro de carga.
void TstInstance::updatesPageLoadsFromTheAppResources()
{
    m_first = start({QStringLiteral("--page"), QStringLiteral("updates")});
    waitForRegistration(true);
    QTest::qWait(3000); // so a janela abrir a pagina; a afirmacao e que nada falhou nesse tempo
    askToQuit();
    QVERIFY(m_first->waitForFinished(30000));
    waitForRegistration(false);
    const QString err = QString::fromUtf8(m_first->readAllStandardError());
    QVERIFY2(!err.contains(QStringLiteral("failed to load")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("has no backend")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("updatesBackend")), qPrintable(err));
    QVERIFY2(!err.contains(QStringLiteral("ReferenceError")), qPrintable(err));
}

QTEST_MAIN(TstInstance)
#include "tst_instance.moc"
