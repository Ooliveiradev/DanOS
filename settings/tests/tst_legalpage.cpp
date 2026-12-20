// SPDX-License-Identifier: MIT
// Pagina "Licencas e marca" (CF20, #144): pagina QML propria, sem backend. Em `offscreen`, a janela real (ui/Main.qml) abre a
// pagina do catalogo de producao e os testes conferem a nota de nao afiliacao, os tres botoes, que nada abre sem clique, que
// cada botao pede o arquivo instalado em /usr/share/doc/danos e que a falha ao abrir vira aviso. Nenhum Qt de rede.
#include "catalog.h"
#include "shell.h"

#include <KLocalizedContext>

#include <QFile>
#include <QJSValue>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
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

// Texto do .po: msgstr do msgid dado (as aspas e as barras do formato ja nao aparecem nas frases usadas aqui).
QString poTranslation(const QString &msgid)
{
    const QStringList lines = readText(QStringLiteral(PO_FILE)).split(QLatin1Char('\n'));
    for (int i = 0; i + 1 < lines.size(); ++i) {
        if (lines.at(i) == QStringLiteral("msgid \"%1\"").arg(msgid)) {
            const QString next = lines.at(i + 1);
            if (next.startsWith(QLatin1String("msgstr \"")) && next.endsWith(QLatin1Char('"'))) {
                return next.mid(8, next.size() - 9);
            }
        }
    }
    return {};
}
} // namespace

class TstLegalPage : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void noteIsTheSentenceOfTheTrademarksFile();
    void pageHasNoNetworkAccessAndNoAutomaticLink();
    void windowShowsTheNoteAndTheThreeButtons();
    void nothingOpensWithoutAClick();
    void eachButtonAsksForTheInstalledFile();
    void failureToOpenShowsAMessageAndNextTryClearsIt();
    void searchResultFocusesTheButton();
    void savesAScreenshotWhenAsked();

private:
    QQuickItem *page() const { return m_win->property("qmlPage").value<QQuickItem *>(); }
    QQuickItem *child(const char *name) const { return page() ? page()->findChild<QQuickItem *>(QLatin1String(name)) : nullptr; }
    void openLegalPage();
    QStringList opened() const;

    Catalog m_catalog;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    QQuickWindow *m_win = nullptr;
};

void TstLegalPage::init()
{
    // Catalogo de producao, com o endereco qrc da pagina trocado pelo arquivo da arvore de fontes (o teste nao linka o app).
    QByteArray json = readText(QStringLiteral(CATALOG_FILE)).toUtf8();
    QVERIFY(json.contains("qrc:/qt/qml/Danos/Settings/ui/LegalPage.qml"));
    json.replace("qrc:/qt/qml/Danos/Settings/ui/", "file://" UI_DIR "/");
    QString error;
    m_catalog = Catalog::fromJson(json, &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));

    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(m_win);
    QVERIFY(QTest::qWaitForWindowExposed(m_win));
}

void TstLegalPage::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
    m_win = nullptr;
}

// Abre a pagina e troca o abridor dela por um registro (o teste nunca abre aplicativo de verdade).
void TstLegalPage::openLegalPage()
{
    QVERIFY(m_shell->openPage(QStringLiteral("legal")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(m_shell->pageKind(), QStringLiteral("qml"));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
    QVERIFY(page());
    m_engine->globalObject().setProperty(QStringLiteral("openedUrls"), m_engine->newArray());
    m_engine->globalObject().setProperty(QStringLiteral("openWorks"), true);
    const QJSValue recorder = m_engine->evaluate(QStringLiteral("(function(url) { openedUrls.push(url); return openWorks; })"));
    QVERIFY(recorder.isCallable());
    QVERIFY(page()->setProperty("openUrl", QVariant::fromValue(recorder)));
}

QStringList TstLegalPage::opened() const
{
    QStringList urls;
    const QJSValue list = m_engine->globalObject().property(QStringLiteral("openedUrls"));
    for (int i = 0; i < list.property(QStringLiteral("length")).toInt(); ++i) {
        urls << list.property(i).toString();
    }
    return urls;
}

// A nota da pagina e uma frase curta que repete o TRADEMARKS.md (o texto de marca nao e inventado aqui): a parte "mas nao e
// afiliado a Canonical nem endossado por ela" tem de estar no arquivo e na traducao pt-BR, e o original em ingles na pagina.
void TstLegalPage::noteIsTheSentenceOfTheTrademarksFile()
{
    const QString trademarks = readText(QStringLiteral(TRADEMARKS_FILE));
    QVERIFY2(!trademarks.isEmpty(), "TRADEMARKS.md nao encontrado");
    const QString claim = QString::fromUtf8("mas não é afiliado à Canonical nem endossado por ela.");
    QVERIFY2(trademarks.contains(claim), "o TRADEMARKS.md mudou a frase de nao afiliacao: atualize a nota da pagina");
    const QString english = QStringLiteral("DanOS is based on Ubuntu, but it is not affiliated with Canonical and is not endorsed by Canonical.");
    QVERIFY(readText(QStringLiteral(UI_DIR "/LegalPage.qml")).contains(english));
    const QString portuguese = poTranslation(english);
    QVERIFY2(!portuguese.isEmpty(), "sem traducao pt-BR da nota");
    QVERIFY2(portuguese.endsWith(claim), qPrintable(portuguese));
    QVERIFY(portuguese.startsWith(QString::fromUtf8("O DanOS é baseado em Ubuntu")));
}

// RNF06: a pagina nao faz requisicao e nenhum link abre sozinho (so por clique, em openDoc).
void TstLegalPage::pageHasNoNetworkAccessAndNoAutomaticLink()
{
    const QString qml = readText(QStringLiteral(UI_DIR "/LegalPage.qml"));
    QVERIFY(!qml.isEmpty());
    for (const char *forbidden : {"http://", "https://", "XMLHttpRequest", "WebSocket", "fetch(", "Component.onCompleted", "Timer"}) {
        QVERIFY2(!qml.contains(QLatin1String(forbidden)), forbidden);
    }
    // Qt.openUrlExternally so aparece no abridor padrao; o resto passa por openDoc, chamado so pelos botoes.
    QCOMPARE(qml.count(QStringLiteral("Qt.openUrlExternally(url)")), 1);
    QCOMPARE(qml.count(QStringLiteral("page.openDoc(")), 3);
}

void TstLegalPage::windowShowsTheNoteAndTheThreeButtons()
{
    openLegalPage();
    QQuickItem *note = child("notAffiliatedNote");
    QVERIFY(note);
    const QString text = note->property("text").toString();
    QVERIFY2(text.contains(QStringLiteral("not affiliated with Canonical")), qPrintable(text));
    for (const char *name : {"licenseButton", "thirdPartyButton", "trademarksButton"}) {
        QQuickItem *button = child(name);
        QVERIFY2(button, name);
        QVERIFY2(button->isVisible() && button->isEnabled(), name);
        QVERIFY2(button->activeFocusOnTab(), name); // alcancavel so pelo teclado
        QVERIFY2(!button->property("text").toString().isEmpty(), name);
    }
    QVERIFY(page()->property("errorText").toString().isEmpty());
}

void TstLegalPage::nothingOpensWithoutAClick()
{
    openLegalPage();
    QTest::qWait(300); // so para dar tempo a qualquer abertura automatica; a afirmacao e o registro vazio
    QVERIFY(opened().isEmpty());
    QCOMPARE(page()->property("lastUrl").toString(), QString());
}

void TstLegalPage::eachButtonAsksForTheInstalledFile()
{
    openLegalPage();
    QCOMPARE(page()->property("docDir").toString(), QStringLiteral("/usr/share/doc/danos"));
    const QPair<const char *, const char *> expected[] = {
        {"licenseButton", "file:///usr/share/doc/danos/LICENSE"},
        {"thirdPartyButton", "file:///usr/share/doc/danos/THIRD-PARTY.md"},
        {"trademarksButton", "file:///usr/share/doc/danos/TRADEMARKS.md"},
    };
    int count = 0;
    for (const auto &e : expected) {
        QVERIFY(QMetaObject::invokeMethod(child(e.first), "clicked"));
        ++count;
        QCOMPARE(opened().size(), count);
        QCOMPARE(opened().last(), QString::fromLatin1(e.second));
        QCOMPARE(page()->property("lastUrl").toString(), QString::fromLatin1(e.second));
    }
    QVERIFY(page()->property("errorText").toString().isEmpty());
}

void TstLegalPage::failureToOpenShowsAMessageAndNextTryClearsIt()
{
    openLegalPage();
    m_engine->globalObject().setProperty(QStringLiteral("openWorks"), false);
    QVERIFY(QMetaObject::invokeMethod(child("licenseButton"), "clicked"));
    const QString message = page()->property("errorText").toString();
    QVERIFY2(message.contains(QStringLiteral("LICENSE")) && message.contains(QStringLiteral("/usr/share/doc/danos")), qPrintable(message));
    // A mensagem nao pede terminal nem comando (RF26).
    QVERIFY2(!message.contains(QStringLiteral("terminal"), Qt::CaseInsensitive) && !message.contains(QStringLiteral("command"), Qt::CaseInsensitive),
             qPrintable(message));
    m_engine->globalObject().setProperty(QStringLiteral("openWorks"), true);
    QVERIFY(QMetaObject::invokeMethod(child("trademarksButton"), "clicked"));
    QVERIFY(page()->property("errorText").toString().isEmpty());
}

// Um resultado da busca leva ao botao certo (a ancora do catalogo e o objectName).
void TstLegalPage::searchResultFocusesTheButton()
{
    QVERIFY(m_shell->openEntry(QStringLiteral("legal/trademarks")));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("legal"));
    QTRY_COMPARE_WITH_TIMEOUT(m_win->property("focusedAnchor").toString(), QStringLiteral("trademarksButton"), 5000);
    QVERIFY(child("trademarksButton"));
}

// Com DANOS_SETTINGS_SHOT_DIR (o CI define), grava a captura da pagina como evidencia visual. Sem Plasma real: so o que o
// Qt desenha em offscreen.
void TstLegalPage::savesAScreenshotWhenAsked()
{
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (dir.isEmpty()) {
        QSKIP("DANOS_SETTINGS_SHOT_DIR nao definida");
    }
    QVERIFY(m_shell->openPage(QStringLiteral("legal")));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
    QTest::qWait(500); // so para o quadro final ser desenhado antes da captura; nenhuma afirmacao depende disto
    const QImage image = m_win->grabWindow();
    QVERIFY(!image.isNull());
    QVERIFY(image.save(dir + QStringLiteral("/licencas-e-marca.png")));
}

QTEST_MAIN(TstLegalPage)
#include "tst_legalpage.moc"
