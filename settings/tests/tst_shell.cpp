// SPDX-License-Identifier: MIT
// Testes do shell (CF22, #149) em `offscreen`: carrega a janela real (ui/Main.qml) com um
// catalogo de teste e confere grupos, carregamento das paginas, falhas, botoes, teclado,
// nomes acessiveis e as metas provisorias de primeiro quadro e memoria.
#include "catalog.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KQuickConfigModule>

#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QMetaObject>
#include <QPointer>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QSignalSpy>
#include <QTest>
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
                          "{\"id\": \"problems\", \"title\": \"Problems\", \"pages\": [%2]}]}")
        .arg(basics.join(QLatin1Char(',')), problems.join(QLatin1Char(',')))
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
    void kcmButtonsFollowTheModule();
    void keyboardOnly();
    void escapeReturnsToSidebar();
    void everySidebarItemHasAnAccessibleName();
    void startupBudget();

private:
    QString state() const { return m_shell->pageState(); }
    QString shown() const { return m_win->property("shownKind").toString(); }
    QQuickItem *sidebar() const { return m_win->property("sidebarItem").value<QQuickItem *>(); }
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
    // O Shell sobrevive ao motor (cleanup() descarrega a pagina e desfaz o motor primeiro).
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QSignalSpy> m_frames;
    QQuickWindow *m_win = nullptr;
};

void TstShell::init()
{
    m_clock.start();
    QString error;
    const Catalog catalog = Catalog::fromJson(testCatalog(), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));

    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_shell = std::make_unique<Shell>(catalog, QString(), m_engine.get());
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
    m_win = nullptr;
}

void TstShell::groupsAndItems()
{
    // 9 paginas em 2 grupos com paginas; o grupo vazio nao aparece.
    QCOMPARE(m_shell->sidebar()->rowCount(), 9);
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
    QCOMPARE(state(), QStringLiteral("error"));
    QCOMPARE(shown(), QStringLiteral("message"));
    QVERIFY(!m_win->property("shownMessage").toString().isEmpty());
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

void TstShell::kcmButtonsFollowTheModule()
{
    open(QStringLiteral("probe"));
    ModuleHost *host = m_shell->host();
    QVERIFY(host->module());
    // O KCM de teste pede Aplicar (com Restaurar) e Padroes, e o rodape os mostra.
    QVERIFY(host->showApply());
    QVERIFY(host->showDefaults());
    auto *footer = m_win->property("footer").value<QQuickItem *>();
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

void TstShell::everySidebarItemHasAnAccessibleName()
{
    QVariant names;
    // Os itens sao criados sob demanda: espera todos existirem.
    QTRY_VERIFY2(
        [&] {
            QMetaObject::invokeMethod(sidebar(), "accessibleNames", Q_RETURN_ARG(QVariant, names));
            return names.toStringList().size() == 9 && !names.toStringList().contains(QString());
        }(),
        qPrintable(names.toStringList().join(QLatin1Char('|'))));
    QCOMPARE(names.toStringList().first(), QStringLiteral("Ok"));

    // Alcancavel so pelo teclado: a lista pega o foco por Tab.
    QVERIFY(sidebar()->activeFocusOnTab());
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
