// SPDX-License-Identifier: MIT
// Testes da pagina Privacidade (CF18, #142, RF18, RNF06) em `offscreen`: a janela real (ui/Main.qml) abre a pagina QML propria
// (ui/pages/PrivacyPage.qml) com o PrivacyBackend criado pelo Shell (contrato do ADR 0006, adendo CF33), sobre coletores FALSOS
// (privacyfakes.h): o estado mostrado e o lido, o que nao foi lido e "Unknown" (nunca "Off"), "Turn off all" avisa antes e mostra
// o resultado por coletor. Tambem confere a busca em pt-BR e en-US e que a pagina nao abre rede nem link nem le arquivo por XHR.
#include "catalog.h"
#include "privacybackend.h"
#include "privacyfakes.h"
#include "searchindex.h"
#include "shell.h"

#include <KLocalizedContext>

#include <QFile>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include <memory>
#include <utility>

using namespace PrivacyFakes;

namespace
{
const QByteArray kQrcUrl = "qrc:/qt/qml/Danos/Settings/ui/pages/PrivacyPage.qml";

QJsonArray collectors()
{
    return QJsonDocument::fromJson(readAll(QStringLiteral(COLLECTORS_FILE))).object().value(QStringLiteral("collectors")).toArray();
}

QQuickItem *findItem(QQuickItem *root, const QString &name)
{
    if (!root) {
        return nullptr;
    }
    if (root->objectName() == name) {
        return root;
    }
    const auto kids = root->childItems();
    for (QQuickItem *kid : kids) {
        if (QQuickItem *hit = findItem(kid, name)) {
            return hit;
        }
    }
    return nullptr;
}

// Todo item com este prefixo de objectName, na ordem em que aparecem.
void collectByPrefix(QQuickItem *root, const QString &prefix, QList<QQuickItem *> *out)
{
    if (!root) {
        return;
    }
    if (root->objectName().startsWith(prefix)) {
        out->append(root);
    }
    const auto kids = root->childItems();
    for (QQuickItem *kid : kids) {
        collectByPrefix(kid, prefix, out);
    }
}
} // namespace

class TstPrivacy : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void thereAreCollectorsAndEachHasTheFieldsThePageNeeds();
    void catalogDeclaresThePageWithItsBackendAndTheAppResourcesHaveTheList();
    void pageOpensReadyWithTheBackendFromTheShell();
    void everyCollectorIsListedWithTheStateThatWasRead();
    void whatCouldNotBeReadIsUnknownNeverOff();
    void defaultOfTheImageAndAdminNoticeComeFromTheList();
    void turnOffAllWarnsFirstAndDoesNothingIfCancelled();
    void turnOffAllShowsTheResultOfEachCollector();
    void turnOffAllIsDisabledWhenEverythingIsOff();
    void withoutPermissionTheMessageSaysSo();
    void pageIsUnavailableWithoutTheList();
    void namesFollowTheLocale();
    void pageHasNoNetworkNoLinksNoXhrAndTheAppNoFileReadSwitch();
    void searchFindsThePagesInPortugueseAndEnglish_data();
    void searchFindsThePagesInPortugueseAndEnglish();
    void searchAnchorsExistInThePage();
    void capturesThePage();

private:
    // Abre a janela real com a pagina Privacidade de producao (so o endereco do QML aponta para o arquivo do codigo-fonte).
    void start(const QString &listFile = QString())
    {
        PrivacyBackend::Config c = m_env->config(m_env->entries());
        if (!listFile.isEmpty()) {
            c.collectorsFile = listFile;
        }
        PrivacyBackend::useForTesting(c);
        QByteArray json = readAll(QStringLiteral(CATALOG_FILE));
        QVERIFY(json.contains(kQrcUrl));
        json.replace(kQrcUrl, QUrl::fromLocalFile(QStringLiteral(UI_DIR "/pages/PrivacyPage.qml")).toString().toUtf8());
        QString error;
        const Catalog catalog = Catalog::fromJson(json, &error);
        QVERIFY2(error.isEmpty(), qPrintable(error));
        m_engine = std::make_unique<QQmlApplicationEngine>();
        auto *i18nContext = new KLocalizedContext(m_engine.get());
        i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
        m_engine->rootContext()->setContextObject(i18nContext);
        m_shell = std::make_unique<Shell>(catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
        m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
        m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
        QVERIFY(!m_engine->rootObjects().isEmpty());
        m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
        QVERIFY(m_win);
        QVERIFY(QTest::qWaitForWindowExposed(m_win));
    }
    QQuickItem *current() const { return m_win->property("pageStack").value<QObject *>()->property("currentItem").value<QQuickItem *>(); }
    PrivacyBackend *backend() const { return qobject_cast<PrivacyBackend *>(m_shell->backend()); }
    void openPrivacy()
    {
        QVERIFY(m_shell->openPage(QStringLiteral("privacy")));
        QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
        QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
        QVERIFY(backend());
        waitForReading();
    }
    void waitForReading() { QTRY_VERIFY_WITH_TIMEOUT(!backend()->reading() && !backend()->busy(), 15000); }
    // Com DANOS_SETTINGS_SHOT_DIR definida (o CI define), grava uma captura da janela (artefato do CI, so previa offscreen).
    void shot(const QString &name)
    {
        const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
        if (dir.isEmpty()) {
            return;
        }
        QTest::qWait(300);
        m_win->grabWindow().save(dir + QLatin1Char('/') + name + QStringLiteral(".png"));
    }
    QString textOf(const QString &name) const
    {
        QQuickItem *item = findItem(current(), name);
        return item ? item->property("text").toString() : QString();
    }

    std::unique_ptr<Environment> m_env;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_win = nullptr;
};

void TstPrivacy::init()
{
    // O idioma da pagina e o do QLocale: os testes de en-US nao dependem do ambiente do CI.
    QLocale::setDefault(QLocale(QLocale::English, QLocale::UnitedStates));
    m_env = std::make_unique<Environment>();
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
}

void TstPrivacy::cleanup()
{
    if (m_shell) {
        m_shell->shutdown();
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
    m_win = nullptr;
    PrivacyBackend::resetForTesting();
    m_env.reset();
    QLocale::setDefault(QLocale::c());
}

void TstPrivacy::thereAreCollectorsAndEachHasTheFieldsThePageNeeds()
{
    const QJsonArray list = collectors();
    QVERIFY2(list.size() >= 8, "a lista de coletores ficou curta");
    for (const QJsonValue &v : list) {
        const QJsonObject c = v.toObject();
        const QString id = c.value(QStringLiteral("id")).toString();
        QVERIFY(!id.isEmpty());
        for (const char *key : {"name", "sends"}) {
            const QJsonObject text = c.value(QLatin1String(key)).toObject();
            QVERIFY2(!text.value(QStringLiteral("pt-BR")).toString().isEmpty(), qPrintable(id + QLatin1Char('/') + QLatin1String(key)));
            QVERIFY2(!text.value(QStringLiteral("en-US")).toString().isEmpty(), qPrintable(id + QLatin1Char('/') + QLatin1String(key)));
        }
    }
}

// O contrato do ADR 0006: o catalogo declara o backend, a pagina e a lista estao no modulo QML do app (de onde o C++ le o JSON).
void TstPrivacy::catalogDeclaresThePageWithItsBackendAndTheAppResourcesHaveTheList()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    const CatalogPage *page = c.page(QStringLiteral("privacy"));
    QVERIFY(page);
    QCOMPARE(page->source.backend, QStringLiteral("privacy"));
    QVERIFY(Catalog::knownBackends().contains(QStringLiteral("privacy")));
    const QString cmake = QString::fromUtf8(readAll(QStringLiteral(UI_DIR "/../CMakeLists.txt")));
    QVERIFY(cmake.contains(QStringLiteral("ui/pages/PrivacyPage.qml")));
    QVERIFY(cmake.contains(QStringLiteral("RESOURCES\n        data/coletores.json")));
    QCOMPARE(PrivacyBackend::defaultConfig().collectorsFile, QStringLiteral(":/qt/qml/Danos/Settings/data/coletores.json"));
}

void TstPrivacy::pageOpensReadyWithTheBackendFromTheShell()
{
    start();
    openPrivacy();
    QVERIFY(findItem(current(), QStringLiteral("collectorList")));
    QVERIFY(current()->property("hasBackend").toBool());
}

void TstPrivacy::everyCollectorIsListedWithTheStateThatWasRead()
{
    m_env->state(QStringLiteral("kc-UserKey"), "2");
    m_env->state(QStringLiteral("etc-fake"), "enabled=0");
    m_env->state(QStringLiteral("unit-fake.timer"), "enabled");
    QVERIFY(writeFile(m_env->path(QStringLiteral("uaclient.conf")), "apt_news: false\n"));
    m_env->state(QStringLiteral("kc-Weird"), "banana");
    start();
    openPrivacy();
    QList<QQuickItem *> cards;
    collectByPrefix(current(), QStringLiteral("collector-"), &cards);
    QCOMPARE(cards.size(), 6);
    QCOMPARE(textOf(QStringLiteral("state-fake-user")), QStringLiteral("State now: On"));
    QCOMPARE(textOf(QStringLiteral("state-fake-file")), QStringLiteral("State now: Off"));
    QCOMPARE(textOf(QStringLiteral("state-fake-unit")), QStringLiteral("State now: On"));
    QCOMPARE(textOf(QStringLiteral("state-fake-absent")), QStringLiteral("State now: Not installed"));
    QCOMPARE(textOf(QStringLiteral("state-fake-colon")), QStringLiteral("State now: Off"));
    QCOMPARE(textOf(QStringLiteral("state-fake-weird")), QStringLiteral("State now: Unknown"));
    for (const char *id : {"fake-user", "fake-file", "fake-unit"}) {
        QVERIFY2(!textOf(QStringLiteral("sends-") + QLatin1String(id)).isEmpty(), id);
    }
}

// Regra da issue: falha de leitura aparece como "Unknown", nunca como "Off".
void TstPrivacy::whatCouldNotBeReadIsUnknownNeverOff()
{
    QVERIFY(QFile::remove(m_env->path(QStringLiteral("bin/kreadconfig6"))));
    QVERIFY(QFile::remove(m_env->path(QStringLiteral("bin/systemctl"))));
    start();
    openPrivacy();
    for (const char *id : {"fake-user", "fake-unit", "fake-weird"}) {
        const QString text = textOf(QStringLiteral("state-") + QLatin1String(id));
        QCOMPARE(text, QStringLiteral("State now: Unknown"));
    }
}

void TstPrivacy::defaultOfTheImageAndAdminNoticeComeFromTheList()
{
    start();
    openPrivacy();
    for (const char *id : {"fake-user", "fake-file"}) {
        QCOMPARE(textOf(QStringLiteral("default-") + QLatin1String(id)), QStringLiteral("Default in this image: Off"));
    }
    QQuickItem *admin = findItem(current(), QStringLiteral("admin-fake-file"));
    QVERIFY(admin);
    QVERIFY(admin->isVisible());
    QVERIFY(!findItem(current(), QStringLiteral("admin-fake-user"))->isVisible());
}

// O aviso vem antes: o botao so abre o dialogo, que lista o que pede senha; cancelar nao roda nada (nem o pkexec).
void TstPrivacy::turnOffAllWarnsFirstAndDoesNothingIfCancelled()
{
    m_env->state(QStringLiteral("kc-UserKey"), "1");
    m_env->state(QStringLiteral("unit-fake.timer"), "enabled");
    m_env->state(QStringLiteral("pkexec-mode"), "ok");
    start();
    openPrivacy();
    QQuickItem *button = findItem(current(), QStringLiteral("disableAllButton"));
    QVERIFY(button);
    QCOMPARE(button->property("text").toString(), QStringLiteral("Turn off all"));
    QVERIFY(button->property("enabled").toBool());
    QVERIFY(!current()->property("confirming").toBool());
    QVERIFY(QMetaObject::invokeMethod(button, "clicked"));
    QTRY_VERIFY(current()->property("confirming").toBool());
    // O aviso diz que o administrador sera pedido e quais coletores dependem disso.
    QVariant returned;
    QVERIFY(QMetaObject::invokeMethod(current(), "warningText", Q_RETURN_ARG(QVariant, returned)));
    const QString text = returned.toString();
    QVERIFY2(text.contains(QStringLiteral("administrator")), qPrintable(text));
    QVERIFY2(text.contains(QStringLiteral("Name fake-unit")), qPrintable(text));
    QVERIFY2(!text.contains(QStringLiteral("Name fake-user")), qPrintable(text));
    QVERIFY2(text.contains(QStringLiteral("apport")), qPrintable(text));
    // Cancelar fecha o aviso e nada muda.
    QVERIFY(QMetaObject::invokeMethod(current(), "cancelDisableAll"));
    QTRY_VERIFY(!current()->property("confirming").toBool());
    QVERIFY(!QFile::exists(m_env->path(QStringLiteral("pkexec-args"))));
    QCOMPARE(textOf(QStringLiteral("state-fake-unit")), QStringLiteral("State now: On"));
    QVERIFY(!backend()->busy());
}

void TstPrivacy::turnOffAllShowsTheResultOfEachCollector()
{
    m_env->state(QStringLiteral("kc-UserKey"), "1");
    m_env->state(QStringLiteral("etc-fake"), "enabled=1");
    m_env->state(QStringLiteral("unit-fake.timer"), "enabled");
    QVERIFY(writeFile(m_env->path(QStringLiteral("uaclient.conf")), "apt_news: true\n"));
    m_env->state(QStringLiteral("kc-Weird"), "1");
    m_env->state(QStringLiteral("pkexec-mode"), "partial");
    start();
    openPrivacy();
    QVERIFY(QMetaObject::invokeMethod(current(), "startDisableAll"));
    QTRY_VERIFY_WITH_TIMEOUT(!textOf(QStringLiteral("result-fake-user")).isEmpty(), 15000);
    waitForReading();
    QCOMPARE(textOf(QStringLiteral("result-fake-user")), QStringLiteral("Result: Turned off"));
    QCOMPARE(textOf(QStringLiteral("result-fake-file")), QStringLiteral("Result: Turned off"));
    QCOMPARE(textOf(QStringLiteral("result-fake-unit")), QStringLiteral("Result: Could not be turned off"));
    QCOMPARE(textOf(QStringLiteral("result-fake-absent")), QStringLiteral("Result: Not installed, nothing to do"));
    QCOMPARE(textOf(QStringLiteral("state-fake-user")), QStringLiteral("State now: Off"));
    QCOMPARE(textOf(QStringLiteral("state-fake-unit")), QStringLiteral("State now: On"));
    QQuickItem *outcome = findItem(current(), QStringLiteral("outcomeMessage"));
    QVERIFY(outcome);
    QVERIFY(outcome->isVisible());
    QVERIFY(textOf(QStringLiteral("outcomeMessage")).startsWith(QStringLiteral("Finished.")));
    shot(QStringLiteral("privacidade-resultado-en-US"));
}

void TstPrivacy::turnOffAllIsDisabledWhenEverythingIsOff()
{
    m_env->state(QStringLiteral("kc-UserKey"), "0");
    m_env->state(QStringLiteral("etc-fake"), "enabled=0");
    m_env->state(QStringLiteral("unit-fake.timer"), "disabled");
    QVERIFY(writeFile(m_env->path(QStringLiteral("uaclient.conf")), "apt_news: false\n"));
    m_env->state(QStringLiteral("kc-Weird"), "0");
    start();
    openPrivacy();
    QQuickItem *button = findItem(current(), QStringLiteral("disableAllButton"));
    QVERIFY(button);
    QVERIFY(!button->property("enabled").toBool());
    QVERIFY(textOf(QStringLiteral("disableAllReason")).startsWith(QStringLiteral("Nothing to turn off")));
}

void TstPrivacy::withoutPermissionTheMessageSaysSo()
{
    m_env->state(QStringLiteral("unit-fake.timer"), "enabled");
    m_env->state(QStringLiteral("pkexec-mode"), "deny");
    start();
    openPrivacy();
    QVERIFY(QMetaObject::invokeMethod(current(), "startDisableAll"));
    QTRY_VERIFY_WITH_TIMEOUT(backend()->outcome() == QStringLiteral("denied"), 15000);
    waitForReading();
    QVERIFY(textOf(QStringLiteral("outcomeMessage")).startsWith(QStringLiteral("Administrator permission was not given")));
    QCOMPARE(textOf(QStringLiteral("result-fake-unit")), QStringLiteral("Result: Not changed: administrator permission was not given"));
    QCOMPARE(textOf(QStringLiteral("state-fake-unit")), QStringLiteral("State now: On"));
}

void TstPrivacy::pageIsUnavailableWithoutTheList()
{
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: privacy")));
    start(m_env->path(QStringLiteral("nao-existe.json")));
    QVERIFY(m_shell->openPage(QStringLiteral("privacy")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY(!backend()->available());
}

void TstPrivacy::namesFollowTheLocale()
{
    start();
    openPrivacy();
    QCOMPARE(textOf(QStringLiteral("name-fake-user")), QStringLiteral("Name fake-user"));
    // Em pt-BR a pagina mostra os textos pt-BR do arquivo (a pagina e o backend sao recriados ao abrir de novo).
    QLocale::setDefault(QLocale(QLocale::Portuguese, QLocale::Brazil));
    m_shell->shutdown();
    m_engine.reset();
    m_shell.reset();
    start();
    openPrivacy();
    QCOMPARE(textOf(QStringLiteral("name-fake-user")), QStringLiteral("Nome fake-user"));
    QCOMPARE(textOf(QStringLiteral("sends-fake-user")), QStringLiteral("Envia fake-user"));
}

// RNF06: a pagina nao fala com a rede, nao abre link e nao le arquivo sozinha (sem XMLHttpRequest); o app nao liga a leitura de
// arquivo local do QML (QML_XHR_ALLOW_FILE_READ saiu do main()).
void TstPrivacy::pageHasNoNetworkNoLinksNoXhrAndTheAppNoFileReadSwitch()
{
    const QString qml = QString::fromUtf8(readAll(QStringLiteral(UI_DIR "/pages/PrivacyPage.qml")));
    QVERIFY(!qml.isEmpty());
    for (const char *forbidden : {"http://", "https://", "openUrlExternally", "WebSocket", "Qt.labs", "XMLHttpRequest", "onLinkActivated",
                                  "textFormat: Text.RichText", "<a "}) {
        QVERIFY2(!qml.contains(QLatin1String(forbidden)), forbidden);
    }
    const QString main = QString::fromUtf8(readAll(QStringLiteral(MAIN_SOURCE)));
    QVERIFY(!main.isEmpty());
    QVERIFY(!main.contains(QStringLiteral("QML_XHR_ALLOW_FILE_READ")));
    QVERIFY(!main.contains(QStringLiteral("qputenv")));
}

void TstPrivacy::searchFindsThePagesInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entryId");
    for (const char *q : {"privacidade", "telemetria", "coletores", "dados de uso", "relatorios de erro", "desligar tudo", "privacy", "telemetry",
                          "collectors", "usage data", "crash reports", "turn off all"}) {
        QTest::newRow(q) << QString::fromLatin1(q) << QStringLiteral("privacy");
    }
    for (const char *q : {"feedback de uso", "kuserfeedback", "usage feedback", "user feedback", "nivel de coleta", "collection level"}) {
        QTest::newRow(q) << QString::fromLatin1(q) << QStringLiteral("feedback");
    }
}

void TstPrivacy::searchFindsThePagesInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entryId);
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    SearchIndex index;
    index.build(c, [](const QString &s) { return s; });
    QStringList found;
    for (const SearchResult &r : index.search(query, 200)) {
        found << r.entryId.section(QLatin1Char('/'), 0, 0);
    }
    QVERIFY2(found.contains(entryId), qPrintable(query + QStringLiteral(" -> ") + found.join(QLatin1Char(','))));
}

// As ancoras das opcoes da pagina propria existem como objectName nela.
void TstPrivacy::searchAnchorsExistInThePage()
{
    start();
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const CatalogPage *page = c.page(QStringLiteral("privacy"));
    QVERIFY(page);
    QVERIFY(!page->options.isEmpty());
    openPrivacy();
    for (const CatalogOption &o : page->options) {
        QVERIFY2(!o.anchor.isEmpty(), qPrintable(o.id));
        QVERIFY2(findItem(current(), o.anchor), qPrintable(o.anchor));
    }
}

// Capturas offscreen (nao sao do Plasma real): a lista e a de verdade (coletores.json), mas os estados vem de coletores FALSOS
// (dpkg/status, systemctl e kreadconfig6 de teste); o idioma da interface e o de origem (en-US) porque o teste nao instala o .mo,
// e em pt-BR so os textos que vem do coletores.json mudam.
void TstPrivacy::capturesThePage()
{
    QVERIFY(writeFile(m_env->path(QStringLiteral("dpkg-status")),
                      "Package: plasma-workspace\nStatus: install ok installed\n\nPackage: apport\nStatus: install ok installed\n\n"
                      "Package: whoopsie\nStatus: install ok installed\n\nPackage: motd-news-config\nStatus: install ok installed\n\n"
                      "Package: ubuntu-pro-client\nStatus: install ok installed\n\nPackage: update-notifier-common\nStatus: install ok installed\n\n"));
    m_env->state(QStringLiteral("kc-PlasmaUserFeedback"), "0");
    m_env->state(QStringLiteral("unit-whoopsie.path"), "masked");
    m_env->state(QStringLiteral("unit-update-notifier-motd.timer"), "enabled");
    start(QStringLiteral(COLLECTORS_FILE));
    openPrivacy();
    shot(QStringLiteral("privacidade-estados-en-US"));
    QVERIFY(QMetaObject::invokeMethod(current(), "askDisableAll"));
    QTRY_VERIFY(current()->property("confirming").toBool());
    shot(QStringLiteral("privacidade-aviso-en-US"));
    QVERIFY(QMetaObject::invokeMethod(current(), "cancelDisableAll"));
    QLocale::setDefault(QLocale(QLocale::Portuguese, QLocale::Brazil));
    m_shell->shutdown();
    m_engine.reset();
    m_shell.reset();
    start(QStringLiteral(COLLECTORS_FILE));
    openPrivacy();
    shot(QStringLiteral("privacidade-lista-pt-BR"));
}

QTEST_MAIN(TstPrivacy)
#include "tst_privacy.moc"
