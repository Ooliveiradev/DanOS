// SPDX-License-Identifier: MIT
// Paginas Data e hora e Idioma e regiao (CF32, #159), em `offscreen`: o catalogo de producao e os plugins REAIS
// dos pacotes plasma-desktop (kcm_clock, kcm_keyboard) e plasma-workspace (kcm_regionandlang), instalados no
// conteiner do CI. Nenhum relogio, fuso ou idioma do sistema e alterado: o teste prova que o modulo de idioma
// carrega no shell, que o do relogio (QtWidgets) fica "indisponivel" com a razao, sem erro, e que o teclado
// continua hospedado. A pagina propria de data, hora e fuso (timedated) espera o contrato de pagina com backend
// (docs/configuracoes-paginas.md); o funcionamento com idioma e teclado reais fica a confirmar.
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <KConfig>
#include <KConfigGroup>

#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

class TstTimeHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    void catalogRegistersTimeAndLanguageInPersonalBeforeAccessibility();
    void pagesHaveTextsKeywordsAndModuleIcons();
    void keyboardKeepsTheHostedModuleAndGainsLayoutOptions();
    void languageModuleIsQmlAndLoadsThroughTheModuleHost();
    void languageModuleOpensInTheShell();
    void languageModuleOpeningNeverMarksAPendingChange();
    void languageModuleApplyWritesAndTheNextSessionNoticeKeepsTheAppWorking();
    void clockModuleIsQtWidgetsAndNeverLoads();
    void clockPageIsUnavailableWithAReasonNotAnError();
    void keyboardOpensInTheShell();
    void capturesThePagesWhenAskedTo();

private:
    void startApp(const QString &pageId);

    Catalog m_catalog;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<QTemporaryDir> m_home;
};

void TstTimeHost::initTestCase()
{
    // Tudo que o teste e os modulos do KDE gravam (plasma-localerc, kdeglobals, kxkbrc) vai para uma pasta temporaria:
    // HOME e as pastas XDG nunca apontam para a conta real de quem roda o teste (mesmo padrao do teste powerhost).
    m_home = std::make_unique<QTemporaryDir>();
    QVERIFY(m_home->isValid());
    qputenv("HOME", m_home->path().toLocal8Bit());
    qputenv("XDG_CONFIG_HOME", m_home->filePath(QStringLiteral("config")).toLocal8Bit());
    qputenv("XDG_DATA_HOME", m_home->filePath(QStringLiteral("data")).toLocal8Bit());
    qputenv("XDG_CACHE_HOME", m_home->filePath(QStringLiteral("cache")).toLocal8Bit());
    qputenv("XDG_STATE_HOME", m_home->filePath(QStringLiteral("state")).toLocal8Bit());
}

void TstTimeHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
}

void TstTimeHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
}

void TstTimeHost::startApp(const QString &pageId)
{
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setInitialPageId(pageId);
}

// As duas paginas estao no grupo Pessoal, entre a Aparencia e a Acessibilidade (ordem do mapa), e cada uma aponta
// para o plugin certo. Nenhuma declara servico: o idioma so grava configuracao e o relogio nem carrega.
void TstTimeHost::catalogRegistersTimeAndLanguageInPersonalBeforeAccessibility()
{
    const CatalogGroup *personal = nullptr;
    for (const CatalogGroup &g : m_catalog.groups()) {
        if (g.id == QLatin1String("personal")) {
            personal = &g;
        }
    }
    QVERIFY(personal);
    QStringList ids;
    for (const CatalogPage &p : personal->pages) {
        ids << p.id;
    }
    // As paginas de Contas (CF31) entram logo depois da Aparencia; o resto da ordem do mapa continua.
    ids.removeAll(QStringLiteral("users"));
    ids.removeAll(QStringLiteral("login-screen"));
    ids.removeAll(QStringLiteral("online-accounts"));
    QCOMPARE(ids.mid(0, 4), (QStringList{"appearance", "date-time", "language-region", "accessibility"}));

    const CatalogPage *clock = m_catalog.page(QStringLiteral("date-time"));
    QVERIFY(clock);
    QCOMPARE(clock->source.type, PageSource::Kcm);
    QCOMPARE(clock->source.value, QStringLiteral("kcm_clock"));
    QVERIFY(clock->needs.isEmpty());

    const CatalogPage *language = m_catalog.page(QStringLiteral("language-region"));
    QVERIFY(language);
    QCOMPARE(language->source.type, PageSource::Kcm);
    QCOMPARE(language->source.value, QStringLiteral("kcm_regionandlang"));
    QVERIFY(language->needs.isEmpty());

    // A pagina inicial continua sendo a Aparencia.
    QCOMPARE(m_catalog.defaultPageId(), QStringLiteral("appearance"));
}

void TstTimeHost::pagesHaveTextsKeywordsAndModuleIcons()
{
    for (const char *id : {"date-time", "language-region"}) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(id));
        QVERIFY2(page, id);
        QVERIFY2(!page->title.isEmpty() && !page->description.isEmpty() && !page->icon.isEmpty(), id);
        QVERIFY2(page->keywords.size() >= 8, id);
        QVERIFY2(!page->options.isEmpty(), id);
        for (const CatalogOption &o : page->options) {
            QVERIFY2(o.toConfirm && o.anchor.isEmpty(), qPrintable(QLatin1String(id) + QLatin1Char('/') + o.id));
        }
        // O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
        const KPluginMetaData meta = ModuleHost::findMetaData(page->source.value);
        QVERIFY2(meta.isValid(), id);
        QCOMPARE(page->icon, meta.iconName());
    }
}

// O teclado ja era hospedado (CF29): continua no mesmo plugin e ganha as opcoes de adicionar layout e atalho.
void TstTimeHost::keyboardKeepsTheHostedModuleAndGainsLayoutOptions()
{
    const CatalogPage *keyboard = m_catalog.page(QStringLiteral("keyboard"));
    QVERIFY(keyboard);
    QCOMPARE(keyboard->groupId, QStringLiteral("connectivity"));
    QCOMPARE(keyboard->source.value, QStringLiteral("kcm_keyboard"));
    QStringList options;
    for (const CatalogOption &o : keyboard->options) {
        options << o.id;
    }
    QVERIFY(options.contains(QStringLiteral("add-keyboard-layout")));
    QVERIFY(options.contains(QStringLiteral("switch-layout-shortcut")));
}

void TstTimeHost::languageModuleIsQmlAndLoadsThroughTheModuleHost()
{
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_regionandlang")), qPrintable(host.error()));
    QVERIFY(host.mainUi());
    QVERIFY(host.error().isEmpty());
    QVERIFY(!host.notQml());
    // O modulo expoe as configuracoes de idioma e formatos (a pagina e dele; o app so a hospeda).
    QObject *module = host.module();
    QVERIFY(module);
    QVERIFY(module->property("settings").value<QObject *>());
    QVERIFY(module->property("optionsModel").value<QObject *>());
}

void TstTimeHost::languageModuleOpensInTheShell()
{
    startApp(QStringLiteral("language-region"));
    QVERIFY(m_shell->openPage(QStringLiteral("language-region")));
    QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
    QVERIFY(m_shell->host()->mainUi());
    // Abrir so carrega (load() depois do mainUi()): nao marca "precisa salvar".
    QVERIFY(!m_shell->host()->needsSave());
    QVERIFY(m_shell->pageMessage().isEmpty());
}

// Abrir so carrega (load() depois do mainUi()): nem na volta ao laco de eventos o modulo passa a "precisar salvar"
// (o Aplicar do rodape ficaria habilitado sem o usuario ter mudado nada). Mesma prova dos testes do #191.
void TstTimeHost::languageModuleOpeningNeverMarksAPendingChange()
{
    startApp(QStringLiteral("language-region"));
    QVERIFY(m_shell->openPage(QStringLiteral("language-region")));
    QVERIFY(!m_shell->host()->needsSave());
    for (int i = 0; i < 5; ++i) {
        QCoreApplication::processEvents();
        QVERIFY(!m_shell->host()->needsSave());
    }
    // Reabrir a mesma pagina e voltar a ela tambem nao deixa mudanca pendente.
    QVERIFY(m_shell->openPage(QStringLiteral("keyboard")));
    QVERIFY(m_shell->openPage(QStringLiteral("language-region")));
    QCoreApplication::processEvents();
    QVERIFY(!m_shell->host()->needsSave());
}

// Aplicar na pagina hospedada: muda a unidade binaria (so grava no kdeglobals do HOME temporario; nao mexe no idioma, que
// chamaria o gerador de locales do sistema) e aplica. O modulo avisa "valera no proximo login" (takeEffectNextTime, o
// InlineMessage dele): o app segue na mesma pagina, pronto, e a janela continua desenhando.
void TstTimeHost::languageModuleApplyWritesAndTheNextSessionNoticeKeepsTheAppWorking()
{
    startApp(QStringLiteral("language-region"));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(win);
    QVERIFY(QTest::qWaitForWindowExposed(win));
    QTRY_COMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QVERIFY(!m_shell->host()->needsSave());

    QObject *module = m_shell->host()->module();
    QVERIFY(module);
    QObject *options = module->property("optionsModel").value<QObject *>();
    QVERIFY2(options, "o modulo nao expoe `optionsModel`");
    QSignalSpy nextTime(module, SIGNAL(takeEffectNextTime()));
    QVERIFY2(nextTime.isValid(), "o modulo nao tem o sinal takeEffectNextTime");
    const int jedec = 1; // KFormat::JEDECBinaryDialect; o padrao do modulo e o IEC (0)
    QVERIFY(options->property("binaryDialect").toInt() != jedec);
    QVERIFY(options->setProperty("binaryDialect", jedec));
    QTRY_VERIFY2(m_shell->host()->needsSave(), "o modulo nao marcou 'precisa salvar' depois da mudanca");

    m_shell->host()->apply();
    QTRY_VERIFY2(!nextTime.isEmpty(), "o modulo nao emitiu o aviso de nova sessao");
    KConfig reread(QStringLiteral("kdeglobals"), KConfig::SimpleConfig);
    QVERIFY(reread.group(QStringLiteral("Locale")).hasKey("BinaryUnitDialect"));

    // O app continua inteiro depois do aviso: mesma pagina, estado pronto, janela desenhando.
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QVERIFY(m_shell->host()->mainUi());
    QTRY_VERIFY(!win->grabWindow().isNull());
    QVERIFY(m_shell->openPage(QStringLiteral("keyboard")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
}
// kcm_clock instala em systemsettings_qwidgets: o plugin existe, mas nao e um modulo QML (ADR 0006).
void TstTimeHost::clockModuleIsQtWidgetsAndNeverLoads()
{
    const KPluginMetaData meta = ModuleHost::findMetaData(QStringLiteral("kcm_clock"));
    QVERIFY(meta.isValid());
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY(!host.open(QStringLiteral("kcm_clock")));
    QVERIFY2(host.notQml(), qPrintable(host.error()));
    QVERIFY(!host.mainUi());
}

// Sem a pagina propria, Data e hora aparece indisponivel com a razao (nao como falha), e a barra lateral e a busca
// continuam levando a ela. Sem terminal: o texto nao manda copiar comando.
void TstTimeHost::clockPageIsUnavailableWithAReasonNotAnError()
{
    startApp(QStringLiteral("date-time"));
    QVERIFY(m_shell->openPage(QStringLiteral("date-time")));
    QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
    QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("older interface")), qPrintable(m_shell->pageMessage()));
    QVERIFY(!m_shell->host()->mainUi());
}

void TstTimeHost::keyboardOpensInTheShell()
{
    startApp(QStringLiteral("keyboard"));
    QVERIFY(m_shell->openPage(QStringLiteral("keyboard")));
    QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
    QVERIFY(m_shell->host()->mainUi());
}

// So quando pedido: com DANOS_SETTINGS_SHOT_ACCESS=1 (a mesma opcao "capturas" do workflow settings) e
// DANOS_SETTINGS_SHOT_DIR definidas, grava uma captura offscreen da janela com cada pagina aberta (evidencia
// visual do PR). No CI comum a variavel nao existe e o teste e pulado.
void TstTimeHost::capturesThePagesWhenAskedTo()
{
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (dir.isEmpty() || qEnvironmentVariable("DANOS_SETTINGS_SHOT_ACCESS") != QLatin1String("1")) {
        QSKIP("capturas nao pedidas (DANOS_SETTINGS_SHOT_ACCESS=1 e DANOS_SETTINGS_SHOT_DIR)");
    }
    startApp(QStringLiteral("language-region"));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    QVERIFY(!m_engine->rootObjects().isEmpty());
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    QVERIFY(win);
    QVERIFY(QTest::qWaitForWindowExposed(win));
    for (const char *page : {"language-region", "date-time", "keyboard"}) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(page)), page);
        // Espera pela condicao, sem tempo fixo: a janela ja mostra a pagina (modulo, ou a mensagem de indisponivel).
        QTRY_COMPARE(win->property("shownKind").toString(), QString::fromLatin1(QByteArray(page) == "date-time" ? "message" : "kcm"));
        QTRY_VERIFY(!win->grabWindow().isNull());
        QVERIFY2(win->grabWindow().save(dir + QLatin1Char('/') + QStringLiteral("hora-idioma-") + QString::fromLatin1(page) + QStringLiteral(".png")), page);
    }
}

QTEST_MAIN(TstTimeHost)
#include "tst_timehost.moc"
