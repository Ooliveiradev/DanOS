// SPDX-License-Identifier: MIT
// Paginas de dispositivos hospedadas (CF29, #156), em `offscreen`: o catalogo de producao e os plugins
// REAIS dos pacotes bluedevil, print-manager e plasma-desktop, instalados no conteiner do CI. Nenhum
// hardware: o teste prova que cada pagina registrada carrega (ou, no caso dos modulos QtWidgets, que
// ela fica "indisponivel" com a razao, sem erro). O funcionamento com Bluetooth, impressora, mouse e
// touchpad reais fica a confirmar (roteiro em docs/configuracoes-paginas.md).
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>

#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSet>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
// Uma pagina de dispositivos do catalogo: o id da pagina, o id do plugin e se o plugin e QML.
struct DevicePage {
    const char *page;
    const char *kcm;
    bool qml;
};

// Resultado da sonda no conteiner ubuntu:26.04 (plasma-desktop, bluedevil e print-manager de resolute):
// so kcm_touchpad (um KCModule que embrulha o QML) e kcm_solid_actions (QtWidgets) nao carregam.
const DevicePage kDevicePages[] = {
    {"bluetooth", "kcm_bluetooth", true},
    {"printers", "kcm_printer_manager", true},
    {"mouse", "kcm_mouse", true},
    {"touchpad", "kcm_touchpad", false},
    {"keyboard", "kcm_keyboard", true},
    {"shortcuts", "kcm_keys", true},
    {"tablet", "kcm_tablet", true},
    {"touchscreen", "kcm_touchscreen", true},
    {"game-controllers", "kcm_gamecontroller", true},
    {"device-actions", "kcm_solid_actions", false},
};
} // namespace

class TstDeviceHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void catalogRegistersTheDevicePagesInConnectivity();
    void everyDevicePageHasTextsAndKeywords();
    void iconsAreTheOnesTheModulesDeclare();
    void qmlModulesLoadThroughTheModuleHost_data();
    void qmlModulesLoadThroughTheModuleHost();
    void qtWidgetsModulesStayUnavailableWithAReason_data();
    void qtWidgetsModulesStayUnavailableWithAReason();
    void everyPageOpensInTheShellWithAClearState();
    void bluetoothOpensInTheWindowWithoutAnyAdapter();

private:
    void startApp(const QString &pageId);

    Catalog m_catalog;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
};

void TstDeviceHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
}

void TstDeviceHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
}

void TstDeviceHost::startApp(const QString &pageId)
{
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    // Bluetooth e Impressoras declaram `needs` (BlueZ e CUPS); o conteiner nao tem nenhum dos dois rodando. Aqui
    // o que se prova e a hospedagem do modulo: o servico "rodando" e simulado (o tst_services cobre o contrario).
    m_shell->setServiceProbe([](const QString &) { return true; });
    m_shell->setInitialPageId(pageId);
}

// As paginas estao no grupo Conectividade, na ordem do mapa (docs/configuracoes-paginas.md), e cada uma
// aponta para o plugin certo.
void TstDeviceHost::catalogRegistersTheDevicePagesInConnectivity()
{
    const CatalogGroup *connectivity = nullptr;
    for (const CatalogGroup &g : m_catalog.groups()) {
        if (g.id == QLatin1String("connectivity")) {
            connectivity = &g;
        }
    }
    QVERIFY(connectivity);
    QStringList ids;
    for (const CatalogPage &p : connectivity->pages) {
        ids << p.id;
    }
    for (const DevicePage &d : kDevicePages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(d.page));
        QVERIFY2(page, d.page);
        QCOMPARE(page->groupId, QStringLiteral("connectivity"));
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(d.kcm));
        QVERIFY2(ids.contains(page->id), d.page);
    }
    // Bluetooth vem primeiro (RF26-11), depois as impressoras (RF26-12), o mouse e o touchpad (RF26-13).
    QVERIFY(ids.indexOf(QStringLiteral("bluetooth")) < ids.indexOf(QStringLiteral("printers")));
    QVERIFY(ids.indexOf(QStringLiteral("printers")) < ids.indexOf(QStringLiteral("mouse")));
    QVERIFY(ids.indexOf(QStringLiteral("mouse")) < ids.indexOf(QStringLiteral("touchpad")));
}

void TstDeviceHost::everyDevicePageHasTextsAndKeywords()
{
    for (const DevicePage &d : kDevicePages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(d.page));
        QVERIFY2(page, d.page);
        QVERIFY2(!page->title.isEmpty() && !page->description.isEmpty() && !page->icon.isEmpty(), d.page);
        // As consultas reais em pt-BR e en-US sao conferidas no tst_search.
        QVERIFY2(page->keywords.size() >= 4, d.page);
    }
}

// O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
void TstDeviceHost::iconsAreTheOnesTheModulesDeclare()
{
    for (const DevicePage &d : kDevicePages) {
        const KPluginMetaData meta = ModuleHost::findMetaData(QString::fromLatin1(d.kcm));
        QVERIFY2(meta.isValid(), d.kcm);
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(d.page));
        QVERIFY2(page, d.page);
        QCOMPARE(page->icon, meta.iconName());
    }
}

void TstDeviceHost::qmlModulesLoadThroughTheModuleHost_data()
{
    QTest::addColumn<QString>("kcm");
    for (const DevicePage &d : kDevicePages) {
        if (d.qml) {
            QTest::newRow(d.kcm) << QString::fromLatin1(d.kcm);
        }
    }
}

void TstDeviceHost::qmlModulesLoadThroughTheModuleHost()
{
    QFETCH(QString, kcm);
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(kcm), qPrintable(host.error()));
    QVERIFY(host.mainUi());
    QVERIFY(host.error().isEmpty());
    QVERIFY(!host.notQml());
}

void TstDeviceHost::qtWidgetsModulesStayUnavailableWithAReason_data()
{
    QTest::addColumn<QString>("kcm");
    for (const DevicePage &d : kDevicePages) {
        if (!d.qml) {
            QTest::newRow(d.kcm) << QString::fromLatin1(d.kcm);
        }
    }
}

// O plugin existe e e achado, mas nao e um KCM QML: o ModuleHost recusa e marca notQml (ADR 0006).
void TstDeviceHost::qtWidgetsModulesStayUnavailableWithAReason()
{
    QFETCH(QString, kcm);
    QVERIFY2(ModuleHost::findMetaData(kcm).isValid(), qPrintable(kcm));
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY(!host.open(kcm));
    QVERIFY(host.notQml());
    QVERIFY(!host.mainUi());
}

// Pelo Shell, como o app faz: as QML ficam "ready"; as QtWidgets ficam "unavailable" com a razao e
// NUNCA "error". Nenhuma pagina fica sem estado.
void TstDeviceHost::everyPageOpensInTheShellWithAClearState()
{
    startApp(QStringLiteral("bluetooth"));
    for (const DevicePage &d : kDevicePages) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(d.page)), d.page);
        QCOMPARE(m_shell->currentPageId(), QString::fromLatin1(d.page));
        if (d.qml) {
            QVERIFY2(m_shell->pageState() == QLatin1String("ready"), d.page);
            QVERIFY2(m_shell->host()->mainUi(), d.page);
            // Abrir so carrega (load() depois do mainUi()): nao marca 'precisa salvar'.
            QVERIFY2(!m_shell->host()->needsSave(), d.page);
            QVERIFY(m_shell->pageMessage().isEmpty());
        } else {
            QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
            QVERIFY(!m_shell->host()->mainUi());
            QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("older interface")), qPrintable(m_shell->pageMessage()));
        }
    }
}

// Com o BlueZ simulado como rodando e sem adaptador algum (o conteiner nao tem hardware), a pagina abre
// inteira e o app segue aberto. O texto "nenhum adaptador" e do proprio KCM do KDE e fica a confirmar no hardware.
void TstDeviceHost::bluetoothOpensInTheWindowWithoutAnyAdapter()
{
    startApp(QStringLiteral("bluetooth"));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(win);
    QVERIFY(QTest::qWaitForWindowExposed(win));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("bluetooth"));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
}

QTEST_MAIN(TstDeviceHost)
#include "tst_devicehost.moc"
