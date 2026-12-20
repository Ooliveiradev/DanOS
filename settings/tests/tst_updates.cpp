// SPDX-License-Identifier: MIT
// Paginas Atualizacoes e Opcoes de atualizacao (CF35, #162, RF35, RF26-33): a pagina QML propria (ui/UpdatesPage.qml,
// que abre o Discover na secao de atualizacoes e mostra o aviso de reinicio) dentro da janela real (ui/Main.qml),
// em `offscreen`, e o plugin REAL kcm_updates do pacote kde-config-updates hospedado pelo ModuleHost (so com
// -DDANOS_SETTINGS_UPDATES_KCMS=ON, que o CI liga depois de instalar o pacote). Nada aqui instala ou verifica
// atualizacao: o Discover e um programa de teste que grava os argumentos recebidos.
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"
#include "updatesbackend.h"

#include <KLocalizedContext>
#include <KPluginMetaData>

#include <QFile>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSet>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include <memory>

namespace
{
const QByteArray kQrcUrl = "qrc:/qt/qml/Danos/Settings/ui/UpdatesPage.qml";

QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

// Programa de teste no lugar do Discover: grava os argumentos recebidos, um por linha, em $DANOS_TEST_ARGS.
QString writeFakeDiscover(const QString &dir)
{
    const QString path = dir + QStringLiteral("/plasma-discover");
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return {};
    }
    f.write("#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$DANOS_TEST_ARGS\"\n");
    f.close();
    QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    return path;
}
} // namespace

class TstUpdates : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void cleanup();

    void catalogRegistersTheTwoPages();
    void pageIsListedInTheQmlModuleOfTheApp();
    void searchOpensThePageAndFocusesTheButton();
    void keyboardOpensDiscoverInUpdateMode();
    void restartMessageFollowsTheFileAndNothingRestarts();
    void pageReadsTheSystemAgainWhenOpened();
    void pageIsUnavailableWithoutDiscover();
    void launchFailureShowsAMessage();
    void kcmUpdatesPluginLoadsThroughTheModuleHost();
    void updateSettingsPageOpensWithPackagekitAndIsUnavailableWithout();

private:
    // Janela real com a pagina `pageId` aberta. `withDiscover`: instala o Discover de teste (um programa que grava os
    // argumentos); sem ele o programa nao existe. `probe`: resposta das sondas de servico (`needs`).
    void start(bool withDiscover, const QString &pageId, bool probe = true);
    // Procura um objeto pelo objectName na arvore de objetos e na de itens visuais da pagina aberta.
    QObject *child(const char *name) const;
    // O backend que o Shell criou para a pagina aberta (nulo em pagina sem backend).
    UpdatesBackend *backend() const { return qobject_cast<UpdatesBackend *>(m_shell->backend()); }
    QQuickItem *page() const { return m_win->property("qmlPage").value<QQuickItem *>(); }
    void saveShot(const char *name);
    QString rebootFile() const { return m_dir->filePath(QStringLiteral("reboot-required")); }
    QString argsFile() const { return m_dir->filePath(QStringLiteral("args.txt")); }

    QTemporaryDir m_config; // HOME e XDG_*: o que o modulo do KDE grava nunca vai para a conta real
    std::unique_ptr<QTemporaryDir> m_dir;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<Shell> m_shell;
    Catalog m_catalog;
    QQuickWindow *m_win = nullptr;
    QByteArray m_savedArgs;
};

void TstUpdates::initTestCase()
{
    QVERIFY(m_config.isValid());
    qputenv("HOME", m_config.path().toLocal8Bit());
    qputenv("XDG_CONFIG_HOME", m_config.filePath(QStringLiteral("config")).toLocal8Bit());
    qputenv("XDG_DATA_HOME", m_config.filePath(QStringLiteral("data")).toLocal8Bit());
    qputenv("XDG_CACHE_HOME", m_config.filePath(QStringLiteral("cache")).toLocal8Bit());
    qputenv("XDG_STATE_HOME", m_config.filePath(QStringLiteral("state")).toLocal8Bit());
}

void TstUpdates::start(bool withDiscover, const QString &pageId, bool probe)
{
    m_dir = std::make_unique<QTemporaryDir>();
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_dir->isValid() && m_state->isValid());
    m_savedArgs = qgetenv("DANOS_TEST_ARGS");
    qputenv("DANOS_TEST_ARGS", argsFile().toLocal8Bit());
    const QString exe = withDiscover ? writeFakeDiscover(m_dir->path()) : m_dir->filePath(QStringLiteral("nao-existe"));
    QVERIFY(!exe.isEmpty());
    // O Shell cria o backend pela fabrica (catalogo: source.backend); o Discover e o arquivo de reinicio de teste entram aqui.
    UpdatesBackend::useForTesting(exe, rebootFile());

    // O catalogo de producao, so com o endereco da pagina QML trocado pelo arquivo (o qrc so existe no app instalado).
    QByteArray json = readAll(QStringLiteral(CATALOG_FILE));
    QVERIFY(json.contains(kQrcUrl));
    json.replace(kQrcUrl, QUrl::fromLocalFile(QStringLiteral(UI_DIR "/UpdatesPage.qml")).toString().toUtf8());
    QString error;
    m_catalog = Catalog::fromJson(json, &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));

    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setServiceProbe([probe](const QString &) { return probe; });
    m_shell->setInitialPageId(pageId);
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(m_win);
    QVERIFY(QTest::qWaitForWindowExposed(m_win));
}

QObject *TstUpdates::child(const char *name) const
{
    QList<QObject *> pending;
    if (page()) {
        pending << page();
    }
    QSet<QObject *> seen;
    while (!pending.isEmpty()) {
        QObject *o = pending.takeFirst();
        if (seen.contains(o)) {
            continue;
        }
        seen.insert(o);
        if (o->objectName() == QLatin1String(name)) {
            return o;
        }
        pending << o->children();
        if (auto *item = qobject_cast<QQuickItem *>(o)) {
            for (QQuickItem *c : item->childItems()) {
                pending << c;
            }
        }
    }
    return nullptr;
}

void TstUpdates::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina e o modulo saem antes do motor
    }
    m_win = nullptr;
    // Como nos outros testes de janela: o motor sai antes do Shell (que ele ainda le) e antes do backend.
    m_engine.reset();
    m_shell.reset();
    UpdatesBackend::resetForTesting();
    m_state.reset();
    m_dir.reset();
    if (m_savedArgs.isEmpty()) {
        qunsetenv("DANOS_TEST_ARGS");
    } else {
        qputenv("DANOS_TEST_ARGS", m_savedArgs);
    }
}

// Captura da janela (so o que o Qt desenha em offscreen, sem Plasma real). Com DANOS_SETTINGS_SHOT_DIR definida (o CI),
// grava o PNG: evidencia visual do PR, rotulada como previa do CI.
void TstUpdates::saveShot(const char *name)
{
    QTest::qWait(500); // so para o quadro final ser desenhado antes da captura; nenhuma afirmacao depende disto
    const QImage image = m_win->grabWindow();
    QVERIFY2(!image.isNull(), name);
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (!dir.isEmpty()) {
        QVERIFY2(image.save(dir + QLatin1Char('/') + QLatin1String(name) + QStringLiteral(".png")), name);
    }
}

void TstUpdates::catalogRegistersTheTwoPages()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    const CatalogPage *updates = c.page(QStringLiteral("updates"));
    QVERIFY(updates);
    QCOMPARE(updates->groupId, QStringLiteral("system"));
    QCOMPARE(updates->source.type, PageSource::Qml);
    QCOMPARE(updates->source.value.toUtf8(), kQrcUrl);
    QCOMPARE(updates->icon, QStringLiteral("system-software-update")); // o icone do proprio modulo de atualizacoes do KDE
    QVERIFY(updates->needs.isEmpty()); // `needs` so vale para KCM; a pagina mesma fica indisponivel sem o Discover
    const CatalogPage *options = c.page(QStringLiteral("update-options"));
    QVERIFY(options);
    QCOMPARE(options->groupId, QStringLiteral("system"));
    QCOMPARE(options->source.type, PageSource::Kcm);
    QCOMPARE(options->source.value, QStringLiteral("kcm_updates"));
    QCOMPARE(options->needs, QStringList{QStringLiteral("packagekit")});
}

// O arquivo QML da pagina entra no modulo do app (o endereco qrc do catalogo so existe se estiver na lista do CMake).
void TstUpdates::pageIsListedInTheQmlModuleOfTheApp()
{
    const QByteArray cmake = readAll(QStringLiteral(CMAKE_FILE));
    QVERIFY2(!cmake.isEmpty(), CMAKE_FILE);
    QVERIFY(cmake.contains("ui/UpdatesPage.qml"));
    QVERIFY(QFile::exists(QStringLiteral(UI_DIR "/UpdatesPage.qml")));
    // Um caminho so (ADR 0006, adendo CF33): o catalogo pede o backend, a fabrica o conhece e a pagina o recebe na propriedade
    // "backend"; nada de propriedade de contexto no main.cpp.
    const Catalog catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const CatalogPage *page = catalog.page(QStringLiteral("updates"));
    QVERIFY(page);
    QCOMPARE(page->source.backend, QStringLiteral("updates"));
    QVERIFY(Catalog::knownBackends().contains(QStringLiteral("updates")));
    QVERIFY(readAll(QStringLiteral(UI_DIR "/UpdatesPage.qml")).contains("property var backend"));
    QVERIFY(!readAll(QStringLiteral(MAIN_CPP)).contains("updatesBackend"));
}

// A busca leva a pagina e foca o botao: a ancora existe na pagina real.
void TstUpdates::searchOpensThePageAndFocusesTheButton()
{
    start(true, QStringLiteral("update-options"), false); // sem PackageKit: a pagina de opcoes nem carrega o modulo
    QVERIFY(!QTest::currentTestFailed());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    for (const char *entry : {"updates/check-updates", "updates/install-updates"}) {
        QVERIFY(m_shell->openPage(QStringLiteral("update-options"))); // sai da pagina, para provar a volta
        QVERIFY2(m_shell->openEntry(QString::fromLatin1(entry)), entry);
        QCOMPARE(m_shell->currentPageId(), QStringLiteral("updates"));
        QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
        QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
        QCOMPARE(m_win->property("focusedAnchor").toString(), QStringLiteral("openDiscoverButton"));
        QTRY_VERIFY(m_win->activeFocusItem());
        QTRY_COMPARE(m_win->activeFocusItem()->objectName(), QStringLiteral("openDiscoverButton"));
    }
}

// Teclado completo (RF26-33): com o foco no botao, Espaco abre o Discover na secao de atualizacoes.
void TstUpdates::keyboardOpensDiscoverInUpdateMode()
{
    start(true, QStringLiteral("updates"));
    QVERIFY(!QTest::currentTestFailed());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QObject *button = child("openDiscoverButton");
    QVERIFY(button);
    QVERIFY(!button->property("text").toString().isEmpty());
    QVERIFY(m_shell->openEntry(QStringLiteral("updates/install-updates")));
    QTRY_COMPARE(m_win->activeFocusItem() ? m_win->activeFocusItem()->objectName() : QString(), QStringLiteral("openDiscoverButton"));
    QVERIFY(!QFile::exists(argsFile())); // nada abriu antes do usuario pedir
    QTest::keyClick(m_win, Qt::Key_Space);
    QTRY_COMPARE_WITH_TIMEOUT(readAll(argsFile()), QByteArray("--mode\nupdate\n"), 10000);
    QObject *error = child("launchErrorMessage");
    QVERIFY(error);
    QVERIFY(!error->property("visible").toBool());
}

// RF35: o aviso "Reinicio necessario" so aparece com o arquivo do sistema, e nada reinicia sozinho.
void TstUpdates::restartMessageFollowsTheFileAndNothingRestarts()
{
    start(true, QStringLiteral("updates"));
    QVERIFY(!QTest::currentTestFailed());
    QObject *message = child("restartMessage");
    QVERIFY(message);
    QVERIFY(!message->property("visible").toBool());
    saveShot("atualizacoes");

    QFile f(rebootFile());
    QVERIFY(f.open(QIODevice::WriteOnly));
    f.write("*** System restart required ***\n");
    f.close();
    backend()->refresh();
    QTRY_VERIFY(message->property("visible").toBool());
    QVERIFY(message->property("text").toString().contains(QStringLiteral("nothing restarts on its own")));
    saveShot("atualizacoes-reinicio");

    // Nada reinicia: o app segue aberto na mesma pagina, o arquivo do sistema continua como estava e o Discover
    // nao foi aberto por conta propria.
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("updates"));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QVERIFY(m_win->isVisible());
    QVERIFY(QFile::exists(rebootFile()));
    QVERIFY(!QFile::exists(argsFile()));
    // Sem o arquivo, o aviso some.
    QVERIFY(QFile::remove(rebootFile()));
    backend()->refresh();
    QTRY_VERIFY(!message->property("visible").toBool());
}

// O backend nasce a cada abertura da pagina: o pedido de reinicio que o sistema fez com outra pagina aberta aparece ao abrir
// esta, sem depender de a janela ter perdido e recuperado o foco.
void TstUpdates::pageReadsTheSystemAgainWhenOpened()
{
    start(true, QStringLiteral("update-options"), false);
    QVERIFY(!QTest::currentTestFailed());
    QVERIFY(!backend()); // a pagina das opcoes nao tem backend
    QFile f(rebootFile());
    QVERIFY(f.open(QIODevice::WriteOnly));
    f.write("*** System restart required ***\n");
    f.close();
    QVERIFY(m_shell->openPage(QStringLiteral("updates")));
    QVERIFY(backend());
    QVERIFY(backend()->rebootRequired());
    QTRY_VERIFY(child("restartMessage"));
    QObject *message = child("restartMessage");
    QTRY_VERIFY(message->property("visible").toBool());
}

void TstUpdates::pageIsUnavailableWithoutDiscover()
{
    start(false, QStringLiteral("updates"));
    QVERIFY(!QTest::currentTestFailed());
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("message"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("Discover is not installed.")), qPrintable(m_shell->pageMessage()));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("not available")), qPrintable(m_shell->pageMessage()));
}

void TstUpdates::launchFailureShowsAMessage()
{
    start(true, QStringLiteral("updates"));
    QVERIFY(!QTest::currentTestFailed());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    // A busca leva o foco ao botao; so depois o Discover some (desinstalado com a janela aberta, sem a pagina ler de novo):
    // o botao avisa, sem derrubar o app. Se ele sumisse antes de a pagina abrir, ela ficaria indisponivel (outro teste).
    QVERIFY(m_shell->openEntry(QStringLiteral("updates/check-updates")));
    QTRY_COMPARE(m_win->activeFocusItem() ? m_win->activeFocusItem()->objectName() : QString(), QStringLiteral("openDiscoverButton"));
    QVERIFY(QFile::remove(m_dir->filePath(QStringLiteral("plasma-discover"))));
    QObject *error = child("launchErrorMessage");
    QVERIFY(error);
    QVERIFY(!error->property("visible").toBool());
    QTest::keyClick(m_win, Qt::Key_Space);
    QTRY_VERIFY(error->property("visible").toBool());
    QVERIFY(m_win->isVisible());
}

// O plugin do pacote kde-config-updates e um modulo QML (pasta systemsettings) e carrega pelo ModuleHost.
void TstUpdates::kcmUpdatesPluginLoadsThroughTheModuleHost()
{
#ifndef UPDATES_KCM
    QSKIP("DANOS_SETTINGS_UPDATES_KCMS desligado: o plugin kcm_updates (kde-config-updates) nao esta instalado");
#else
    const KPluginMetaData meta = KPluginMetaData::findPluginById(QStringLiteral("plasma/kcms/systemsettings"), QStringLiteral("kcm_updates"));
    QVERIFY2(meta.isValid(), "kcm_updates nao esta instalado (pacote kde-config-updates)");
    QCOMPARE(ModuleHost::findMetaData(QStringLiteral("kcm_updates")).pluginId(), QStringLiteral("kcm_updates"));
    QQmlApplicationEngine engine;
    auto *i18nContext = new KLocalizedContext(&engine);
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    engine.rootContext()->setContextObject(i18nContext);
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_updates")), qPrintable(host.error()));
    QVERIFY(host.error().isEmpty());
    QVERIFY(host.mainUi());
    QVERIFY(host.module());
    // Abrir so carrega (load() depois do mainUi()): nao marca 'precisa salvar'.
    QVERIFY(!host.needsSave());
    QCoreApplication::processEvents();
    QVERIFY(!host.needsSave());
    host.close();
    QVERIFY(!host.mainUi());
    QVERIFY2(host.open(QStringLiteral("kcm_updates")), qPrintable(host.error()));
    host.close();
#endif
}

// Com o PackageKit (ativavel ou rodando) a pagina de opcoes abre o modulo; sem ele, fica indisponivel com o motivo.
void TstUpdates::updateSettingsPageOpensWithPackagekitAndIsUnavailableWithout()
{
#ifndef UPDATES_KCM
    QSKIP("DANOS_SETTINGS_UPDATES_KCMS desligado: o plugin kcm_updates (kde-config-updates) nao esta instalado");
#else
    start(true, QStringLiteral("update-options"), true);
    QVERIFY(!QTest::currentTestFailed());
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("kcm"));
    saveShot("atualizacao-opcoes");

    m_shell->setServiceProbe([](const QString &) { return false; });
    QVERIFY(m_shell->openPage(QStringLiteral("update-options")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("PackageKit")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
#endif
}

QTEST_MAIN(TstUpdates)
#include "tst_updates.moc"
