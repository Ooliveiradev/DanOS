// SPDX-License-Identifier: MIT
// Servicos de que as paginas dependem (CF25, #152): as sondas do PipeWire e do compositor, o campo
// `needs` do catalogo e o estado "indisponivel, com o motivo" do shell quando o servico falta. Nao carrega
// nenhum KCM do KDE (isso e o tst_systemhost): o modulo que falta e um id que nao existe.
#include "catalog.h"
#include "servicecheck.h"
#include "shell.h"
#include "sidebarmodel.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QElapsedTimer>
#include <QFile>
#include <QHash>
#include <QQmlEngine>
#include <QRegularExpression>
#include <QStringList>
#include <QTemporaryDir>
#include <QTest>
#include <cstring>
#include <memory>

#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

namespace
{
// Cria um soquete Unix de verdade em `path` (o PipeWire escuta num soquete). Devolve o descritor ou -1.
int makeSocket(const QString &path)
{
    const QByteArray bytes = QFile::encodeName(path);
    sockaddr_un addr{};
    addr.sun_family = AF_UNIX;
    if (bytes.size() >= int(sizeof(addr.sun_path))) {
        return -1;
    }
    memcpy(addr.sun_path, bytes.constData(), size_t(bytes.size()));
    const int fd = ::socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
        return -1;
    }
    if (::bind(fd, reinterpret_cast<const sockaddr *>(&addr), sizeof(addr)) != 0) {
        ::close(fd);
        return -1;
    }
    return fd;
}

QByteArray catalogWith(const char *pageExtra)
{
    return QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [{"id": "p", "title": "P", "icon": "i")") + pageExtra
        + "}]}]}";
}

// Catalogo de teste: tres paginas KCM de modulo inexistente, so pelo que dependem.
QByteArray needsCatalog()
{
    return QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [)")
        + R"({"id": "snd", "title": "Snd", "icon": "i", "source": {"type": "kcm", "id": "kcm_does_not_exist"}, "needs": ["pipewire"]},)"
        + R"({"id": "scr", "title": "Scr", "icon": "i", "source": {"type": "kcm", "id": "kcm_does_not_exist"}, "needs": ["compositor"]},)"
        + R"({"id": "both", "title": "Both", "icon": "i", "source": {"type": "kcm", "id": "kcm_does_not_exist"}, "needs": ["pipewire", "compositor"]},)"
        + R"({"id": "free", "title": "Free", "icon": "i", "source": {"type": "kcm", "id": "kcm_does_not_exist"}}]}]})";
}
} // namespace

class TstServices : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void unknownServiceIsNotRunning();
    void pipewireFollowsTheSocket();
    void pipewireRemoteAndRuntimeDirAreHonored();
    void pipewireSocketPathIsEmptyWithoutAnyDirectory();
    void compositorFollowsTheKWinName();
    void bluezFollowsTheSystemBusName();
    void upowerFollowsTheSystemBusName();
    void accountsserviceFollowsTheSystemBusName();
    void packagekitFollowsTheSystemBusName();
    void powerdevilFollowsTheSessionBusName();
    void cupsFollowsTheSocket();

    void catalogReadsNeeds();
    void catalogRejectsBadNeeds_data();
    void catalogRejectsBadNeeds();
    void productionPagesDeclareWhatTheyNeed();
    void productionDevicePagesAreUnavailableWithoutBluezOrCups();
    void productionEnergyPagesAreUnavailableWithoutPowerdevilOrUpower();
    void productionUsersPageIsUnavailableWithoutAccountsService();
    void productionUpdateSettingsPageIsUnavailableWithoutPackagekit();
    void productionShellStartsOnTheDefaultPage();
    void noPageAsksTheUserForATerminal();

    void missingServiceMakesThePageUnavailableWithTheReason();
    void withTheServiceTheModuleIsTried();
    void pageWithoutNeedsNeverAsksForServices();

private:
    // Shell sobre um catalogo, sem janela: so o estado da pagina e a mensagem.
    void makeShell(const QByteArray &json)
    {
        QString error;
        m_catalog = Catalog::fromJson(json, &error);
        QVERIFY2(error.isEmpty(), qPrintable(error));
        m_engine = std::make_unique<QQmlEngine>();
        m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state.filePath(QStringLiteral("recentes.json")));
    }

    QTemporaryDir m_state;
    QTemporaryDir m_runtime;
    QHash<QByteArray, QByteArray> m_saved;
    Catalog m_catalog;
    std::unique_ptr<QQmlEngine> m_engine;
    std::unique_ptr<Shell> m_shell;
};

void TstServices::init()
{
    QVERIFY(m_state.isValid());
    QVERIFY(m_runtime.isValid());
    // O ambiente do teste manda: nada do usuario ou do CI vaza para as sondas.
    for (const char *name : {"PIPEWIRE_REMOTE", "PIPEWIRE_RUNTIME_DIR", "XDG_RUNTIME_DIR"}) {
        m_saved.insert(name, qgetenv(name));
        qunsetenv(name);
    }
    qputenv("XDG_RUNTIME_DIR", m_runtime.path().toLocal8Bit());
}

void TstServices::cleanup()
{
    m_shell.reset();
    m_engine.reset();
    for (auto it = m_saved.cbegin(); it != m_saved.cend(); ++it) {
        if (it.value().isEmpty()) {
            qunsetenv(it.key().constData());
        } else {
            qputenv(it.key().constData(), it.value());
        }
    }
    m_saved.clear();
}

void TstServices::unknownServiceIsNotRunning()
{
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("nope")));
    QVERIFY(!ServiceCheck::isRunning(QString()));
}

void TstServices::pipewireFollowsTheSocket()
{
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("pipewire")));
    // Um arquivo comum com o nome do soquete nao e o PipeWire.
    const QString path = m_runtime.filePath(QStringLiteral("pipewire-0"));
    QFile plain(path);
    QVERIFY(plain.open(QIODevice::WriteOnly));
    plain.close();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("pipewire")));
    QVERIFY(plain.remove());
    const int fd = makeSocket(path);
    QVERIFY2(fd >= 0, "nao criou o soquete de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("pipewire")));
    ::close(fd);
    QFile::remove(path);
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("pipewire")));
}

void TstServices::pipewireRemoteAndRuntimeDirAreHonored()
{
    // PIPEWIRE_REMOTE com nome: procura o nome na pasta de execucao.
    qputenv("PIPEWIRE_REMOTE", "pipewire-meu");
    QCOMPARE(ServiceCheck::pipewireSocketPath(), m_runtime.filePath(QStringLiteral("pipewire-meu")));
    const int named = makeSocket(m_runtime.filePath(QStringLiteral("pipewire-meu")));
    QVERIFY(named >= 0);
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("pipewire")));
    ::close(named);

    // PIPEWIRE_RUNTIME_DIR vence XDG_RUNTIME_DIR.
    QTemporaryDir other;
    QVERIFY(other.isValid());
    qputenv("PIPEWIRE_RUNTIME_DIR", other.path().toLocal8Bit());
    QCOMPARE(ServiceCheck::pipewireSocketPath(), other.filePath(QStringLiteral("pipewire-meu")));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("pipewire"))); // o soquete esta na outra pasta
    const int inOther = makeSocket(other.filePath(QStringLiteral("pipewire-meu")));
    QVERIFY(inOther >= 0);
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("pipewire")));
    ::close(inOther);

    // Caminho absoluto em PIPEWIRE_REMOTE: usado como esta.
    const QString absolute = other.filePath(QStringLiteral("abs"));
    qputenv("PIPEWIRE_REMOTE", absolute.toLocal8Bit());
    QCOMPARE(ServiceCheck::pipewireSocketPath(), absolute);
    const int abs = makeSocket(absolute);
    QVERIFY(abs >= 0);
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("pipewire")));
    ::close(abs);
}

void TstServices::pipewireSocketPathIsEmptyWithoutAnyDirectory()
{
    qunsetenv("XDG_RUNTIME_DIR");
    QVERIFY(ServiceCheck::pipewireSocketPath().isEmpty());
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("pipewire")));
}

void TstServices::compositorFollowsTheKWinName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.kde.KWin");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um KWin de verdade nesta sessao");
    }
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("compositor")));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("compositor")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("compositor")));
}

// BlueZ: o nome org.bluez no barramento do SISTEMA (aqui, o de sessao do teste, apontado por
// DBUS_SYSTEM_BUS_ADDRESS). Sem barramento do sistema ou sem o nome, nao esta rodando.
void TstServices::bluezFollowsTheSystemBusName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.bluez");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um BlueZ de verdade nesta sessao");
    }
    const QByteArray saved = qgetenv("DBUS_SYSTEM_BUS_ADDRESS");
    // Sem barramento nenhum: um caminho que nao existe.
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=" + m_runtime.filePath(QStringLiteral("nao-existe")).toLocal8Bit());
    // Sem soquete do barramento: resposta imediata, sem conectar nem esperar (a sonda inteira tem 1 s de limite).
    QElapsedTimer clock;
    clock.start();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("bluez")));
    QVERIFY2(clock.elapsed() < 1000, qPrintable(QString::number(clock.elapsed())));
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", qgetenv("DBUS_SESSION_BUS_ADDRESS"));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("bluez")));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("bluez")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("bluez")));
    if (saved.isEmpty()) {
        qunsetenv("DBUS_SYSTEM_BUS_ADDRESS");
    } else {
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", saved);
    }
}

// UPower: o nome org.freedesktop.UPower no barramento do SISTEMA (como o BlueZ: dono ou ativavel por D-Bus).
void TstServices::upowerFollowsTheSystemBusName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.freedesktop.UPower");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um UPower de verdade nesta sessao");
    }
    const QByteArray saved = qgetenv("DBUS_SYSTEM_BUS_ADDRESS");
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=" + m_runtime.filePath(QStringLiteral("nao-existe")).toLocal8Bit());
    QElapsedTimer clock;
    clock.start();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("upower")));
    QVERIFY2(clock.elapsed() < 1000, qPrintable(QString::number(clock.elapsed())));
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", qgetenv("DBUS_SESSION_BUS_ADDRESS"));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("upower")));
    // Outro nome do mesmo barramento nao basta: a sonda do UPower olha o nome do UPower.
    const QString other = QStringLiteral("org.danos.TesteOutroServico");
    QVERIFY2(bus.registerService(other), "nao registrou o nome de teste");
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("upower")));
    QVERIFY(bus.unregisterService(other));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("upower")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("upower")));
    if (saved.isEmpty()) {
        qunsetenv("DBUS_SYSTEM_BUS_ADDRESS");
    } else {
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", saved);
    }
}

// AccountsService (CF31, #158): o nome org.freedesktop.Accounts no barramento do SISTEMA, como o BlueZ e o UPower.
void TstServices::accountsserviceFollowsTheSystemBusName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.freedesktop.Accounts");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um AccountsService de verdade nesta sessao");
    }
    const QByteArray saved = qgetenv("DBUS_SYSTEM_BUS_ADDRESS");
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=" + m_runtime.filePath(QStringLiteral("nao-existe")).toLocal8Bit());
    QElapsedTimer clock;
    clock.start();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("accountsservice")));
    QVERIFY2(clock.elapsed() < 1000, qPrintable(QString::number(clock.elapsed())));
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", qgetenv("DBUS_SESSION_BUS_ADDRESS"));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("accountsservice")));
    // Outro nome do mesmo barramento nao basta.
    const QString other = QStringLiteral("org.danos.TesteOutroServico");
    QVERIFY2(bus.registerService(other), "nao registrou o nome de teste");
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("accountsservice")));
    QVERIFY(bus.unregisterService(other));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("accountsservice")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("accountsservice")));
    if (saved.isEmpty()) {
        qunsetenv("DBUS_SYSTEM_BUS_ADDRESS");
    } else {
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", saved);
    }
}

// PowerDevil: o nome org.kde.Solid.PowerManagement no barramento de SESSAO (o servico da sessao do Plasma).
void TstServices::powerdevilFollowsTheSessionBusName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.kde.Solid.PowerManagement");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um PowerDevil de verdade nesta sessao");
    }
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("powerdevil")));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("powerdevil")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("powerdevil")));
}

// CUPS: o soquete do cupsd (CUPS_SERVER com um caminho, ou /run/cups/cups.sock). Servidor de rede nao se confere.
void TstServices::cupsFollowsTheSocket()
{
    const QByteArray saved = qgetenv("CUPS_SERVER");
    const QString path = m_runtime.filePath(QStringLiteral("cups.sock"));
    qputenv("CUPS_SERVER", path.toLocal8Bit());
    QCOMPARE(ServiceCheck::cupsSocketPath(), path);
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("cups")));
    // Um arquivo comum nao e o cupsd.
    QFile plain(path);
    QVERIFY(plain.open(QIODevice::WriteOnly));
    plain.close();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("cups")));
    QVERIFY(plain.remove());
    const int fd = makeSocket(path);
    QVERIFY2(fd >= 0, "nao criou o soquete de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("cups")));
    ::close(fd);
    QFile::remove(path);
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("cups")));
    // Servidor de rede: nada a conferir sem rede (RNF06); a pagina abre e o modulo mostra o erro.
    qputenv("CUPS_SERVER", "impressoras.exemplo:631");
    QVERIFY(ServiceCheck::cupsSocketPath().isEmpty());
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("cups")));
    qunsetenv("CUPS_SERVER");
    QCOMPARE(ServiceCheck::cupsSocketPath(), QStringLiteral("/run/cups/cups.sock"));
    if (!saved.isEmpty()) {
        qputenv("CUPS_SERVER", saved);
    }
}
void TstServices::catalogReadsNeeds()
{
    QString error;
    const Catalog c = Catalog::fromJson(catalogWith(R"(, "source": {"type": "kcm", "id": "kcm_x"}, "needs": ["pipewire", "compositor", "pipewire"])"), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QCOMPARE(c.page(QStringLiteral("p"))->needs, (QStringList{"pipewire", "compositor"})); // sem repetidos
    const Catalog none = Catalog::fromJson(catalogWith(""), &error);
    QVERIFY(none.page(QStringLiteral("p"))->needs.isEmpty());
    QCOMPARE(Catalog::knownServices(), (QStringList{"pipewire", "compositor", "bluez", "cups", "upower", "powerdevil", "accountsservice", "packagekit"}));
}

void TstServices::catalogRejectsBadNeeds_data()
{
    QTest::addColumn<QByteArray>("json");
    QTest::newRow("not a list") << catalogWith(R"(, "source": {"type": "kcm", "id": "kcm_x"}, "needs": "pipewire")");
    QTest::newRow("unknown name") << catalogWith(R"(, "source": {"type": "kcm", "id": "kcm_x"}, "needs": ["bluetooth"])");
    QTest::newRow("not text") << catalogWith(R"(, "source": {"type": "kcm", "id": "kcm_x"}, "needs": [3])");
    QTest::newRow("wrong case") << catalogWith(R"(, "source": {"type": "kcm", "id": "kcm_x"}, "needs": ["PipeWire"])");
    // Sem modulo KDE para conferir antes, o campo seria ignorado em silencio: recusa.
    QTest::newRow("qml page") << catalogWith(R"(, "source": {"type": "qml", "url": "qrc:/x.qml"}, "needs": ["pipewire"])");
    QTest::newRow("no source") << catalogWith(R"(, "needs": ["pipewire"])");
}

void TstServices::catalogRejectsBadNeeds()
{
    QFETCH(QByteArray, json);
    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    QVERIFY(error.contains(QStringLiteral("needs")));
    QVERIFY(c.groups().isEmpty());
}

void TstServices::productionPagesDeclareWhatTheyNeed()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    struct Expected {
        const char *id;
        const char *group;
        const char *kcm;
        QStringList needs;
    };
    // As tres paginas do CF25 no grupo Sistema (Notificacoes so le e grava configuracao, sem servico) e as duas do
    // CF29 que tem motor: Bluetooth (BlueZ) e Impressoras (CUPS). As demais paginas de dispositivos so leem
    // configuracao ou falam com o KWin (a ser conferido no hardware) e nao declaram servico.
    const Expected expected[] = {
        {"display", "system", "kcm_kscreen", {"compositor"}},
        // R24-5 (#152): a luz noturna e do KWin (org.kde.KWin.NightLight); sem compositor o modulo nao tem o que mudar.
        {"night-light", "system", "kcm_nightlight", {"compositor"}},
        {"sound", "system", "kcm_pulseaudio", {"pipewire"}},
        {"notifications", "system", "kcm_notifications", {}},
        {"bluetooth", "connectivity", "kcm_bluetooth", {"bluez"}},
        {"printers", "connectivity", "kcm_printer_manager", {"cups"}},
        {"mouse", "connectivity", "kcm_mouse", {}},
        // CF27 (#154): a pagina Energia grava no powerdevil (que precisa estar rodando para valer) e a Bateria le o UPower. O
        // power-profiles-daemon nao e `needs`: sem ele o proprio modulo esconde so o campo do modo de energia.
        {"power", "system", "kcm_powerdevilprofilesconfig", {"powerdevil"}},
        {"battery", "system", "kcm_energyinfo", {"upower"}},
        // CF33 (#160): so Animacoes e Teclado de tela dependem de servico (KWin). A Acessibilidade nao declara o Orca:
        // a pagina tem outras secoes que valem sem ele, e o proprio modulo mostra "Orca nao instalado" na secao Leitor
        // de tela (conferido no tst_accesshost).
        // CF32 (#159): Hora e idioma. kcm_clock e QtWidgets (indisponivel com a razao); kcm_regionandlang so le e grava
        // configuracao (plasma-localerc). Nenhum dos dois declara servico.
        // CF31 (#158): so a pagina Usuarios depende de servico (o AccountsService, motor de usuarios). O kcm_sddm grava por
        // um helper do KAuth (nao e `needs`: sem o helper o modulo mostra o erro dele) e o kcm_kaccounts fala so com o signond.
        {"users", "personal", "kcm_users", {"accountsservice"}},
        {"login-screen", "personal", "kcm_sddm", {}},
        {"online-accounts", "personal", "kcm_kaccounts", {}},
        {"date-time", "personal", "kcm_clock", {}},
        {"language-region", "personal", "kcm_regionandlang", {}},
        {"accessibility", "personal", "kcm_access", {}},
        {"cursor-size", "personal", "kcm_cursortheme", {}},
        {"contrast", "personal", "kcm_colors", {}},
        {"reduce-motion", "personal", "kcm_animations", {"compositor"}},
        {"on-screen-keyboard", "personal", "kcm_virtualkeyboard", {"compositor"}},
        // CF20 (#144): o Sobre hospeda o kcm_about-distro (kinfocenter), que so le arquivos e o /proc; nao declara servico.
        {"about", "system", "kcm_about-distro", {}},
    };
    for (const Expected &e : expected) {
        const CatalogPage *page = c.page(QString::fromLatin1(e.id));
        QVERIFY2(page, e.id);
        QCOMPARE(page->groupId, QString::fromLatin1(e.group));
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(e.kcm));
        QCOMPARE(page->needs, e.needs);
    }
}

// Catalogo de producao: sem BlueZ ou sem CUPS a pagina fica indisponivel com o motivo e o modulo nem e carregado.
void TstServices::productionDevicePagesAreUnavailableWithoutBluezOrCups()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    QVERIFY(file.open(QIODevice::ReadOnly));
    makeShell(file.readAll());
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });
    QVERIFY(m_shell->openPage(QStringLiteral("bluetooth")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("BlueZ")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QVERIFY(m_shell->openPage(QStringLiteral("printers")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("CUPS")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QCOMPARE(asked, (QStringList{"bluez", "cups"}));
}
// Energia e Bateria (CF27, #154): sem o PowerDevil ou sem o UPower a pagina fica indisponivel com o motivo e o modulo nem e carregado.
void TstServices::productionEnergyPagesAreUnavailableWithoutPowerdevilOrUpower()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    QVERIFY(file.open(QIODevice::ReadOnly));
    makeShell(file.readAll());
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });
    QVERIFY(m_shell->openPage(QStringLiteral("power")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("PowerDevil")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QVERIFY(m_shell->openPage(QStringLiteral("battery")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("UPower")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QCOMPARE(asked, (QStringList{"powerdevil", "upower"}));
}

// Usuarios (CF31, #158): sem o AccountsService a pagina fica indisponivel com o motivo e o modulo nem e carregado (sem ele o
// kcm_users abriria vazio). Login e Contas online nao dependem do servico e nem perguntam por ele.
void TstServices::productionUsersPageIsUnavailableWithoutAccountsService()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    QVERIFY(file.open(QIODevice::ReadOnly));
    makeShell(file.readAll());
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });
    QVERIFY(m_shell->openPage(QStringLiteral("users")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("AccountsService")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QCOMPARE(asked, (QStringList{"accountsservice"}));
}

// O shell de producao, sem --page, abre na pagina inicial do catalogo (Aparencia), nao na primeira da barra lateral
// (Bluetooth): a ordem dos grupos nao decide em que pagina o app abre.
void TstServices::productionShellStartsOnTheDefaultPage()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    QVERIFY(file.open(QIODevice::ReadOnly));
    makeShell(file.readAll());
    QCOMPARE(m_shell->initialPageId(), QStringLiteral("appearance"));
    QCOMPARE(m_shell->sidebar()->index(0).data(SidebarModel::PageIdRole).toString(), QStringLiteral("bluetooth"));
}

void TstServices::missingServiceMakesThePageUnavailableWithTheReason()
{
    makeShell(needsCatalog());
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });

    QVERIFY(m_shell->openPage(QStringLiteral("snd")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("PipeWire")), qPrintable(m_shell->pageMessage()));
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("not available")));
    // O modulo nem foi procurado: nenhum erro de carga e nada hospedado.
    QVERIFY(m_shell->host()->error().isEmpty());
    QVERIFY(!m_shell->host()->mainUi());
    QCOMPARE(asked, QStringList{"pipewire"});

    QVERIFY(m_shell->openPage(QStringLiteral("scr")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("KWin")), qPrintable(m_shell->pageMessage()));

    // Com os dois faltando, o primeiro da lista e o motivo.
    asked.clear();
    QVERIFY(m_shell->openPage(QStringLiteral("both")));
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("PipeWire")));
    QCOMPARE(asked, QStringList{"pipewire"});
}

void TstServices::withTheServiceTheModuleIsTried()
{
    makeShell(needsCatalog());
    m_shell->setServiceProbe([](const QString &) { return true; });
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: page snd failed to load")));
    QVERIFY(m_shell->openPage(QStringLiteral("snd")));
    // O servico existe, o modulo nao: o motivo passa a ser o modulo ausente, nao o servico.
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("not installed")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->pageMessage().contains(QStringLiteral("PipeWire")));
}

void TstServices::pageWithoutNeedsNeverAsksForServices()
{
    makeShell(needsCatalog());
    int calls = 0;
    m_shell->setServiceProbe([&calls](const QString &) {
        ++calls;
        return false;
    });
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: page free failed to load")));
    QVERIFY(m_shell->openPage(QStringLiteral("free")));
    QCOMPARE(calls, 0);
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("not installed")));
    // Sonda vazia volta ao padrao (a real) sem derrubar o shell.
    m_shell->setServiceProbe({});
    QVERIFY(m_shell->openPage(QStringLiteral("snd")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable")); // sem soquete na pasta de teste
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("PipeWire")));
}

// PackageKit (CF35, #162): o nome org.freedesktop.PackageKit no barramento do SISTEMA, dono ou ativavel por D-Bus (o
// pacote traz org.freedesktop.PackageKit.service: o daemon so sobe quando alguem o chama).
void TstServices::packagekitFollowsTheSystemBusName()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        QSKIP("sem barramento de sessao (use dbus-run-session)");
    }
    const QString name = QStringLiteral("org.freedesktop.PackageKit");
    if (bus.interface()->isServiceRegistered(name).value()) {
        QSKIP("ha um PackageKit de verdade nesta sessao");
    }
    const QByteArray saved = qgetenv("DBUS_SYSTEM_BUS_ADDRESS");
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=" + m_runtime.filePath(QStringLiteral("nao-existe")).toLocal8Bit());
    QElapsedTimer clock;
    clock.start();
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("packagekit")));
    QVERIFY2(clock.elapsed() < 1000, qPrintable(QString::number(clock.elapsed())));
    qputenv("DBUS_SYSTEM_BUS_ADDRESS", qgetenv("DBUS_SESSION_BUS_ADDRESS"));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("packagekit")));
    // Outro nome do mesmo barramento nao basta.
    const QString other = QStringLiteral("org.danos.TesteOutroServico");
    QVERIFY2(bus.registerService(other), "nao registrou o nome de teste");
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("packagekit")));
    QVERIFY(bus.unregisterService(other));
    QVERIFY2(bus.registerService(name), "nao registrou o nome de teste");
    QVERIFY(ServiceCheck::isRunning(QStringLiteral("packagekit")));
    QVERIFY(bus.unregisterService(name));
    QVERIFY(!ServiceCheck::isRunning(QStringLiteral("packagekit")));
    if (saved.isEmpty()) {
        qunsetenv("DBUS_SYSTEM_BUS_ADDRESS");
    } else {
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", saved);
    }
}

// Opcoes de atualizacao (CF35, #162): sem o PackageKit a pagina fica indisponivel com o motivo e o modulo nem e carregado.
void TstServices::productionUpdateSettingsPageIsUnavailableWithoutPackagekit()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    QVERIFY(file.open(QIODevice::ReadOnly));
    makeShell(file.readAll());
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });
    QVERIFY(m_shell->openPage(QStringLiteral("update-options")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("PackageKit")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
    QCOMPARE(asked, QStringList{"packagekit"});
}

// RF26: nenhuma tarefa exige terminal. O catalogo das tres paginas nao cita terminal nem manda copiar comando.
void TstServices::noPageAsksTheUserForATerminal()
{
    static const QRegularExpression terminal(QStringLiteral("konsole|xterm|x-terminal-emulator|terminal|\\bcomando\\b|\\bcommand\\b"),
                                             QRegularExpression::CaseInsensitiveOption);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    for (const char *id : {"display", "night-light", "sound", "notifications", "power", "battery", "bluetooth", "printers", "mouse", "touchpad", "keyboard",
                           "shortcuts", "tablet", "touchscreen", "game-controllers", "device-actions", "accessibility", "text-size", "cursor-size",
                           "contrast", "reduce-motion", "on-screen-keyboard", "date-time", "language-region", "users", "login-screen", "online-accounts", "about", "legal", "updates", "update-options",
                           "privacy", "feedback"}) {
        const CatalogPage *page = c.page(QString::fromLatin1(id));
        QVERIFY2(page, id);
        QStringList texts{page->title, page->description};
        texts << page->keywords;
        for (const CatalogOption &o : page->options) {
            texts << o.title << o.description << o.keywords;
        }
        for (const QString &text : texts) {
            QVERIFY2(!terminal.match(text).hasMatch(), qPrintable(QLatin1String(id) + QStringLiteral(": ") + text));
        }
    }
}

QTEST_MAIN(TstServices)
#include "tst_services.moc"
