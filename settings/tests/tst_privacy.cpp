// SPDX-License-Identifier: MIT
// Testes da pagina Privacidade (CF18, #142, RF18, RNF06) em `offscreen`: a janela real (ui/Main.qml) abre a pagina QML
// propria (ui/pages/PrivacyPage.qml) com a lista de coletores de data/coletores.json. A pagina nao tem backend: todo
// estado e "Unknown" (nunca "Off" sem leitura) e "Turn off all" fica desabilitado. Tambem confere a busca em pt-BR e
// en-US e que a pagina nao abre rede nem link.
#include "catalog.h"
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

namespace
{
QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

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

QByteArray testCatalog()
{
    const QString ok = QUrl::fromLocalFile(QStringLiteral(FIXTURES_DIR "/OkPage.qml")).toString();
    const QString privacy = QUrl::fromLocalFile(QStringLiteral(UI_DIR "/pages/PrivacyPage.qml")).toString();
    return QStringLiteral("{\"version\": 1, \"groups\": [{\"id\": \"g\", \"title\": \"G\", \"pages\": ["
                          "{\"id\": \"ok\", \"title\": \"Ok\", \"icon\": \"configure\", \"description\": \"d\", \"source\": {\"type\": \"qml\", \"url\": \"%1\"}},"
                          "{\"id\": \"privacy\", \"title\": \"Privacy\", \"icon\": \"configure\", \"description\": \"d\", \"source\": {\"type\": \"qml\", \"url\": \"%2\"}}"
                          "]}]}")
        .arg(ok, privacy)
        .toUtf8();
}
} // namespace

class TstPrivacy : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void thereAreCollectorsAndEachHasTheFieldsThePageNeeds();
    void pageOpensReady();
    void everyCollectorIsListedWithUnknownState();
    void unknownIsNeverShownAsOff();
    void defaultOfTheImageComesFromTheList();
    void turnOffAllIsDisabledUntilTheStateCanBeRead();
    void namesFollowTheLocale();
    void pageHasNoNetworkAndNoLinks();
    void searchFindsThePagesInPortugueseAndEnglish_data();
    void searchFindsThePagesInPortugueseAndEnglish();
    void searchAnchorsExistInThePage();
    void capturesThePage();

private:
    QQuickItem *current() const
    {
        return m_win->property("pageStack").value<QObject *>()->property("currentItem").value<QQuickItem *>();
    }
    void openPrivacy()
    {
        QVERIFY(m_shell->openPage(QStringLiteral("privacy")));
        QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
        QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
    }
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

    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_win = nullptr;
};

void TstPrivacy::init()
{
    // O idioma da pagina e o do QLocale: os testes de en-US nao dependem do ambiente do CI.
    QLocale::setDefault(QLocale(QLocale::English, QLocale::UnitedStates));
    QString error;
    const Catalog catalog = Catalog::fromJson(testCatalog(), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(m_win);
    QVERIFY(QTest::qWaitForWindowExposed(m_win));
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

void TstPrivacy::pageOpensReady()
{
    openPrivacy();
    QVERIFY(findItem(current(), QStringLiteral("collectorList")));
}

void TstPrivacy::everyCollectorIsListedWithUnknownState()
{
    openPrivacy();
    const QJsonArray list = collectors();
    QList<QQuickItem *> cards;
    collectByPrefix(current(), QStringLiteral("collector-"), &cards);
    QCOMPARE(cards.size(), list.size());
    for (const QJsonValue &v : list) {
        const QString id = v.toObject().value(QStringLiteral("id")).toString();
        QVERIFY2(findItem(current(), QStringLiteral("collector-") + id), qPrintable(id));
        QCOMPARE(textOf(QStringLiteral("state-") + id), QStringLiteral("State now: Unknown"));
        QVERIFY2(!textOf(QStringLiteral("sends-") + id).isEmpty(), qPrintable(id));
    }
}

void TstPrivacy::unknownIsNeverShownAsOff()
{
    openPrivacy();
    QList<QQuickItem *> states;
    collectByPrefix(current(), QStringLiteral("state-"), &states);
    QCOMPARE(states.size(), collectors().size());
    for (QQuickItem *state : std::as_const(states)) {
        const QString text = state->property("text").toString();
        QVERIFY2(text.endsWith(QLatin1String("Unknown")), qPrintable(text));
        QVERIFY2(!text.contains(QLatin1String("Off")) && !text.contains(QLatin1String("On")), qPrintable(text));
    }
}

void TstPrivacy::defaultOfTheImageComesFromTheList()
{
    openPrivacy();
    for (const QJsonValue &v : collectors()) {
        const QJsonObject c = v.toObject();
        const QString id = c.value(QStringLiteral("id")).toString();
        const QString expected = c.value(QStringLiteral("isoDefault")).toString() == QLatin1String("absent") ? QStringLiteral("Not installed")
                                                                                                             : QStringLiteral("Off");
        QCOMPARE(textOf(QStringLiteral("default-") + id), QStringLiteral("Default in this image: ") + expected);
        // Quem exige administrador diz isso na pagina.
        QQuickItem *admin = findItem(current(), QStringLiteral("admin-") + id);
        QVERIFY2(admin, qPrintable(id));
        QCOMPARE(admin->isVisible(), c.value(QStringLiteral("needsAdmin")).toBool());
    }
}

void TstPrivacy::turnOffAllIsDisabledUntilTheStateCanBeRead()
{
    openPrivacy();
    QQuickItem *button = findItem(current(), QStringLiteral("disableAllButton"));
    QVERIFY(button);
    QCOMPARE(button->property("text").toString(), QStringLiteral("Turn off all"));
    QVERIFY(!button->property("enabled").toBool());
}

void TstPrivacy::namesFollowTheLocale()
{
    openPrivacy();
    const QJsonObject first = collectors().first().toObject();
    const QString id = first.value(QStringLiteral("id")).toString();
    QCOMPARE(textOf(QStringLiteral("name-") + id), first.value(QStringLiteral("name")).toObject().value(QStringLiteral("en-US")).toString());

    // Em pt-BR a pagina mostra os textos pt-BR do arquivo (a pagina e recriada ao abrir de novo).
    QLocale::setDefault(QLocale(QLocale::Portuguese, QLocale::Brazil));
    QVERIFY(m_shell->openPage(QStringLiteral("ok")));
    openPrivacy();
    QCOMPARE(textOf(QStringLiteral("name-") + id), first.value(QStringLiteral("name")).toObject().value(QStringLiteral("pt-BR")).toString());
    QCOMPARE(textOf(QStringLiteral("sends-") + id), first.value(QStringLiteral("sends")).toObject().value(QStringLiteral("pt-BR")).toString());
}

// RNF06: a pagina nao fala com a rede nem abre link sozinha. O unico XMLHttpRequest e a leitura do recurso local.
void TstPrivacy::pageHasNoNetworkAndNoLinks()
{
    const QString qml = QString::fromUtf8(readAll(QStringLiteral(UI_DIR "/pages/PrivacyPage.qml")));
    QVERIFY(!qml.isEmpty());
    QVERIFY(!qml.contains(QLatin1String("http://")));
    QVERIFY(!qml.contains(QLatin1String("https://")));
    QVERIFY(!qml.contains(QLatin1String("openUrlExternally")));
    QVERIFY(!qml.contains(QLatin1String("WebSocket")));
    QVERIFY(!qml.contains(QLatin1String("Qt.labs")));
    QCOMPARE(qml.count(QLatin1String("new XMLHttpRequest")), 1);
    QVERIFY(qml.contains(QLatin1String("Qt.resolvedUrl(\"../../data/coletores.json\")")));
    // Nenhum texto da lista e um link clicavel: os enderecos sao so texto, e a pagina nao tem Text com onLinkActivated.
    QVERIFY(!qml.contains(QLatin1String("onLinkActivated")));
    QVERIFY(!qml.contains(QLatin1String("textFormat: Text.RichText")));
    QVERIFY(!qml.contains(QLatin1String("<a ")));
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

// Capturas offscreen (nao sao do Plasma real): o idioma da interface e o de origem (en-US) porque o teste nao instala o .mo;
// em pt-BR so os textos que vem do coletores.json mudam.
void TstPrivacy::capturesThePage()
{
    openPrivacy();
    shot(QStringLiteral("privacidade-en-US"));
    QLocale::setDefault(QLocale(QLocale::Portuguese, QLocale::Brazil));
    QVERIFY(m_shell->openPage(QStringLiteral("ok")));
    openPrivacy();
    shot(QStringLiteral("privacidade-lista-pt-BR"));
}

QTEST_MAIN(TstPrivacy)
#include "tst_privacy.moc"
