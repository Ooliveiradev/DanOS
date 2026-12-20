// SPDX-License-Identifier: MIT
// Paginas Energia e Bateria (CF27, #154): os plugins REAIS do KDE (kcm_powerdevilprofilesconfig, do pacote
// powerdevil, e kcm_energyinfo, do kinfocenter) carregados pelo ModuleHost e abertos pelo Shell com o catalogo
// de producao, em `offscreen`. Prova que carregam e que o tempo para suspender, mudado na pagina hospedada, vai
// para o powerdevilrc e continua la numa leitura nova do arquivo (o que um servico reiniciado leria).
// **A confirmar** (sem notebook, UPower nem PowerDevil no conteiner): o efeito real da suspensao, da tampa e do
// botao de energia, o modo de energia ativo (power-profiles-daemon), e nivel e saude da bateria. Roteiro em
// docs/roteiro-energia-bateria.md.
// So existe com -DDANOS_SETTINGS_POWER_KCMS=ON (o CI instala powerdevil e kinfocenter no conteiner).
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KConfig>
#include <KConfigGroup>
#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QFileInfo>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
struct PowerPage {
    const char *pageId;
    const char *kcmId;
    const char *package;
};
// A pagina do catalogo, o plugin e o pacote do Debian que o traz.
const PowerPage kPages[] = {
    {"power", "kcm_powerdevilprofilesconfig", "powerdevil"},
    {"battery", "kcm_energyinfo", "kinfocenter"},
};

// Valores da chave `key` em qualquer grupo do arquivo, com o caminho do grupo (ex.: "AC/SuspendAndShutdown").
void collect(const KConfigBase &base, const QStringList &path, const QString &key, QList<QPair<QString, QVariant>> *out)
{
    for (const QString &name : base.groupList()) {
        const KConfigGroup group = base.group(name);
        const QStringList here = path + QStringList{name};
        if (group.hasKey(key)) {
            out->append({here.join(QLatin1Char('/')), QVariant(group.readEntry(key, QString()))});
        }
        collect(group, here, key, out);
    }
}
} // namespace

class TstPowerHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    void catalogPointsAtThePluginsInTheSystemGroup();
    void iconsAreTheOnesTheModulesDeclare();
    void eachPluginIsFoundByTheModuleHost_data();
    void eachPluginIsFoundByTheModuleHost();
    void moduleHostSearchOrderIsDeterministic();
    void eachPluginLoadsThroughTheModuleHost_data();
    void eachPluginLoadsThroughTheModuleHost();
    void shellOpensEachPageWhenTheServicesAreUp();
    void shellKeepsWorkingAcrossBothPagesTwice();
    void windowShowsEachPageAndSavesAScreenshot();
    void sleepTimeoutIsSavedToPowerdevilrcAndSurvivesAReload();

private:
    QTemporaryDir m_config; // HOME e XDG_* do teste: o powerdevilrc real do usuario nunca e tocado
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    Catalog m_catalog;
};

void TstPowerHost::initTestCase()
{
    QVERIFY(m_config.isValid());
    // Tudo que o teste e o modulo do KDE gravam vai para uma pasta temporaria: HOME e as pastas XDG nunca apontam para a
    // conta real de quem roda o teste.
    qputenv("HOME", m_config.path().toLocal8Bit());
    qputenv("XDG_CONFIG_HOME", m_config.filePath(QStringLiteral("config")).toLocal8Bit());
    qputenv("XDG_DATA_HOME", m_config.filePath(QStringLiteral("data")).toLocal8Bit());
    qputenv("XDG_CACHE_HOME", m_config.filePath(QStringLiteral("cache")).toLocal8Bit());
    qputenv("XDG_STATE_HOME", m_config.filePath(QStringLiteral("state")).toLocal8Bit());
}

void TstPowerHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    // Recentes num arquivo temporario: o teste nunca toca no estado real do usuario.
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
}

void TstPowerHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): o modulo sai antes do motor
    }
    m_shell.reset();
    m_engine.reset();
    m_state.reset();
}

void TstPowerHost::catalogPointsAtThePluginsInTheSystemGroup()
{
    QStringList system;
    for (const CatalogGroup &g : m_catalog.groups()) {
        if (g.id == QLatin1String("system")) {
            for (const CatalogPage &p : g.pages) {
                system << p.id;
            }
        }
    }
    // Energia e Bateria vem depois de Tela, Som e Notificacoes, nessa ordem.
    QVERIFY(system.indexOf(QStringLiteral("notifications")) < system.indexOf(QStringLiteral("power")));
    QVERIFY(system.indexOf(QStringLiteral("power")) + 1 == system.indexOf(QStringLiteral("battery")));
    for (const PowerPage &p : kPages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(p.pageId));
        QVERIFY2(page, p.pageId);
        QCOMPARE(page->groupId, QStringLiteral("system"));
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(p.kcmId));
        QVERIFY2(page->keywords.size() >= 4, p.pageId);
    }
}

// O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
void TstPowerHost::iconsAreTheOnesTheModulesDeclare()
{
    for (const PowerPage &p : kPages) {
        const KPluginMetaData meta = ModuleHost::findMetaData(QString::fromLatin1(p.kcmId));
        QVERIFY2(meta.isValid(), p.kcmId);
        QCOMPARE(m_catalog.page(QString::fromLatin1(p.pageId))->icon, meta.iconName());
    }
}

void TstPowerHost::eachPluginIsFoundByTheModuleHost_data()
{
    QTest::addColumn<QString>("kcmId");
    QTest::addColumn<QString>("package");
    for (const PowerPage &p : kPages) {
        QTest::newRow(p.pageId) << QString::fromLatin1(p.kcmId) << QString::fromLatin1(p.package);
    }
}

// kcm_energyinfo mora direto em plasma/kcms (kinfocenter), fora das pastas do systemsettings: o ModuleHost procura
// tambem ali.
void TstPowerHost::eachPluginIsFoundByTheModuleHost()
{
    QFETCH(QString, kcmId);
    QFETCH(QString, package);
    const KPluginMetaData meta = ModuleHost::findMetaData(kcmId);
    QVERIFY2(meta.isValid(), qPrintable(kcmId + QStringLiteral(" nao esta instalado (pacote ") + package + QLatin1Char(')')));
    QCOMPARE(meta.pluginId(), kcmId);
}

void TstPowerHost::eachPluginLoadsThroughTheModuleHost_data()
{
    eachPluginIsFoundByTheModuleHost_data();
}

// Ordem de busca do ModuleHost: systemsettings, systemsettings_qwidgets e, por ultimo, plasma/kcms. Cada plugin vem da
// pasta em que mora (nunca de outra de mesmo id), id que nao existe nao acha nada e caminho absoluto vale como esta.
void TstPowerHost::moduleHostSearchOrderIsDeterministic()
{
    const KPluginMetaData power = ModuleHost::findMetaData(QStringLiteral("kcm_powerdevilprofilesconfig"));
    QVERIFY(power.isValid());
    QVERIFY2(power.fileName().contains(QStringLiteral("/plasma/kcms/systemsettings/")), qPrintable(power.fileName()));
    const KPluginMetaData info = ModuleHost::findMetaData(QStringLiteral("kcm_energyinfo"));
    QVERIFY(info.isValid());
    QVERIFY2(info.fileName().contains(QStringLiteral("/plasma/kcms/kcm_energyinfo")), qPrintable(info.fileName()));
    QVERIFY2(!info.fileName().contains(QStringLiteral("/systemsettings")), qPrintable(info.fileName()));
    // Resolver duas vezes da o mesmo plugin.
    QCOMPARE(ModuleHost::findMetaData(QStringLiteral("kcm_energyinfo")).fileName(), info.fileName());
    // A busca em plasma/kcms nao e recursiva: um id so presente em systemsettings nao e achado la pelo nome da subpasta.
    QVERIFY(!ModuleHost::findMetaData(QStringLiteral("kcm_nao_existe_de_verdade")).isValid());
    QVERIFY(!ModuleHost::findMetaData(QStringLiteral("systemsettings")).isValid());
    // Caminho absoluto de um .so existente segue valendo, sem passar pela busca por id.
    QCOMPARE(ModuleHost::findMetaData(info.fileName()).fileName(), info.fileName());
}

void TstPowerHost::eachPluginLoadsThroughTheModuleHost()
{
    QFETCH(QString, kcmId);
    ModuleHost host(m_engine.get());
    const bool opened = host.open(kcmId);
    QVERIFY2(opened, qPrintable(kcmId + QStringLiteral(": ") + host.error()));
    QVERIFY(host.error().isEmpty());
    QVERIFY(!host.notQml());
    QVERIFY(host.mainUi());
    QVERIFY(host.module());
    // Abrir so carrega (load() depois do mainUi()): nao marca 'precisa salvar', nem na volta ao laco de eventos.
    QVERIFY2(!host.needsSave(), qPrintable(kcmId));
    QCoreApplication::processEvents();
    QVERIFY2(!host.needsSave(), qPrintable(kcmId));
    host.close();
    QVERIFY(!host.mainUi());
    // Abre de novo: o motor aguenta carregar e descarregar o mesmo modulo.
    QVERIFY2(host.open(kcmId), qPrintable(host.error()));
    host.close();
}

void TstPowerHost::shellOpensEachPageWhenTheServicesAreUp()
{
    // O conteiner nao tem PowerDevil nem UPower: o servico "rodando" e simulado (o tst_services cobre o contrario).
    m_shell->setServiceProbe([](const QString &) { return true; });
    for (const PowerPage &p : kPages) {
        QVERIFY(m_shell->openPage(QString::fromLatin1(p.pageId)));
        QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(QLatin1String(p.pageId) + QStringLiteral(": ") + m_shell->pageMessage()));
        QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
        QVERIFY2(m_shell->host()->mainUi(), p.pageId);
        QVERIFY(m_shell->pageMessage().isEmpty());
    }
}

void TstPowerHost::shellKeepsWorkingAcrossBothPagesTwice()
{
    m_shell->setServiceProbe([](const QString &) { return true; });
    for (int round = 0; round < 2; ++round) {
        for (const PowerPage &p : kPages) {
            QVERIFY(m_shell->openPage(QString::fromLatin1(p.pageId)));
            QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
            QVERIFY(m_shell->host()->mainUi());
        }
    }
    // Sem os servicos, a pagina seguinte fica indisponivel e o modulo anterior sai.
    m_shell->setServiceProbe([](const QString &) { return false; });
    QVERIFY(m_shell->openPage(QStringLiteral("power")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY(!m_shell->host()->mainUi());
}

// A janela de verdade (Main.qml) com cada pagina aberta, em `offscreen`. Com DANOS_SETTINGS_SHOT_DIR definida (o CI), grava
// uma captura por pagina (energia.png e bateria.png), como evidencia visual do PR. Sem Plasma real: so o que o Qt desenha.
void TstPowerHost::windowShowsEachPageAndSavesAScreenshot()
{
    m_shell->setServiceProbe([](const QString &) { return true; });
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(win);
    QVERIFY(QTest::qWaitForWindowExposed(win));
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    const char *const names[] = {"energia", "bateria"};
    int i = 0;
    for (const PowerPage &p : kPages) {
        QVERIFY(m_shell->openPage(QString::fromLatin1(p.pageId)));
        QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
        QCOMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
        QTest::qWait(500); // so para o quadro final ser desenhado antes da captura; nenhuma afirmacao depende disto
        const QImage image = win->grabWindow();
        QVERIFY2(!image.isNull(), p.pageId);
        if (!dir.isEmpty()) {
            QVERIFY2(image.save(dir + QLatin1Char('/') + QLatin1String(names[i]) + QStringLiteral(".png")), p.pageId);
        }
        ++i;
    }
}

// RF26-19, parte testavel sem notebook: mudar o tempo para suspender na pagina hospedada grava no powerdevilrc e o valor
// continua la numa leitura nova do arquivo (um KConfig novo, como um powerdevil reiniciado). O efeito da suspensao
// no hardware fica no roteiro do dono.
void TstPowerHost::sleepTimeoutIsSavedToPowerdevilrcAndSurvivesAReload()
{
    ModuleHost host(m_engine.get());
    QVERIFY2(host.open(QStringLiteral("kcm_powerdevilprofilesconfig")), qPrintable(host.error()));
    QObject *settings = host.module()->property("settings").value<QObject *>();
    QVERIFY2(settings, "o modulo nao expoe `settings`");
    QObject *ac = settings->property("profileAC").value<QObject *>();
    QVERIFY2(ac, "o modulo nao expoe `profileAC`");
    const QString key = QStringLiteral("AutoSuspendIdleTimeoutSec");
    const QVariant before = ac->property("autoSuspendIdleTimeoutSec");
    QVERIFY2(before.isValid(), "a propriedade autoSuspendIdleTimeoutSec nao existe");
    constexpr int kSeconds = 1234; // fora de qualquer valor padrao
    QVERIFY(before.toInt() != kSeconds);
    QVERIFY(ac->setProperty("autoSuspendIdleTimeoutSec", kSeconds));
    QCOMPARE(ac->property("autoSuspendIdleTimeoutSec").toInt(), kSeconds);
    // O modulo marca "precisa salvar" depois de uma volta do laco de eventos (como a interface faz ao editar): espera
    // pela condicao, sem tempo fixo.
    QTRY_VERIFY2_WITH_TIMEOUT(host.needsSave(), "o modulo nao marcou 'precisa salvar' depois da mudanca", 10000);
    host.apply();

    // Le o powerdevilrc com um KConfig novo (como um powerdevil reiniciado) e devolve o que achou, no formato "grupo=valor".
    QStringList seen;
    auto savedInAc = [&]() {
        QList<QPair<QString, QVariant>> found;
        KConfig reread(QStringLiteral("powerdevilrc"), KConfig::SimpleConfig);
        collect(reread, {}, key, &found);
        seen.clear();
        bool inAc = false;
        for (const auto &entry : found) {
            seen << entry.first + QLatin1Char('=') + entry.second.toString();
            if (entry.first.startsWith(QStringLiteral("AC/")) && entry.second.toInt() == kSeconds) {
                inAc = true;
            }
        }
        return inAc;
    };
    // O modulo pode gravar depois de uma volta do laco de eventos: repete a leitura ate gravar ou estourar o limite.
    QTRY_VERIFY2_WITH_TIMEOUT(savedInAc(),
                              qPrintable(QStringLiteral("o valor nao chegou ao powerdevilrc (achado: %1; XDG_CONFIG_HOME=%2)")
                                             .arg(seen.join(QLatin1Char(' ')), qEnvironmentVariable("XDG_CONFIG_HOME"))),
                              10000);
    // Nada foi gravado fora da pasta temporaria: o powerdevilrc do usuario real nao existe para o teste.
    QVERIFY(QFileInfo::exists(m_config.filePath(QStringLiteral("config/powerdevilrc"))));

    // Fecha e abre o modulo de novo: ele le o mesmo valor do arquivo.
    host.close();
    QVERIFY2(host.open(QStringLiteral("kcm_powerdevilprofilesconfig")), qPrintable(host.error()));
    QObject *again = host.module()->property("settings").value<QObject *>()->property("profileAC").value<QObject *>();
    QVERIFY(again);
    QCOMPARE(again->property("autoSuspendIdleTimeoutSec").toInt(), kSeconds);
}

QTEST_MAIN(TstPowerHost)
#include "tst_powerhost.moc"
