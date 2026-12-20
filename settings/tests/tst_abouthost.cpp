// SPDX-License-Identifier: MIT
// Pagina Sobre (CF20, #144): o plugin REAL kcm_about-distro (pacote kinfocenter) hospedado pelo ModuleHost e aberto pelo Shell
// com o catalogo de producao, em `offscreen`. O arquivo kcm-about-distrorc vem do hook REAL da ISO (0130-marca), rodado sobre
// um rootfs de mentira: nome, versao do DanOS, base e site que a pagina mostra sao os que o sistema instalado grava.
// **A confirmar** (sem Plasma real, sem logo, sem dmidecode no conteiner): o icone ao lado do nome (o modulo cai no do
// os-release do conteiner, nao no do DanOS), os dados de hardware e o numero de serie oculto (helper do KAuth).
// So existe com -DDANOS_SETTINGS_POWER_KCMS=ON (o CI instala o kinfocenter no conteiner).
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QAbstractItemModel>
#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QProcess>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QSysInfo>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
QString readText(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

bool writeText(const QString &path, const QString &text)
{
    QDir().mkpath(QFileInfo(path).absolutePath());
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return false;
    }
    f.write(text.toUtf8());
    return true;
}

// Valor de `chave=` num arquivo no formato do os-release (com ou sem aspas), ou vazio.
QString keyValue(const QString &text, const QString &key)
{
    const QRegularExpression re(QStringLiteral("^%1=\"?([^\"\\n]*)\"?$").arg(QRegularExpression::escape(key)), QRegularExpression::MultilineOption);
    const auto m = re.match(text);
    return m.hasMatch() ? m.captured(1) : QString();
}

// Rotulo e valor de cada linha de um modelo de entradas do modulo (softwareEntries ou hardwareEntries).
QList<QPair<QString, QString>> entriesOf(QObject *module, const char *property)
{
    QList<QPair<QString, QString>> out;
    auto *model = qobject_cast<QAbstractItemModel *>(module->property(property).value<QObject *>());
    if (!model) {
        return out;
    }
    for (int row = 0; row < model->rowCount(); ++row) {
        auto *entry = model->data(model->index(row, 0), Qt::UserRole).value<QObject *>();
        if (!entry) {
            continue;
        }
        QString label;
        QString value;
        QMetaObject::invokeMethod(entry, "localizedLabel", Q_RETURN_ARG(QString, label));
        QMetaObject::invokeMethod(entry, "localizedValue", Q_RETURN_ARG(QString, value));
        out.append({label, value});
    }
    return out;
}

QString valueOf(const QList<QPair<QString, QString>> &entries, const QString &labelPart)
{
    for (const auto &e : entries) {
        if (e.first.contains(labelPart, Qt::CaseInsensitive)) {
            return e.second;
        }
    }
    return {};
}
} // namespace

class TstAboutHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    void hookWritesTheAboutFileFromTheInstalledSystem();
    void catalogPointsAtTheModuleInTheSystemGroup();
    void moduleIsFoundAndTheIconIsTheOneItDeclares();
    void moduleLoadsThroughTheModuleHostAndOnlyLoads();
    void moduleShowsNameVersionBaseAndSiteOfTheSystem();
    void plasmaVersionIsTheOneOfPlasmashell();
    void kernelEntryIsTheRunningKernel();
    void copiedInformationHasNoUniqueIdentifiers();
    void shellOpensThePageTwiceAndSavesAScreenshot();

private:
    QString osRelease() const { return readText(m_root.filePath(QStringLiteral("usr/lib/os-release"))); }

    QTemporaryDir m_config; // HOME e XDG_*: o kcm-about-distrorc e o resto do usuario real nunca sao tocados
    QTemporaryDir m_root;   // rootfs de mentira onde o hook roda
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    Catalog m_catalog;
};

void TstAboutHost::initTestCase()
{
    QVERIFY(m_config.isValid());
    QVERIFY(m_root.isValid());
    qputenv("HOME", m_config.path().toLocal8Bit());
    qputenv("XDG_CONFIG_HOME", m_config.filePath(QStringLiteral("config")).toLocal8Bit());
    qputenv("XDG_DATA_HOME", m_config.filePath(QStringLiteral("data")).toLocal8Bit());
    qputenv("XDG_CACHE_HOME", m_config.filePath(QStringLiteral("cache")).toLocal8Bit());
    qputenv("XDG_STATE_HOME", m_config.filePath(QStringLiteral("state")).toLocal8Bit());

    // Rootfs de origem (Kubuntu 26.04.1, como o do tests/iso/marca.bats) e a versao que o build-iso.sh grava.
    QVERIFY(writeText(m_root.filePath(QStringLiteral("usr/lib/os-release")),
                      QStringLiteral("PRETTY_NAME=\"Ubuntu 26.04.1 LTS\"\nNAME=\"Ubuntu\"\nVERSION_ID=\"26.04\"\n"
                                     "VERSION=\"26.04.1 LTS (Resolute Raccoon)\"\nVERSION_CODENAME=resolute\nID=ubuntu\nID_LIKE=debian\n"
                                     "HOME_URL=\"https://www.ubuntu.com/\"\nLOGO=ubuntu-logo\nUBUNTU_CODENAME=resolute\n")));
    QVERIFY(writeText(m_root.filePath(QStringLiteral("usr/share/danos/version")), QStringLiteral("0.2.0\n")));
    QVERIFY(QDir().mkpath(m_root.filePath(QStringLiteral("etc/xdg"))));
    // O hook REAL da ISO; o nome e os enderecos vem do iso/branding.conf, como na build.
    QProcess hook;
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("DANOS_BRANDING_ROOT"), m_root.path());
    env.insert(QStringLiteral("DANOS_BRANDING_CONF"), QStringLiteral(BRANDING_CONF));
    hook.setProcessEnvironment(env);
    hook.start(QStringLiteral("sh"), {QStringLiteral(MARCA_HOOK)});
    QVERIFY2(hook.waitForFinished(60000), "o hook nao terminou");
    QVERIFY2(hook.exitStatus() == QProcess::NormalExit && hook.exitCode() == 0,
             qPrintable(QString::fromUtf8(hook.readAllStandardError() + hook.readAllStandardOutput())));
    // O modulo procura o kcm-about-distrorc em XDG_CONFIG_HOME e depois em XDG_CONFIG_DIRS: o do rootfs vem primeiro.
    qputenv("XDG_CONFIG_DIRS", (m_root.filePath(QStringLiteral("etc/xdg")) + QStringLiteral(":/etc/xdg")).toLocal8Bit());
}

void TstAboutHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
}

void TstAboutHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): o modulo sai antes do motor
    }
    m_shell.reset();
    m_engine.reset();
    m_state.reset();
}

void TstAboutHost::hookWritesTheAboutFileFromTheInstalledSystem()
{
    const QString rc = readText(m_root.filePath(QStringLiteral("etc/xdg/kcm-about-distrorc")));
    QVERIFY2(!rc.isEmpty(), "o hook nao gravou o kcm-about-distrorc");
    QCOMPARE(keyValue(rc, QStringLiteral("Name")), QStringLiteral("DanOS"));
    QCOMPARE(keyValue(rc, QStringLiteral("Version")), QStringLiteral("0.2.0"));
    QCOMPARE(keyValue(rc, QStringLiteral("Variant")), QStringLiteral("Base: Kubuntu 26.04.1 LTS"));
    QCOMPARE(keyValue(rc, QStringLiteral("Website")), QStringLiteral("https://github.com/Ooliveiradev/DanOS"));
    // Sem logo nem arte (#40).
    QVERIFY2(!rc.contains(QStringLiteral("LogoPath")), qPrintable(rc));
    // A versao do DanOS esta no os-release (campo proprio) e e a mesma do Sobre; o VERSION_ID continua o da base.
    QCOMPARE(keyValue(osRelease(), QStringLiteral("DANOS_VERSION")), QStringLiteral("0.2.0"));
    QCOMPARE(keyValue(osRelease(), QStringLiteral("VERSION_ID")), QStringLiteral("26.04"));
}

void TstAboutHost::catalogPointsAtTheModuleInTheSystemGroup()
{
    const CatalogPage *page = m_catalog.page(QStringLiteral("about"));
    QVERIFY(page);
    QCOMPARE(page->groupId, QStringLiteral("system"));
    QCOMPARE(page->source.type, PageSource::Kcm);
    QCOMPARE(page->source.value, QStringLiteral("kcm_about-distro"));
    QVERIFY(page->needs.isEmpty());
    QStringList system;
    for (const CatalogGroup &g : m_catalog.groups()) {
        if (g.id == QLatin1String("system")) {
            for (const CatalogPage &p : g.pages) {
                system << p.id;
            }
        }
    }
    // O Sobre vem depois da Bateria e antes de Licencas e marca.
    QCOMPARE(system.indexOf(QStringLiteral("about")), system.indexOf(QStringLiteral("battery")) + 1);
    QCOMPARE(system.indexOf(QStringLiteral("legal")), system.indexOf(QStringLiteral("about")) + 1);
}

// O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
void TstAboutHost::moduleIsFoundAndTheIconIsTheOneItDeclares()
{
    const KPluginMetaData meta = ModuleHost::findMetaData(QStringLiteral("kcm_about-distro"));
    QVERIFY2(meta.isValid(), "kcm_about-distro nao esta instalado (pacote kinfocenter)");
    QCOMPARE(meta.pluginId(), QStringLiteral("kcm_about-distro"));
    QCOMPARE(m_catalog.page(QStringLiteral("about"))->icon, meta.iconName());
}

void TstAboutHost::moduleLoadsThroughTheModuleHostAndOnlyLoads()
{
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    QVERIFY(host.error().isEmpty());
    QVERIFY(!host.notQml());
    QVERIFY(host.mainUi());
    QVERIFY(host.module());
    // Pagina somente leitura: o modulo nao tem botao Aplicar nem Padroes e abrir nao marca "precisa salvar".
    QVERIFY(!host.needsSave());
    QCoreApplication::processEvents();
    QVERIFY(!host.needsSave());
    host.close();
    QVERIFY(!host.mainUi());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    host.close();
}

// O que a pagina mostra e o que o sistema instalado grava: nome, versao do DanOS (a do os-release), base e site.
void TstAboutHost::moduleShowsNameVersionBaseAndSiteOfTheSystem()
{
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    QObject *module = host.module();
    const QString version = keyValue(osRelease(), QStringLiteral("DANOS_VERSION"));
    QVERIFY(!version.isEmpty());
    const QString nameVersion = module->property("distroNameVersion").toString();
    QCOMPARE(nameVersion, QStringLiteral("DanOS ") + version);
    QCOMPARE(module->property("distroVariant").toString(), QStringLiteral("Base: Kubuntu 26.04.1 LTS"));
    QCOMPARE(module->property("distroUrl").toString(), QStringLiteral("https://github.com/Ooliveiradev/DanOS"));
    // O modulo nao inventa outra marca: o nome mostrado e so o do DanOS.
    QVERIFY2(!nameVersion.contains(QStringLiteral("Ubuntu"), Qt::CaseInsensitive), qPrintable(nameVersion));
    // O logo vem do modulo (sem LogoPath, ele usa o LOGO do os-release do sistema em que roda, ou o icone do KDE): nao e
    // arte do DanOS e fica registrado para o dono decidir (#40).
    qInfo() << "icone ao lado do nome (modulo do KDE, sem LogoPath):" << module->property("distroLogo").toString();
}

// RF19: a versao do Plasma mostrada e a de `plasmashell --version`. O modulo usa a versao do proprio kinfocenter (do mesmo
// lancamento do Plasma no Ubuntu); este teste confere que as duas coincidem no conteiner.
void TstAboutHost::plasmaVersionIsTheOneOfPlasmashell()
{
    QProcess shellVersion;
    shellVersion.start(QStringLiteral("plasmashell"), {QStringLiteral("--version")});
    const bool ran = shellVersion.waitForStarted(10000) && shellVersion.waitForFinished(60000) && shellVersion.exitCode() == 0;
    if (!ran) {
        qInfo() << "plasmashell --version:" << shellVersion.error() << shellVersion.exitStatus() << shellVersion.exitCode() << shellVersion.errorString()
                << shellVersion.readAllStandardOutput() << shellVersion.readAllStandardError() << QStandardPaths::findExecutable(QStringLiteral("plasmashell"));
        QSKIP("plasmashell --version nao rodou neste ambiente");
    }
    const QString output = QString::fromUtf8(shellVersion.readAllStandardOutput());
    const auto m = QRegularExpression(QStringLiteral("(\\d+\\.\\d+\\.\\d+)")).match(output);
    QVERIFY2(m.hasMatch(), qPrintable(output));
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    const auto software = entriesOf(host.module(), "softwareEntries");
    QVERIFY(!software.isEmpty());
    QCOMPARE(valueOf(software, QStringLiteral("Plasma")), m.captured(1));
}

void TstAboutHost::kernelEntryIsTheRunningKernel()
{
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    const auto software = entriesOf(host.module(), "softwareEntries");
    const QString kernel = valueOf(software, QStringLiteral("Kernel"));
    QVERIFY2(kernel.contains(QSysInfo::kernelVersion()), qPrintable(kernel));
}

// "Copiar informacoes" (copyToClipboardInEnglish, o botao do modulo): sem MAC, UUID, numero de serie nem nome de usuario.
void TstAboutHost::copiedInformationHasNoUniqueIdentifiers()
{
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_about-distro")), qPrintable(host.error()));
    QGuiApplication::clipboard()->clear();
    QVERIFY(QMetaObject::invokeMethod(host.module(), "copyToClipboardInEnglish"));
    const QString copied = QGuiApplication::clipboard()->text();
    QVERIFY2(!copied.isEmpty(), "o modulo nao copiou nada");
    QVERIFY2(copied.contains(QStringLiteral("DanOS")), qPrintable(copied));
    static const QRegularExpression mac(QStringLiteral("\\b[0-9A-Fa-f]{2}([:-][0-9A-Fa-f]{2}){5}\\b"));
    static const QRegularExpression uuid(QStringLiteral("\\b[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\\b"));
    static const QRegularExpression serial(QStringLiteral("serial|\\bUUID\\b|machine-id|MAC address"), QRegularExpression::CaseInsensitiveOption);
    QVERIFY2(!mac.match(copied).hasMatch(), qPrintable(copied));
    QVERIFY2(!uuid.match(copied).hasMatch(), qPrintable(copied));
    QVERIFY2(!serial.match(copied).hasMatch(), qPrintable(copied));
    const QString user = qEnvironmentVariable("USER", qEnvironmentVariable("LOGNAME"));
    if (user.size() >= 4) {
        QVERIFY2(!QRegularExpression(QStringLiteral("\\b%1\\b").arg(QRegularExpression::escape(user))).match(copied).hasMatch(), "nome de usuario na copia");
    }
    qInfo().noquote() << "texto copiado:\n" << copied;
}

// O Shell abre a pagina Sobre (duas vezes) e a janela de verdade a mostra. Com DANOS_SETTINGS_SHOT_DIR (o CI define), grava
// a captura (sobre.png) como evidencia visual: offscreen, sem Plasma real e sem 3D.
void TstAboutHost::shellOpensThePageTwiceAndSavesAScreenshot()
{
    for (int round = 0; round < 2; ++round) {
        QVERIFY(m_shell->openPage(QStringLiteral("about")));
        QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
        QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
        QVERIFY(m_shell->host()->mainUi());
    }
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(win);
    QVERIFY(QTest::qWaitForWindowExposed(win));
    QVERIFY(m_shell->openPage(QStringLiteral("about")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QTest::qWait(800); // so para o quadro final e as entradas de hardware serem desenhados; nenhuma afirmacao depende disto
    const QImage image = win->grabWindow();
    QVERIFY(!image.isNull());
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (!dir.isEmpty()) {
        QVERIFY(image.save(dir + QStringLiteral("/sobre.png")));
    }
}

QTEST_MAIN(TstAboutHost)
#include "tst_abouthost.moc"
