// SPDX-License-Identifier: MIT
// A pagina Aparencia hospedada no app (CF24, #151), em `offscreen`: a janela real (ui/Main.qml),
// o catalogo de producao (data/catalog.json) e o plugin REAL kcm_danos_appearance, o mesmo do .deb
// do KCM. O QML da pagina vem do plugin (kcm/appearance/ui): nao ha copia dele em settings/. O
// `danos-appearance` e o duble dos testes do KCM, no PATH.
#include "appearanceenv.h"
#include "catalog.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KQuickConfigModule>

#include <QCoreApplication>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QProcess>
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
// Procura por objectName na arvore de objetos e de itens, inclusive contentItem e footer
// (o rodape do dialogo). `seen` evita visitar duas vezes o mesmo no.
QObject *findByName(QObject *root, const QString &name, QSet<QObject *> &seen, int depth = 0)
{
    if (!root || depth > 60 || seen.contains(root)) {
        return nullptr;
    }
    seen.insert(root);
    if (root->objectName() == name) {
        return root;
    }
    for (QObject *child : root->children()) {
        if (QObject *hit = findByName(child, name, seen, depth + 1)) {
            return hit;
        }
    }
    if (auto *item = qobject_cast<QQuickItem *>(root)) {
        for (QQuickItem *child : item->childItems()) {
            if (QObject *hit = findByName(child, name, seen, depth + 1)) {
                return hit;
            }
        }
    }
    for (const char *prop : {"contentItem", "footer"}) {
        if (QObject *hit = findByName(root->property(prop).value<QObject *>(), name, seen, depth + 1)) {
            return hit;
        }
    }
    return nullptr;
}

// Catalogo de producao mais uma pagina QML ("ok"), para trocar de pagina durante o Manter/Reverter.
QByteArray catalogWithOtherPage()
{
    QFile file(QStringLiteral(CATALOG_FILE));
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }
    QJsonObject root = QJsonDocument::fromJson(file.readAll()).object();
    QJsonArray groups = root.value(QStringLiteral("groups")).toArray();
    const QJsonObject other{
        {QStringLiteral("id"), QStringLiteral("ok")},
        {QStringLiteral("title"), QStringLiteral("Ok")},
        {QStringLiteral("icon"), QStringLiteral("configure")},
        {QStringLiteral("description"), QStringLiteral("Outra pagina")},
        {QStringLiteral("source"),
         QJsonObject{{QStringLiteral("type"), QStringLiteral("qml")},
                     {QStringLiteral("url"), QUrl::fromLocalFile(QStringLiteral(FIXTURES_DIR "/OkPage.qml")).toString()}}},
    };
    groups.append(QJsonObject{{QStringLiteral("id"), QStringLiteral("extra")}, {QStringLiteral("title"), QStringLiteral("Extra")}, {QStringLiteral("pages"), QJsonArray{other}}});
    root.insert(QStringLiteral("groups"), groups);
    return QJsonDocument(root).toJson();
}
} // namespace

class TstAppearanceHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    void pageOpensWithTheStateOfTheCli();
    void changingTheThemeCallsTheCliAndRevertRestores();
    void keepConfirmsTheChange();
    void withoutResponseTheChangeRevertsInTenSeconds();
    void withoutThreeDGlassStaysOff();
    void switchingPageDuringKeepRevertReverts();
    void closingTheAppDuringKeepRevertReverts();
    void theAppNeverWritesAppearanceConf();
    void missingCliShowsErrorAndAppStaysOpen();

private:
    // Abre o app como `--page <id>`: o Shell recebe a pagina inicial antes da janela.
    void startApp(const QString &pageId = QStringLiteral("appearance"));
    QObject *find(const QString &name) const
    {
        QSet<QObject *> seen;
        return findByName(m_shell->host()->mainUi(), name, seen);
    }
    QObject *must(const QString &name) const
    {
        QObject *o = find(name);
        if (!o) {
            qWarning("nao achei %s", qPrintable(name));
        }
        return o;
    }
    QObject *backend() const
    {
        return m_shell->host()->module() ? m_shell->host()->module()->property("backend").value<QObject *>() : nullptr;
    }
    bool backendBool(const char *name) const { return backend() && backend()->property(name).toBool(); }
    bool dialogVisible() const
    {
        QObject *dialog = find(QStringLiteral("keepRevertDialog"));
        return dialog && dialog->property("visible").toBool();
    }
    // Chama o metodo click() de um botao do QML (cartao, botao do dialogo).
    void click(const QString &name)
    {
        QObject *o = must(name);
        QVERIFY2(o, qPrintable(name));
        QVERIFY(QMetaObject::invokeMethod(o, "click"));
    }
    // Dialogo Manter/Reverter aberto e motor livre: os botoes estao habilitados.
    bool dialogReady() const { return dialogVisible() && !backendBool("busy"); }

    AppearanceEnv m_env;
    QByteArray m_path;
    Catalog m_catalog;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_win = nullptr;
};

void TstAppearanceHost::initTestCase()
{
    const QString error = m_env.setUp();
    QVERIFY2(error.isEmpty(), qPrintable(error));
    // O Shell acha o KCM pelo id, como no sistema: pasta de plugins de teste, so com o plugin da Aparencia.
    QCoreApplication::addLibraryPath(m_env.pluginDir());
}

void TstAppearanceHost::init()
{
    m_path = qgetenv("PATH"); // o teste do CLI ausente troca o PATH; cleanup() o devolve
    m_env.reset();
}

void TstAppearanceHost::cleanup()
{
    qputenv("PATH", m_path);
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
    m_win = nullptr;
}

void TstAppearanceHost::startApp(const QString &pageId)
{
    QString error;
    m_catalog = Catalog::fromJson(catalogWithOtherPage(), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));

    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setInitialPageId(pageId);
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(m_win);
    QVERIFY(QTest::qWaitForWindowExposed(m_win));
}

void TstAppearanceHost::pageOpensWithTheStateOfTheCli()
{
    m_env.reset(QStringLiteral("light"), QStringLiteral("off"), QStringLiteral("green"), 12);
    startApp();
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("appearance"));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(m_shell->pageKind(), QStringLiteral("kcm"));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
    // Sem Aplicar nem Padroes: as mudancas valem na hora.
    QVERIFY(!m_shell->host()->showApply());
    QVERIFY(!m_shell->host()->showDefaults());
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);

    // O que a pagina mostra e o que o CLI diz (o mesmo `status --json` do duble).
    QProcess cli;
    cli.start(QStringLiteral("danos-appearance"), {QStringLiteral("status"), QStringLiteral("--json")});
    QVERIFY(cli.waitForFinished(10000));
    const QJsonObject status = QJsonDocument::fromJson(cli.readAllStandardOutput()).object();
    QCOMPARE(status.value(QStringLiteral("theme")).toString(), QStringLiteral("light"));
    QCOMPARE(status.value(QStringLiteral("accent")).toString(), QStringLiteral("green"));
    QCOMPARE(status.value(QStringLiteral("blur_strength")).toInt(), 12);

    QCOMPARE(backend()->property("dark").toBool(), status.value(QStringLiteral("theme")).toString() == QLatin1String("dark"));
    QCOMPARE(backend()->property("glass").toBool(), status.value(QStringLiteral("blur")).toString() == QLatin1String("on"));
    QCOMPARE(backend()->property("accent").toString(), status.value(QStringLiteral("accent")).toString());
    QCOMPARE(backend()->property("blurStrength").toInt(), status.value(QStringLiteral("blur_strength")).toInt());

    QTRY_VERIFY(must(QStringLiteral("lightCard")));
    QVERIFY(must(QStringLiteral("lightCard"))->property("checked").toBool());
    QVERIFY(!must(QStringLiteral("darkCard"))->property("checked").toBool());
    QTRY_VERIFY(must(QStringLiteral("accent-green")));
    QVERIFY(must(QStringLiteral("accent-green"))->property("checked").toBool());
    QVERIFY(!must(QStringLiteral("glassSwitch"))->property("checked").toBool());
    // Nenhuma mudanca foi pedida so por abrir a pagina.
    QVERIFY(!dialogVisible());
    for (const QString &call : m_env.calls()) {
        QVERIFY2(call.startsWith(QLatin1String("status")), qPrintable(call));
    }
}

void TstAppearanceHost::changingTheThemeCallsTheCliAndRevertRestores()
{
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("lightCard")));
    QVERIFY(backendBool("dark"));

    click(QStringLiteral("lightCard"));
    QTRY_VERIFY_WITH_TIMEOUT(m_env.value(QStringLiteral("THEME")) == QLatin1String("light"), 10000);
    QVERIFY(m_env.calls().contains(QStringLiteral("light")));
    QTRY_VERIFY(dialogReady());
    QVERIFY(!backendBool("dark"));

    click(QStringLiteral("revertButton"));
    QTRY_VERIFY_WITH_TIMEOUT(m_env.value(QStringLiteral("THEME")) == QLatin1String("dark"), 10000);
    QTRY_VERIFY(!dialogVisible());
    QTRY_VERIFY(backendBool("dark"));
    QVERIFY(m_env.calls().contains(QStringLiteral("dark")));
}

void TstAppearanceHost::keepConfirmsTheChange()
{
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("accent-pink")));

    click(QStringLiteral("accent-pink"));
    QTRY_VERIFY_WITH_TIMEOUT(dialogReady(), 10000);
    click(QStringLiteral("keepButton"));
    QTRY_VERIFY(!dialogVisible());
    QVERIFY(!backendBool("undoAvailable"));
    QCOMPARE(m_env.value(QStringLiteral("ACCENT")), QStringLiteral("pink"));
    // Fechar a pagina depois de manter nao desfaz nada.
    QVERIFY(m_shell->openPage(QStringLiteral("ok")));
    QCOMPARE(m_env.value(QStringLiteral("ACCENT")), QStringLiteral("pink"));
}

void TstAppearanceHost::withoutResponseTheChangeRevertsInTenSeconds()
{
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("lightCard")));

    click(QStringLiteral("lightCard"));
    QTRY_VERIFY_WITH_TIMEOUT(m_env.value(QStringLiteral("THEME")) == QLatin1String("light"), 10000);
    // Sem Manter nem Reverter: o motor volta sozinho dentro da janela de 10 s (com folga para o CI).
    QTRY_VERIFY_WITH_TIMEOUT(m_env.value(QStringLiteral("THEME")) == QLatin1String("dark"), 15000);
    QTRY_VERIFY(!dialogVisible());
}

void TstAppearanceHost::withoutThreeDGlassStaysOff()
{
    m_env.reset(QStringLiteral("dark"), QStringLiteral("off"), QStringLiteral("blue"), 8, true);
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("glassBlocked"), 10000);
    QTRY_VERIFY(must(QStringLiteral("no3dMessage")));

    QVERIFY(must(QStringLiteral("no3dMessage"))->property("visible").toBool());
    QVERIFY(must(QStringLiteral("no3dHint"))->property("visible").toBool());
    QVERIFY(!must(QStringLiteral("glassSwitch"))->property("enabled").toBool());
    QVERIFY(!must(QStringLiteral("glassSwitch"))->property("checked").toBool());
    QVERIFY(!must(QStringLiteral("blurSlider"))->property("enabled").toBool());
    // Tema e destaque seguem livres.
    QVERIFY(must(QStringLiteral("lightCard"))->property("enabled").toBool());

    // Tentar ligar o vidro nao chama o CLI.
    QMetaObject::invokeMethod(must(QStringLiteral("glassSwitch")), "toggle");
    QTest::qWait(300);
    QVERIFY(!backendBool("glass"));
    for (const QString &call : m_env.calls()) {
        QVERIFY2(!call.startsWith(QLatin1String("blur")), qPrintable(call));
    }
}

void TstAppearanceHost::switchingPageDuringKeepRevertReverts()
{
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("lightCard")));
    click(QStringLiteral("lightCard"));
    QTRY_VERIFY_WITH_TIMEOUT(dialogReady(), 10000);
    QCOMPARE(m_env.value(QStringLiteral("THEME")), QStringLiteral("light"));

    // Sem escolher, o usuario vai para outra pagina: o mesmo que fechar, o motor reverte.
    const QPointer<QObject> module(m_shell->host()->module());
    QVERIFY(module);
    QVERIFY(m_shell->openPage(QStringLiteral("ok")));
    QVERIFY(module.isNull());
    QTRY_COMPARE_WITH_TIMEOUT(m_env.value(QStringLiteral("THEME")), QStringLiteral("dark"), 10000);
    const QStringList calls = m_env.calls();
    QVERIFY2(calls.lastIndexOf(QStringLiteral("dark")) > calls.indexOf(QStringLiteral("light")), qPrintable(calls.join(QLatin1Char('|'))));

    // Voltar a pagina mostra o estado revertido.
    QVERIFY(m_shell->openPage(QStringLiteral("appearance")));
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QVERIFY(backendBool("dark"));
    QVERIFY(!backendBool("undoAvailable"));
}

void TstAppearanceHost::closingTheAppDuringKeepRevertReverts()
{
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("accent-orange")));
    click(QStringLiteral("accent-orange"));
    QTRY_VERIFY_WITH_TIMEOUT(dialogReady(), 10000);
    QCOMPARE(m_env.value(QStringLiteral("ACCENT")), QStringLiteral("orange"));

    m_shell->shutdown();
    QCOMPARE(m_env.value(QStringLiteral("ACCENT")), QStringLiteral("blue"));
}

void TstAppearanceHost::theAppNeverWritesAppearanceConf()
{
    // XDG_CONFIG_HOME aponta para uma pasta so deste teste: o CLI real gravaria danos/appearance.conf
    // nela. O duble guarda o estado fora, entao qualquer arquivo ali seria escrita do proprio app.
    QVERIFY(!QFile::exists(m_env.realConfPath()));
    startApp();
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QTRY_VERIFY(must(QStringLiteral("lightCard")));
    click(QStringLiteral("lightCard"));
    QTRY_VERIFY_WITH_TIMEOUT(dialogReady(), 10000);
    click(QStringLiteral("keepButton"));
    QTRY_VERIFY(!dialogVisible());
    QTRY_VERIFY_WITH_TIMEOUT(!backendBool("busy"), 10000);
    QVERIFY(!QFile::exists(m_env.realConfPath()));
    QVERIFY(!QDir(m_env.configHome() + QStringLiteral("/danos")).exists());
    // Toda mudanca passou pelo CLI.
    QVERIFY(m_env.calls().contains(QStringLiteral("light")));
}

void TstAppearanceHost::missingCliShowsErrorAndAppStaysOpen()
{
    qputenv("PATH", QByteArrayLiteral("/nonexistent"));
    startApp();
    qputenv("PATH", m_path);
    // A pagina abre e mostra o erro com "Tentar de novo"; o app segue de pe.
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("kcm"));
    QTRY_COMPARE_WITH_TIMEOUT(backend()->property("error").toString(), QStringLiteral("cli-missing"), 10000);
    QTRY_VERIFY(must(QStringLiteral("errorMessage")));
    QVERIFY(must(QStringLiteral("errorMessage"))->property("visible").toBool());

    // Com o CLI de volta, tentar de novo (a mesma acao do botao) le o estado.
    QMetaObject::invokeMethod(backend(), "clearError");
    QMetaObject::invokeMethod(backend(), "refresh");
    QTRY_VERIFY_WITH_TIMEOUT(backendBool("loaded"), 10000);
    QVERIFY(backend()->property("error").toString().isEmpty());
}

QTEST_MAIN(TstAppearanceHost)
#include "tst_appearancehost.moc"
