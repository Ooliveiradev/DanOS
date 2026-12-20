// SPDX-License-Identifier: MIT
// Paginas Tela, Som e Notificacoes (CF25, #152): os tres plugins REAIS do KDE (kcm_kscreen do pacote
// kscreen, kcm_pulseaudio do plasma-pa e kcm_notifications do plasma-workspace) carregados pelo
// ModuleHost, como no spike do ADR 0006, e abertos pelo Shell com o catalogo de producao.
// Prova que carregam; o funcionamento com servicos reais (PipeWire, compositor, monitor) fica
// **a confirmar** com o dono: o conteiner do CI nao tem PipeWire nem compositor.
// So existe com -DDANOS_SETTINGS_SYSTEM_KCMS=ON (o CI instala os tres pacotes no conteiner).
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QFileInfo>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
struct SystemPage {
    const char *pageId;
    const char *kcmId;
    const char *package;
};
// A pagina do catalogo, o plugin e o pacote do Debian que o traz.
const SystemPage kPages[] = {
    {"display", "kcm_kscreen", "kscreen"},
    {"sound", "kcm_pulseaudio", "plasma-pa"},
    {"notifications", "kcm_notifications", "plasma-workspace"},
};
} // namespace

class TstSystemHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void eachPluginIsInstalledAsAQmlKcm_data();
    void eachPluginIsInstalledAsAQmlKcm();
    void eachPluginLoadsThroughTheModuleHost_data();
    void eachPluginLoadsThroughTheModuleHost();
    void productionCatalogPointsAtThePlugins();
    void shellOpensEachPageWhenTheServicesAreUp();
    void shellKeepsWorkingAcrossTheThreePagesTwice();
    void withoutServicesTheTwoServicePagesAreUnavailableAndNotificationsStillOpens();
    void feedbackPageOpensAtTheDefaultAndWritesNothing();

private:
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    Catalog m_catalog;
};

void TstSystemHost::init()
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

void TstSystemHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): o modulo sai antes do motor
    }
    m_shell.reset();
    m_engine.reset();
    m_state.reset();
}

void TstSystemHost::eachPluginIsInstalledAsAQmlKcm_data()
{
    QTest::addColumn<QString>("kcmId");
    QTest::addColumn<QString>("package");
    for (const SystemPage &p : kPages) {
        QTest::newRow(p.pageId) << QString::fromLatin1(p.kcmId) << QString::fromLatin1(p.package);
    }
}

// O plugin esta na pasta dos modulos QML (plasma/kcms/systemsettings), nao na dos QtWidgets: e o que
// o ADR 0006 exige para o KQuickConfigModuleLoader.
void TstSystemHost::eachPluginIsInstalledAsAQmlKcm()
{
    QFETCH(QString, kcmId);
    QFETCH(QString, package);
    const KPluginMetaData meta = KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings"), kcmId);
    QVERIFY2(meta.isValid(), qPrintable(kcmId + QStringLiteral(" nao esta instalado (pacote ") + package + QLatin1Char(')')));
    QCOMPARE(ModuleHost::findMetaData(kcmId).pluginId(), kcmId);
}

void TstSystemHost::eachPluginLoadsThroughTheModuleHost_data()
{
    eachPluginIsInstalledAsAQmlKcm_data();
}

void TstSystemHost::eachPluginLoadsThroughTheModuleHost()
{
    QFETCH(QString, kcmId);
    ModuleHost host(m_engine.get());
    const bool opened = host.open(kcmId);
    QVERIFY2(opened, qPrintable(kcmId + QStringLiteral(": ") + host.error()));
    QVERIFY(host.error().isEmpty());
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

void TstSystemHost::productionCatalogPointsAtThePlugins()
{
    for (const SystemPage &p : kPages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(p.pageId));
        QVERIFY2(page, p.pageId);
        QCOMPARE(page->groupId, QStringLiteral("system"));
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(p.kcmId));
    }
}

void TstSystemHost::shellOpensEachPageWhenTheServicesAreUp()
{
    m_shell->setServiceProbe([](const QString &) { return true; });
    for (const SystemPage &p : kPages) {
        QVERIFY(m_shell->openPage(QString::fromLatin1(p.pageId)));
        QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(QLatin1String(p.pageId) + QStringLiteral(": ") + m_shell->pageMessage()));
        QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
        QVERIFY2(m_shell->host()->mainUi(), p.pageId);
        QVERIFY(m_shell->pageMessage().isEmpty());
    }
}

void TstSystemHost::shellKeepsWorkingAcrossTheThreePagesTwice()
{
    m_shell->setServiceProbe([](const QString &) { return true; });
    for (int round = 0; round < 2; ++round) {
        for (const SystemPage &p : kPages) {
            QVERIFY(m_shell->openPage(QString::fromLatin1(p.pageId)));
            QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
            QVERIFY(m_shell->host()->mainUi());
        }
    }
    // Trocar para uma pagina indisponivel (sem o servico) descarrega o modulo anterior. Nao depende de a
    // Aparencia estar instalada, que mudaria o resultado em outra maquina.
    m_shell->setServiceProbe([](const QString &) { return false; });
    QVERIFY(m_shell->openPage(QStringLiteral("display")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY(!m_shell->host()->mainUi());
}

void TstSystemHost::withoutServicesTheTwoServicePagesAreUnavailableAndNotificationsStillOpens()
{
    m_shell->setServiceProbe([](const QString &) { return false; });
    QVERIFY(m_shell->openPage(QStringLiteral("display")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("KWin")));
    QVERIFY(!m_shell->host()->mainUi());

    QVERIFY(m_shell->openPage(QStringLiteral("sound")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY(m_shell->pageMessage().contains(QStringLiteral("PipeWire")));
    QVERIFY(!m_shell->host()->mainUi());

    // As notificacoes so mexem em configuracao: nao dependem de servico e abrem.
    QVERIFY(m_shell->openPage(QStringLiteral("notifications")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QVERIFY(m_shell->host()->mainUi());
}

// CF18 (#142): o kcm_feedback (KUserFeedback, pacote plasma-workspace) e um modulo QML, carrega pelo ModuleHost e, sem
// configuracao do usuario, abre no padrao do codigo (FeedbackLevel = NoTelemetry = 0, kcms/feedback/feedbacksettings.kcfg).
// Abrir nao grava nada: o arquivo PlasmaUserFeedback nao aparece. A pagina mostra a coleta desligada, nao a esconde.
void TstSystemHost::feedbackPageOpensAtTheDefaultAndWritesNothing()
{
    QTemporaryDir config;
    QVERIFY(config.isValid());
    qputenv("XDG_CONFIG_HOME", config.path().toUtf8());
    const CatalogPage *page = m_catalog.page(QStringLiteral("feedback"));
    QVERIFY(page);
    QCOMPARE(page->groupId, QStringLiteral("privacy"));
    QCOMPARE(page->source.type, PageSource::Kcm);
    QVERIFY2(KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings"), page->source.value).isValid(),
             "kcm_feedback nao esta instalado como modulo QML (pacote plasma-workspace)");
    QVERIFY(m_shell->openPage(QStringLiteral("feedback")));
    QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
    QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
    QVERIFY(!m_shell->host()->needsSave());
    // O nivel de coleta que a pagina mostra: o modulo expoe as configuracoes (feedbackSettings.feedbackLevel).
    QObject *module = m_shell->host()->module();
    QVERIFY(module);
    QObject *settings = qvariant_cast<QObject *>(module->property("feedbackSettings"));
    QVERIFY2(settings, "o kcm_feedback nao expoe feedbackSettings");
    const QVariant level = settings->property("feedbackLevel");
    QVERIFY2(level.isValid(), "feedbackSettings sem feedbackLevel");
    QCOMPARE(level.toInt(), 0); // KUserFeedback::Provider::NoTelemetry
    QCoreApplication::processEvents();
    QVERIFY(!QFileInfo::exists(config.filePath(QStringLiteral("PlasmaUserFeedback"))));
    qunsetenv("XDG_CONFIG_HOME");
}

QTEST_MAIN(TstSystemHost)
#include "tst_systemhost.moc"
