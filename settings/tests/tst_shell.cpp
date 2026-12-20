// SPDX-License-Identifier: MIT
// Testes do shell (CF22, #149) em `offscreen`: carrega a janela real (ui/Main.qml) com um
// catalogo de teste e confere grupos, carregamento das paginas, falhas, botoes, teclado,
// nomes acessiveis e as metas provisorias de primeiro quadro e memoria.
#include "catalog.h"
#include "launch.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KQuickConfigModule>

#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QKeySequence>
#include <QLocale>
#include <QMetaObject>
#include <QPointer>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QTimer>
#include <QUrl>
#include <memory>

namespace
{
QString fixture(const char *name)
{
    return QUrl::fromLocalFile(QStringLiteral(FIXTURES_DIR "/") + QLatin1String(name)).toString();
}

QString page(const QString &id, const QString &title, const QString &sourceJson)
{
    return QStringLiteral("{\"id\": \"%1\", \"title\": \"%2\", \"icon\": \"configure\", \"description\": \"About %2\", \"source\": %3}")
        .arg(id, title, sourceJson);
}

QString qml(const char *file)
{
    return QStringLiteral("{\"type\": \"qml\", \"url\": \"%1\"}").arg(fixture(file));
}

// Pagina com opcoes para a busca (CF23): "Zebra switch" leva ao controle `target`, e "Missing control"
// aponta para uma ancora que nao existe.
QString anchorPage()
{
    return QStringLiteral("{\"id\": \"anchor\", \"title\": \"Anchor page\", \"icon\": \"configure\", \"description\": \"Has options\","
                          " \"keywords\": [\"ancora\"], \"source\": %1,"
                          " \"options\": [{\"id\": \"zebra\", \"title\": \"Zebra switch\", \"anchor\": \"target\", \"keywords\": [\"listrado\"]},"
                          " {\"id\": \"ghost\", \"title\": \"Ghost option\", \"anchor\": \"missing\"}]}")
        .arg(qml("AnchorPage.qml"));
}

// Paginas boas (QML, KCM com botoes e indisponivel) e defeituosas, em 3 grupos (um vazio).
QByteArray testCatalog()
{
    const QString kcm = QStringLiteral("{\"type\": \"kcm\", \"id\": \"%1\"}").arg(QStringLiteral(PROBE_KCM));
    const QString kcmMissing = QStringLiteral("{\"type\": \"kcm\", \"id\": \"kcm_does_not_exist\"}");
    const QString none = QStringLiteral("{\"type\": \"none\"}");
    const QStringList basics{
        page(QStringLiteral("ok"), QStringLiteral("Ok"), qml("OkPage.qml")),
        page(QStringLiteral("probe"), QStringLiteral("Probe"), kcm),
        page(QStringLiteral("unavailable"), QStringLiteral("Unavailable"), qml("UnavailablePage.qml")),
    };
    const QStringList problems{
        page(QStringLiteral("broken"), QStringLiteral("Broken"), qml("BrokenPage.qml")),
        page(QStringLiteral("missing-import"), QStringLiteral("Missing import"), qml("MissingImportPage.qml")),
        page(QStringLiteral("missing-kcm"), QStringLiteral("Missing KCM"), kcmMissing),
        page(QStringLiteral("no-permission"), QStringLiteral("No permission"), qml("NoPermissionPage.qml")),
        page(QStringLiteral("bad-state"), QStringLiteral("Bad state"), qml("BadStatePage.qml")),
        page(QStringLiteral("no-source"), QStringLiteral("No source"), none),
    };
    return QStringLiteral("{\"version\": 1, \"groups\": [{\"id\": \"basics\", \"title\": \"Basics\", \"pages\": [%1]},"
                          "{\"id\": \"empty\", \"title\": \"Empty\", \"pages\": []},"
                          "{\"id\": \"problems\", \"title\": \"Problems\", \"pages\": [%2]},"
                          "{\"id\": \"more\", \"title\": \"More\", \"pages\": [%3,%4]}]}")
        .arg(basics.join(QLatin1Char(',')), problems.join(QLatin1Char(',')),
             page(QStringLiteral("fields"), QStringLiteral("Fields"), qml("FieldsPage.qml")), anchorPage())
        .toUtf8();
}
qint64 rssKiB()
{
    QFile f(QStringLiteral("/proc/self/status"));
    if (!f.open(QIODevice::ReadOnly)) {
        return -1;
    }
    for (const QByteArray &line : f.readAll().split('\n')) {
        if (line.startsWith("VmRSS:")) {
            return line.mid(6).trimmed().split(' ').first().toLongLong();
        }
    }
    return -1;
}
} // namespace

class TstShell : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void groupsAndItems();
    void loadsEachGoodPage();
    void brokenPagesShowMessageAndAppStaysOpen();
    void missingKcmShowsMessage();
    void unavailableAndNoPermissionStates();
    void unknownPageIsIgnored();
    void secondRunOpensTheRequestedPageInTheSameWindow();
    void secondRunWithUnknownPageOpensTheFirst();
    void secondRunPassesTheActivationTokenToTheWindow();
    void hostCallsLoadOnTheModule();
    void ctrlFOnTheSidebarFocusesTheSearchBox();
    void ctrlFInsideAHostedKcmPageFocusesTheSearchBox();
    void ctrlFLeavesTheSearchFieldOfThePageAlone();
    void ctrlFIsOffInsideAPopup();
    void ctrlFIsOffWhileAnotherWindowIsActive();
    void secondRunWithoutPageOnlyBringsTheWindowBack();
    void secondRunWithInvalidArgumentsStillBringsTheWindowBack();
    void kcmButtonsFollowTheModule();
    void footerButtonsStayInPageArea_data();
    void footerButtonsStayInPageArea();
    void keyboardOnly();
    void escapeReturnsToSidebar();
    void escapeLeavesFieldsAndPopupsAlone();
    void everySidebarItemHasAnAccessibleName();
    void searchBoxIsReachableAndNamed();
    void searchOpensPageAndFocusesAnchor();
    void searchByMouseClickAndRecents();
    void searchUsesKcmPluginKeywords();
    void searchWithoutResultShowsMessage();
    void searchEscapeClosesAndReturnsToSidebar();
    void searchWorksAfterSecondRunOpensAPage();
    void startupBudget();
    // Por ultimo: roda um exec() de verdade e deixa a janela fechada.
    void closingTheLastWindowEndsTheEventLoop();

private:
    QString state() const { return m_shell->pageState(); }
    QString shown() const { return m_win->property("shownKind").toString(); }
    QQuickItem *sidebar() const { return m_win->property("sidebarItem").value<QQuickItem *>(); }
    // Ctrl+F de verdade: o QTest::keyClick passa pelo ShortcutOverride e pelo mapa de atalhos do Qt, o
    // caminho da sessao real (D4: um Shortcut de QML ambiguo engolia a tecla la e aqui).
    void pressFind() { QTest::keyClick(m_win, Qt::Key_F, Qt::ControlModifier); }
    QQuickItem *currentPage() const
    {
        return m_win->property("pageStack").value<QObject *>()->property("currentItem").value<QQuickItem *>();
    }
    static QQuickItem *findByClass(QQuickItem *item, const char *fragment)
    {
        if (!item) {
            return nullptr;
        }
        if (QByteArray(item->metaObject()->className()).contains(fragment)) {
            return item;
        }
        const auto kids = item->childItems();
        for (QQuickItem *kid : kids) {
            if (QQuickItem *hit = findByClass(kid, fragment)) {
                return hit;
            }
        }
        return nullptr;
    }    // Digita no item com foco, tecla a tecla (QTest::keyClicks so existe para QWidget).
    void typeText(const QString &text)
    {
        for (const QChar c : text) {
            QTest::keyClick(m_win, c.toLatin1());
        }
    }
    QQuickItem *searchField() const { return m_win->findChild<QQuickItem *>(QStringLiteral("searchField")); }
    QQuickItem *searchResults() const { return m_win->findChild<QQuickItem *>(QStringLiteral("searchResults")); }
    void open(const QString &id)
    {
        QVERIFY(m_shell->openPage(id));
        QVERIFY(m_win->isVisible());
    }
    // Com DANOS_SETTINGS_SHOT_DIR definida, grava uma captura da janela (artefato do CI).
    void shot(const QString &name)
    {
        const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
        if (dir.isEmpty()) {
            return;
        }
        QTest::qWait(300);
        m_win->grabWindow().save(dir + QLatin1Char('/') + name + QStringLiteral(".png"));
    }

    QElapsedTimer m_clock;
    Catalog m_catalog;
    // O Shell sobrevive ao motor (cleanup() descarrega a pagina e desfaz o motor primeiro).
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QSignalSpy> m_frames;
    QQuickWindow *m_win = nullptr;
};

void TstShell::init()
{
    m_clock.start();
    QString error;
    m_catalog = Catalog::fromJson(testCatalog(), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));

    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    // Recentes num arquivo temporario: o teste nunca toca no estado real do usuario.
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setSynonyms(QList<QStringList>{QStringList{QStringLiteral("listras"), QStringLiteral("zebra")}});
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(m_win);
    m_frames = std::make_unique<QSignalSpy>(m_win, &QQuickWindow::frameSwapped);
    QVERIFY(QTest::qWaitForWindowExposed(m_win));
}

void TstShell::cleanup()
{
    m_frames.reset();
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
    m_win = nullptr;
}

void TstShell::groupsAndItems()
{
    // 11 paginas em 3 grupos com paginas; o grupo vazio nao aparece.
    QCOMPARE(m_shell->sidebar()->rowCount(), 11);
    QCOMPARE(m_shell->sidebar()->index(0).data(SidebarModel::GroupTitleRole).toString(), QStringLiteral("Basics"));
    QCOMPARE(m_shell->sidebar()->index(3).data(SidebarModel::GroupTitleRole).toString(), QStringLiteral("Problems"));
    // A primeira pagina abre sozinha.
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    QCOMPARE(state(), QStringLiteral("ready"));
    QCOMPARE(shown(), QStringLiteral("qml"));
    QCOMPARE(m_win->title(), m_shell->appName());
}

void TstShell::loadsEachGoodPage()
{
    open(QStringLiteral("probe"));
    QCOMPARE(state(), QStringLiteral("ready"));
    QCOMPARE(shown(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
    const QPointer<QObject> moduleGuard(m_shell->host()->module());
    QVERIFY(moduleGuard);
    QCOMPARE(m_win->property("pageDepth").toInt(), 1);
    shot(QStringLiteral("kcm-com-botoes"));

    open(QStringLiteral("ok"));
    QCOMPARE(state(), QStringLiteral("ready"));
    QCOMPARE(shown(), QStringLiteral("qml"));
    QVERIFY(!m_shell->host()->mainUi()); // o modulo da pagina anterior foi descarregado
    QVERIFY(!m_shell->host()->module());
    QVERIFY(moduleGuard.isNull()); // e destruido, nao so solto (sem vazamento ao trocar de pagina)
    QCOMPARE(m_win->property("pageDepth").toInt(), 1);
}

void TstShell::brokenPagesShowMessageAndAppStaysOpen()
{
    for (const QString &id : {QStringLiteral("broken"), QStringLiteral("missing-import"), QStringLiteral("bad-state")}) {
        QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: page .* failed to load")));
        open(id);
        QCOMPARE(state(), QStringLiteral("error"));
        QCOMPARE(shown(), QStringLiteral("message"));
        QVERIFY2(!m_win->property("shownMessage").toString().isEmpty(), qPrintable(id));
        QVERIFY(m_win->isVisible());
    }
    // O app segue de pe: uma pagina boa abre depois das defeituosas.
    open(QStringLiteral("ok"));
    QCOMPARE(shown(), QStringLiteral("qml"));
}

void TstShell::missingKcmShowsMessage()
{
    QTest::ignoreMessage(QtWarningMsg, QRegularExpression(QStringLiteral("danos-settings: page missing-kcm failed to load")));
    open(QStringLiteral("missing-kcm"));
    // Pacote do modulo ausente: indisponivel, com o motivo na mensagem (nao e falha generica).
    QCOMPARE(state(), QStringLiteral("unavailable"));
    QCOMPARE(shown(), QStringLiteral("message"));
    QVERIFY2(m_win->property("shownMessage").toString().contains(QStringLiteral("not installed")),
             qPrintable(m_win->property("shownMessage").toString()));
    QVERIFY(m_win->isVisible());
}

void TstShell::unavailableAndNoPermissionStates()
{
    open(QStringLiteral("unavailable"));
    QCOMPARE(state(), QStringLiteral("unavailable"));
    QCOMPARE(shown(), QStringLiteral("message"));
    QVERIFY(m_win->property("shownMessage").toString().contains(QStringLiteral("Sem Btrfs.")));
    shot(QStringLiteral("pagina-indisponivel"));

    open(QStringLiteral("no-permission"));
    QCOMPARE(state(), QStringLiteral("noPermission"));
    QCOMPARE(shown(), QStringLiteral("message"));

    open(QStringLiteral("no-source"));
    QCOMPARE(state(), QStringLiteral("unavailable"));
    QCOMPARE(shown(), QStringLiteral("message"));
}

void TstShell::unknownPageIsIgnored()
{
    QVERIFY(!m_shell->openPage(QStringLiteral("nope")));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    QCOMPARE(shown(), QStringLiteral("qml"));
}

// Segunda execucao (KDBusService entrega os argumentos): a mesma janela troca de pagina, sem
// abrir outra. O processo real e coberto por tst_instance.
void TstShell::secondRunOpensTheRequestedPageInTheSameWindow()
{
    const int windowsBefore = QGuiApplication::allWindows().size();
    QString warning;
    QVERIFY(Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--page"), QStringLiteral("probe")}, m_catalog, m_shell.get(), m_win, &warning));
    QVERIFY2(warning.isEmpty(), qPrintable(warning));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("probe"));
    QCOMPARE(shown(), QStringLiteral("kcm"));
    QVERIFY(m_win->isVisible());
    QCOMPARE(QGuiApplication::allWindows().size(), windowsBefore);
}

// D5: a janela e ativada com o token xdg-activation da segunda execucao (o KDBusService o deixa em
// XDG_ACTIVATION_TOKEN durante o tratamento). Sem o token o KWin do Wayland so pisca o botao.
void TstShell::secondRunPassesTheActivationTokenToTheWindow()
{
    // O teste nao depende do ambiente de quem o roda (um lancador do KDE deixa o token no ambiente).
    qunsetenv("XDG_ACTIVATION_TOKEN");
    QWindow *seenWindow = nullptr;
    QString seenToken = QStringLiteral("nao chamado");
    int calls = 0;
    const Launch::WindowActivator spy = [&](QWindow *w, const QString &t) {
        seenWindow = w;
        seenToken = t;
        ++calls;
    };
    QString warning;

    qputenv("XDG_ACTIVATION_TOKEN", "token-de-teste-123");
    QVERIFY(Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--page"), QStringLiteral("probe")}, m_catalog, m_shell.get(), m_win, &warning, spy));
    qunsetenv("XDG_ACTIVATION_TOKEN");
    QCOMPARE(calls, 1);
    QCOMPARE(seenWindow, m_win);
    QCOMPARE(seenToken, QStringLiteral("token-de-teste-123"));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("probe"));

    // Sem token (execucao a partir de um terminal): ativa mesmo assim, com token vazio.
    QVERIFY(Launch::handleActivation({QStringLiteral("danos-settings")}, m_catalog, m_shell.get(), m_win, &warning, spy));
    QCOMPARE(calls, 2);
    QVERIFY(seenToken.isEmpty());

    // Argumentos invalidos tambem trazem a janela (o usuario tentou abrir o app), com o token.
    qputenv("XDG_ACTIVATION_TOKEN", "outro-token");
    QVERIFY(!Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--bogus")}, m_catalog, m_shell.get(), m_win, &warning, spy));
    qunsetenv("XDG_ACTIVATION_TOKEN");
    QCOMPARE(calls, 3);
    QCOMPARE(seenToken, QStringLiteral("outro-token"));

    // A ativacao real (KWindowSystem) nao quebra sem Wayland: na plataforma offscreen e nula.
    Launch::activateWindowWithToken(m_win, QStringLiteral("t"));
    Launch::activateWindowWithToken(nullptr, QStringLiteral("t"));
}

// D3: o KCM do KDE so monta o conteudo em load() (kcm_kscreen cria o modelo das saidas la); o host
// tem de chama-lo, como o systemsettings. O KCM de teste nao carrega no construtor, como o kcm_kscreen.
void TstShell::hostCallsLoadOnTheModule()
{
    open(QStringLiteral("probe"));
    QVERIFY(m_shell->host()->module());
    QCOMPARE(m_shell->host()->module()->property("loadCount").toInt(), 1);
    // Abrir so carrega: nao grava, nao restaura padroes e nao marca 'precisa salvar' (como o systemsettings).
    QCOMPARE(m_shell->host()->module()->property("saveCount").toInt(), 0);
    QCOMPARE(m_shell->host()->module()->property("defaultsCount").toInt(), 0);
    QVERIFY(!m_shell->host()->needsSave());
    QCOMPARE(m_shell->host()->module()->property("value").toInt(), m_shell->host()->module()->property("saved").toInt());
    // Restaurar (reset) recarrega pelo mesmo caminho.
    m_shell->host()->reset();
    QCOMPARE(m_shell->host()->module()->property("loadCount").toInt(), 2);
}

// D4: com o foco na barra lateral, Ctrl+F (tecla de verdade) leva o foco a caixa de busca.
void TstShell::ctrlFOnTheSidebarFocusesTheSearchBox()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    sidebar()->forceActiveFocus();
    QTRY_VERIFY(sidebar()->hasActiveFocus());
    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());
    typeText(QStringLiteral("a"));
    QCOMPARE(searchField()->property("text").toString(), QStringLiteral("a"));
}

// D4, o caso que falhou na VM: foco num controle de um KCM hospedado (outro contexto QML, dentro da
// pagina do modulo). Ctrl+F leva o foco a caixa e o texto digitado vai para ela.
void TstShell::ctrlFInsideAHostedKcmPageFocusesTheSearchBox()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    open(QStringLiteral("probe"));
    QCOMPARE(shown(), QStringLiteral("kcm"));
    QQuickItem *moduleUi = m_shell->host()->mainUi();
    QVERIFY(moduleUi);
    QQuickItem *spin = findByClass(moduleUi, "SpinBox");
    QVERIFY(spin);
    spin->forceActiveFocus();
    QTRY_VERIFY(m_win->activeFocusItem() && moduleUi->isAncestorOf(m_win->activeFocusItem()));
    pressFind();
    QTRY_VERIFY2(searchField()->hasActiveFocus(),
                 m_win->activeFocusItem() ? m_win->activeFocusItem()->metaObject()->className() : "nenhum");
    typeText(QStringLiteral("o"));
    QCOMPARE(searchField()->property("text").toString(), QStringLiteral("o"));
}

// D4: a pagina tem uma busca propria (Kirigami.SearchField com Ctrl+F, como a de um KCM). Com o foco
// fora dela, Ctrl+F e do app (antes os dois atalhos ficavam ambiguos e nenhum agia); com o foco nela,
// o app nao o rouba.
void TstShell::ctrlFLeavesTheSearchFieldOfThePageAlone()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    open(QStringLiteral("fields"));
    QQuickItem *page = currentPage();
    QVERIFY(page);

    QMetaObject::invokeMethod(page, "focusField");
    QTRY_VERIFY(page->property("fieldFocused").toBool());
    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());

    QMetaObject::invokeMethod(page, "focusModuleSearch");
    QTRY_VERIFY(page->property("moduleSearchFocused").toBool());
    pressFind();
    QTest::qWait(100);
    QVERIFY(page->property("moduleSearchFocused").toBool());
    QVERIFY(!searchField()->hasActiveFocus());
}

// D4: com um popup ou dialogo aberto e com o foco (um Manter/Reverter), Ctrl+F nao tira o foco dele, e o
// Esc continua fechando o popup.
void TstShell::ctrlFIsOffInsideAPopup()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    open(QStringLiteral("fields"));
    QQuickItem *page = currentPage();
    QVERIFY(page);

    QMetaObject::invokeMethod(page, "openPopup");
    QTRY_VERIFY(page->property("popupOpen").toBool());
    pressFind();
    QTest::qWait(100);
    QVERIFY(page->property("popupOpen").toBool());
    QVERIFY(!searchField()->hasActiveFocus());

    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY(!page->property("popupOpen").toBool());
    sidebar()->forceActiveFocus();
    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());
}

// D4: Ctrl+F em outra janela do app (um dialogo de arquivo aberto por um KCM) nao abre a busca desta.
void TstShell::ctrlFIsOffWhileAnotherWindowIsActive()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    sidebar()->forceActiveFocus();
    QTRY_VERIFY(sidebar()->hasActiveFocus());

    QQuickWindow other;
    other.resize(120, 80);
    other.show();
    other.requestActivate();
    QVERIFY(QTest::qWaitForWindowActive(&other));
    QTest::keyClick(&other, Qt::Key_F, Qt::ControlModifier);
    QTest::qWait(100);
    QVERIFY(!searchField()->hasActiveFocus());
    QVERIFY(!m_win->property("searchBox").value<QObject *>()->property("opened").toBool());
}
void TstShell::secondRunWithUnknownPageOpensTheFirst()
{
    open(QStringLiteral("probe"));
    QString warning;
    QVERIFY(Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--page"), QStringLiteral("nope")}, m_catalog, m_shell.get(), m_win, &warning));
    QVERIFY2(warning.contains(QStringLiteral("\"nope\"")), qPrintable(warning));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    QCOMPARE(shown(), QStringLiteral("qml"));
}

void TstShell::secondRunWithoutPageOnlyBringsTheWindowBack()
{
    open(QStringLiteral("probe"));
    m_win->hide();
    QVERIFY(!m_win->isVisible());
    QString warning;
    // Com o nome do programa so, ou com lista vazia (ativacao D-Bus sem argumentos).
    for (const QStringList &args : {QStringList{QStringLiteral("danos-settings")}, QStringList{}}) {
        QVERIFY(Launch::handleActivation(args, m_catalog, m_shell.get(), m_win, &warning));
        QVERIFY(warning.isEmpty());
        QVERIFY(m_win->isVisible());
        QCOMPARE(m_shell->currentPageId(), QStringLiteral("probe")); // a pagina nao muda
        m_win->hide();
    }
}

void TstShell::secondRunWithInvalidArgumentsStillBringsTheWindowBack()
{
    open(QStringLiteral("probe"));
    m_win->hide();
    QString warning;
    QVERIFY(!Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--bogus")}, m_catalog, m_shell.get(), m_win, &warning));
    QVERIFY(!warning.isEmpty());
    QVERIFY(m_win->isVisible());
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("probe"));
    warning.clear();
    QVERIFY(!Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("loose")}, m_catalog, m_shell.get(), m_win, &warning));
    QVERIFY2(warning.contains(QStringLiteral("loose")), qPrintable(warning));
}

// Fechar a ultima janela encerra o laco de eventos (quitOnLastWindowClosed): o app nao fica
// residente. Roda um exec() de verdade; o temporizador de seguranca evita travar o teste.
void TstShell::closingTheLastWindowEndsTheEventLoop()
{
    QVERIFY(QGuiApplication::quitOnLastWindowClosed());
    bool timedOut = false;
    QTimer::singleShot(0, m_win, [this] { m_win->close(); });
    QTimer failsafe;
    failsafe.setSingleShot(true);
    connect(&failsafe, &QTimer::timeout, this, [&timedOut] {
        timedOut = true;
        QCoreApplication::quit();
    });
    failsafe.start(10000);
    QCoreApplication::exec();
    QVERIFY2(!timedOut, "fechar a janela nao encerrou o laco de eventos");
    QVERIFY(!m_win->isVisible());
}

void TstShell::kcmButtonsFollowTheModule()
{
    open(QStringLiteral("probe"));
    ModuleHost *host = m_shell->host();
    QVERIFY(host->module());
    // O KCM de teste pede Aplicar (com Restaurar) e Padroes, e o rodape os mostra.
    QVERIFY(host->showApply());
    QVERIFY(host->showDefaults());
    auto *footer = m_win->property("buttonBar").value<QQuickItem *>();
    QVERIFY(footer);
    QTRY_VERIFY(footer->isVisible());

    QVERIFY(!host->needsSave());
    QMetaObject::invokeMethod(host->module(), "edit");
    QVERIFY(host->needsSave());
    const int edited = host->module()->property("value").toInt();
    host->apply();
    QVERIFY(!host->needsSave());
    QCOMPARE(host->module()->property("saved").toInt(), edited);

    QMetaObject::invokeMethod(host->module(), "edit");
    host->reset();
    QVERIFY(!host->needsSave());
    QCOMPARE(host->module()->property("value").toInt(), host->module()->property("saved").toInt());

    host->restoreDefaults();
    QVERIFY(host->representsDefaults());

    // Paginas sem esses botoes nao mostram o rodape.
    open(QStringLiteral("ok"));
    QTRY_VERIFY(!footer->isVisible());
}

void TstShell::footerButtonsStayInPageArea_data()
{
    QTest::addColumn<int>("width");
    QTest::addColumn<int>("height");
    QTest::addColumn<bool>("drawerOpen");
    QTest::newRow("800x600, lateral aberta") << 800 << 600 << true;
    QTest::newRow("800x600, lateral recolhida") << 800 << 600 << false;
    QTest::newRow("1280x720, lateral aberta") << 1280 << 720 << true;
    QTest::newRow("1280x720, lateral recolhida") << 1280 << 720 << false;
}

// Aplicar, Restaurar e Padroes pertencem a area da pagina: nenhum botao sob a lateral, a
// barra cobre a largura da pagina e Aplicar fica na borda direita.
void TstShell::footerButtonsStayInPageArea()
{
    QFETCH(int, width);
    QFETCH(int, height);
    QFETCH(bool, drawerOpen);

    m_win->resize(width, height);
    QTRY_COMPARE(m_win->width(), width);
    auto *drawer = m_win->property("globalDrawer").value<QObject *>();
    QVERIFY(drawer);
    drawer->setProperty("drawerOpen", drawerOpen);
    QTRY_COMPARE(drawer->property("position").toReal(), drawerOpen ? 1.0 : 0.0);
    open(QStringLiteral("probe"));

    auto *bar = m_win->property("buttonBar").value<QQuickItem *>();
    QVERIFY(bar);
    QTRY_VERIFY(bar->isVisible());
    QTest::qWait(300); // deixa as animacoes do Kirigami acabarem
    auto *stack = m_win->property("pageStack").value<QQuickItem *>();
    QVERIFY(stack);

    const qreal drawerRight = drawer->property("width").toReal() * drawer->property("position").toReal();
    const QRectF area(stack->mapToScene(QPointF(0, 0)), stack->size());
    const QRectF barRect(bar->mapToScene(QPointF(0, 0)), bar->size());
    const auto where = [&](const char *what, const QRectF &r) {
        return QStringLiteral("%1 em x=%2 largura=%3; pagina x=%4 largura=%5; lateral ate %6; janela %7")
            .arg(QLatin1String(what))
            .arg(r.x())
            .arg(r.width())
            .arg(area.x())
            .arg(area.width())
            .arg(drawerRight)
            .arg(m_win->width());
    };
    QVERIFY2(area.width() > 0, qPrintable(where("pagina", area)));
    QVERIFY2(barRect.left() >= drawerRight - 0.5, qPrintable(where("barra", barRect)));
    QVERIFY2(qAbs(barRect.left() - area.left()) <= 0.5, qPrintable(where("barra", barRect)));
    QVERIFY2(qAbs(barRect.right() - area.right()) <= 0.5, qPrintable(where("barra", barRect)));
    QVERIFY2(barRect.right() <= m_win->width() + 0.5, qPrintable(where("barra", barRect)));
    // A barra fica embaixo da pagina, sem cobri-la.
    QVERIFY2(barRect.top() >= area.bottom() - 0.5, qPrintable(where("barra", barRect)));

    for (const char *name : {"btnDefaults", "btnReset", "btnApply"}) {
        auto *button = bar->findChild<QQuickItem *>(QLatin1String(name));
        QVERIFY2(button, name);
        QVERIFY2(button->isVisible(), name);
        const QRectF r(button->mapToScene(QPointF(0, 0)), button->size());
        QVERIFY2(r.left() >= drawerRight - 0.5, qPrintable(where(name, r)));
        QVERIFY2(r.left() >= area.left() - 0.5 && r.right() <= area.right() + 0.5, qPrintable(where(name, r)));
    }
    if (width == 800 && drawerOpen) {
        shot(QStringLiteral("rodape-800x600"));
    }
    if (width == 1280 && drawerOpen) {
        shot(QStringLiteral("rodape-1280x720"));
    }
}
void TstShell::keyboardOnly()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QMetaObject::invokeMethod(m_win, "focusSidebar");
    QVERIFY(sidebar()->hasActiveFocus());
    QCOMPARE(sidebar()->property("currentIndex").toInt(), 0);

    QTest::keyClick(m_win, Qt::Key_Down);
    QCOMPARE(sidebar()->property("currentIndex").toInt(), 1);
    // Setas so movem a selecao; Enter abre.
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    QTest::keyClick(m_win, Qt::Key_Return);
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("probe"));
    QCOMPARE(shown(), QStringLiteral("kcm"));

    QTest::keyClick(m_win, Qt::Key_Down);
    QTest::keyClick(m_win, Qt::Key_Enter);
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("unavailable"));

    QTest::keyClick(m_win, Qt::Key_Up);
    QTest::keyClick(m_win, Qt::Key_Up);
    QTest::keyClick(m_win, Qt::Key_Return);
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    // Nao passa do primeiro item.
    QTest::keyClick(m_win, Qt::Key_Up);
    QCOMPARE(sidebar()->property("currentIndex").toInt(), 0);
}

void TstShell::escapeReturnsToSidebar()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QMetaObject::invokeMethod(m_win, "focusSidebar");
    QVERIFY(sidebar()->hasActiveFocus());
    // Tira o foco da lista (como se o usuario tivesse ido para a pagina) e aperta Esc.
    auto *stack = m_win->property("pageStack").value<QObject *>();
    QVERIFY(stack);
    auto *current = stack->property("currentItem").value<QQuickItem *>();
    QVERIFY(current);
    current->forceActiveFocus();
    QVERIFY(!sidebar()->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY(sidebar()->hasActiveFocus());
}

// Esc nao e do app quando um campo de texto ou um popup o usa.
void TstShell::escapeLeavesFieldsAndPopupsAlone()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    open(QStringLiteral("fields"));
    QCOMPARE(shown(), QStringLiteral("qml"));
    auto *stack = m_win->property("pageStack").value<QObject *>();
    QVERIFY(stack);
    auto *page = stack->property("currentItem").value<QQuickItem *>();
    QVERIFY(page);

    // Campo de texto com foco: Esc fica com o campo.
    QMetaObject::invokeMethod(page, "focusField");
    QTRY_VERIFY(page->property("fieldFocused").toBool());
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTest::qWait(100);
    QVERIFY(!sidebar()->hasActiveFocus());
    QVERIFY(page->property("fieldFocused").toBool());

    // Popup aberto: Esc fecha o popup (sem atalho ambiguo) e nao mexe na lateral.
    QMetaObject::invokeMethod(page, "openPopup");
    QTRY_VERIFY(page->property("popupOpen").toBool());
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY(!page->property("popupOpen").toBool());
    QVERIFY(!sidebar()->hasActiveFocus());

    // Foco na pagina, fora de campo e de popup: Esc volta para a lateral.
    QMetaObject::invokeMethod(page, "focusPageOnly");
    QTRY_VERIFY(!page->property("fieldFocused").toBool());
    QVERIFY(!sidebar()->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY2(sidebar()->hasActiveFocus(), qPrintable(QString::fromLatin1(m_win->activeFocusItem() ? m_win->activeFocusItem()->metaObject()->className() : "nenhum")));
}

void TstShell::everySidebarItemHasAnAccessibleName()
{
    QVariant names;
    // Os itens sao criados sob demanda: espera todos existirem.
    QTRY_VERIFY2(
        [&] {
            QMetaObject::invokeMethod(sidebar(), "accessibleNames", Q_RETURN_ARG(QVariant, names));
            return names.toStringList().size() == 11 && !names.toStringList().contains(QString());
        }(),
        qPrintable(names.toStringList().join(QLatin1Char('|'))));
    QCOMPARE(names.toStringList().first(), QStringLiteral("Ok"));

    // Alcancavel so pelo teclado: a lista pega o foco por Tab.
    QVERIFY(sidebar()->activeFocusOnTab());
}

// Ctrl+F foca a caixa; a caixa e os resultados tem nome acessivel (CF23).
void TstShell::searchBoxIsReachableAndNamed()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QQuickItem *field = searchField();
    QVERIFY(field);
    QVERIFY(!field->property("text").toString().size());
    pressFind();
    QTRY_VERIFY(field->hasActiveFocus());
    // Aberta e sem texto: mostra os recentes (vazios) e a barra lateral some para dar lugar.
    QVERIFY(m_win->property("searchBox").value<QQuickItem *>()->property("active").toBool());

    typeText(QStringLiteral("a"));
    auto *results = searchResults();
    QVERIFY(results);
    QTRY_VERIFY(results->property("count").toInt() > 0);
    QVariant names;
    QTRY_VERIFY2(
        [&] {
            QMetaObject::invokeMethod(results, "accessibleNames", Q_RETURN_ARG(QVariant, names));
            return names.toStringList().size() == results->property("count").toInt() && !names.toStringList().contains(QString());
        }(),
        qPrintable(names.toStringList().join(QLatin1Char('|'))));
    // Nomes acessiveis da caixa e da lista (Accessible.name no QML).
    auto *box = m_win->property("searchBox").value<QQuickItem *>();
    QVERIFY(!box->property("fieldAccessibleName").toString().isEmpty());
    QVERIFY(!box->property("listAccessibleName").toString().isEmpty());
}

// Teclado: Ctrl+F, digitar, seta para baixo, Enter. A pagina abre e o controle da ancora ganha o foco.
void TstShell::searchOpensPageAndFocusesAnchor()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());
    // "listrado" e palavra-chave da opcao (acentos e maiusculas: tst_search).
    typeText(QStringLiteral("listrado"));
    QTRY_COMPARE(m_shell->search()->rowCount(), 1);
    QCOMPARE(m_shell->search()->entryIdAt(0), QStringLiteral("anchor/zebra"));

    QTest::keyClick(m_win, Qt::Key_Down);
    QTRY_VERIFY(searchResults()->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_Return);

    QCOMPARE(m_shell->currentPageId(), QStringLiteral("anchor"));
    QCOMPARE(shown(), QStringLiteral("qml"));
    QCOMPARE(m_win->property("focusedAnchor").toString(), QStringLiteral("target"));
    QTRY_VERIFY(m_win->activeFocusItem());
    QTRY_COMPARE(m_win->activeFocusItem()->objectName(), QStringLiteral("target"));
    // A busca fechou: texto limpo e a barra lateral de volta.
    QVERIFY(searchField()->property("text").toString().isEmpty());
    QVERIFY(!m_win->property("searchBox").value<QQuickItem *>()->property("active").toBool());
    // A opcao entrou nos recentes.
    QCOMPARE(m_shell->recents().ids(), QStringList{QStringLiteral("anchor/zebra")});

    // Sinonimo da lista editavel: "listras" acha a mesma opcao por "zebra" no titulo.
    open(QStringLiteral("ok"));
    m_shell->search()->setQuery(QStringLiteral("listras"));
    QCOMPARE(m_shell->search()->entryIdAt(0), QStringLiteral("anchor/zebra"));
    m_shell->search()->setQuery(QString());
}

// --page de uma segunda execucao com a busca aberta: a pagina abre, a lista fecha e a busca
// continua funcionando na mesma janela (Ctrl+F, resultado, recentes).
void TstShell::searchWorksAfterSecondRunOpensAPage()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());
    typeText(QStringLiteral("listrado"));
    QTRY_COMPARE(m_shell->search()->rowCount(), 1);
    auto *box = m_win->property("searchBox").value<QQuickItem *>();
    QVERIFY(box->property("active").toBool());

    QString warning;
    QVERIFY(Launch::handleActivation({QStringLiteral("danos-settings"), QStringLiteral("--page"), QStringLiteral("ok")}, m_catalog, m_shell.get(), m_win, &warning));
    QVERIFY2(warning.isEmpty(), qPrintable(warning));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("ok"));
    QTRY_VERIFY(!box->property("active").toBool());
    QVERIFY(searchField()->property("text").toString().isEmpty());
    QVERIFY(sidebar()->isVisible());
    // --page nao entra nos recentes: so o que foi aberto pela busca.
    QVERIFY(m_shell->recents().ids().isEmpty());

    pressFind();
    QTRY_VERIFY(searchField()->hasActiveFocus());
    typeText(QStringLiteral("listrado"));
    QTRY_COMPARE(m_shell->search()->rowCount(), 1);
    QTest::keyClick(m_win, Qt::Key_Return);
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("anchor"));
    // Sem item com foco a expressao nao derruba o teste: so falha o QTRY_COMPARE.
    QTRY_COMPARE(m_win->activeFocusItem() ? m_win->activeFocusItem()->objectName() : QString(), QStringLiteral("target"));
    QCOMPARE(m_shell->recents().ids(), QStringList{QStringLiteral("anchor/zebra")});
}

// Clique e recentes: sem texto a lista mostra os recentes; "Limpar" apaga a lista e o arquivo.
void TstShell::searchByMouseClickAndRecents()
{
    QVERIFY(m_shell->openEntry(QStringLiteral("anchor")));
    QVERIFY(m_shell->openEntry(QStringLiteral("anchor/zebra")));
    QVERIFY(m_shell->openEntry(QStringLiteral("ok")));
    QCOMPARE(m_shell->recents().ids(), (QStringList{"ok", "anchor/zebra", "anchor"}));
    QVERIFY(QFile::exists(m_state->filePath(QStringLiteral("recentes.json"))));

    m_shell->search()->setQuery(QString());
    QVERIFY(m_shell->search()->showingRecents());
    QCOMPARE(m_shell->search()->rowCount(), 3);
    QCOMPARE(m_shell->search()->entryIdAt(0), QStringLiteral("ok"));

    // Abrir pelo QML (como o clique em um item): o item vai ao topo dos recentes.
    auto *box = m_win->property("searchBox").value<QQuickItem *>();
    QVERIFY(box);
    QVERIFY(QMetaObject::invokeMethod(box, "openRow", Q_ARG(QVariant, 2)));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("anchor"));
    QCOMPARE(m_shell->recents().ids().first(), QStringLiteral("anchor"));

    m_shell->search()->clearRecents();
    QCOMPARE(m_shell->search()->rowCount(), 0);
    QVERIFY(m_shell->recents().ids().isEmpty());
    QVERIFY(!QFile::exists(m_state->filePath(QStringLiteral("recentes.json"))));

    // Opcao cuja ancora nao existe na pagina: a pagina abre, nada recebe foco e a lista lateral volta.
    QVERIFY(m_shell->openEntry(QStringLiteral("anchor/ghost")));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("anchor"));
    QCOMPARE(m_win->property("focusedAnchor").toString(), QString());
    QTRY_VERIFY(sidebar()->hasActiveFocus());
    QVERIFY(!m_shell->openEntry(QStringLiteral("nope/nope")));
}

// X-KDE-Keywords do plugin do KCM (aqui o KCM de teste) entram no indice da pagina hospedada.
void TstShell::searchUsesKcmPluginKeywords()
{
    m_shell->search()->setQuery(QStringLiteral("sondaxyz"));
    QCOMPARE(m_shell->search()->rowCount(), 1);
    QCOMPARE(m_shell->search()->entryIdAt(0), QStringLiteral("probe"));
    m_shell->search()->setQuery(QStringLiteral("Calibrar"));
    QCOMPARE(m_shell->search()->entryIdAt(0), QStringLiteral("probe"));
    // A chave do idioma ativo so entra com esse idioma (o teste roda em en_US/C).
    m_shell->search()->setQuery(QStringLiteral("sondapt"));
    QCOMPARE(m_shell->search()->rowCount(), QLocale().name() == QLatin1String("pt_BR") ? 1 : 0);
}

void TstShell::searchWithoutResultShowsMessage()
{
    pressFind();
    typeText(QStringLiteral("zzzz"));
    QTRY_VERIFY(m_shell->search()->noResults());
    auto *status = m_win->findChild<QQuickItem *>(QStringLiteral("searchStatus"));
    QVERIFY(status);
    QVERIFY(status->isVisible());
    QVERIFY(!status->property("text").toString().isEmpty());
    QCOMPARE(m_shell->search()->rowCount(), 0);
    QVERIFY(!searchResults()->isVisible());
}

// Esc na caixa limpa o texto, fecha a lista e devolve o foco a barra lateral.
void TstShell::searchEscapeClosesAndReturnsToSidebar()
{
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    pressFind();
    typeText(QStringLiteral("ok"));
    QTRY_VERIFY(m_shell->search()->rowCount() > 0);
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY(sidebar()->hasActiveFocus());
    QVERIFY(searchField()->property("text").toString().isEmpty());
    QVERIFY(!m_win->property("searchBox").value<QQuickItem *>()->property("active").toBool());
}
void TstShell::startupBudget()
{
    // Metas PROVISORIAS da #149: primeiro quadro em ate 1 s e RSS ate 150 MiB com a primeira
    // pagina aberta. O valor medido vai para o registro do CI (DANOS_SETTINGS_METRICS_FILE).
    QTRY_VERIFY_WITH_TIMEOUT(m_frames->count() > 0, 10000);
    const qint64 firstFrameMs = m_clock.elapsed();
    QCOMPARE(shown(), QStringLiteral("qml"));
    shot(QStringLiteral("primeira-pagina"));
    QTest::qWait(500); // deixa a animacao de entrada acabar antes de medir a memoria
    const qint64 rss = rssKiB();
    qInfo("SETTINGS_METRICS first_frame_ms=%lld rss_kib=%lld", firstFrameMs, rss);
    const QByteArray file = qgetenv("DANOS_SETTINGS_METRICS_FILE");
    if (!file.isEmpty()) {
        QFile out(QString::fromLocal8Bit(file));
        if (out.open(QIODevice::WriteOnly | QIODevice::Append)) {
            out.write(QByteArray("first_frame_ms=") + QByteArray::number(firstFrameMs) + " rss_kib=" + QByteArray::number(rss) + "\n");
        }
    }
    QVERIFY2(firstFrameMs <= 1000, qPrintable(QStringLiteral("primeiro quadro em %1 ms").arg(firstFrameMs)));
    QVERIFY2(rss < 0 || rss <= 150 * 1024, qPrintable(QStringLiteral("RSS de %1 KiB").arg(rss)));
}

QTEST_MAIN(TstShell)
#include "tst_shell.moc"
