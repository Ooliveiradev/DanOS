// SPDX-License-Identifier: MIT
// Testes do indice, do ranking e dos recentes da busca (CF23, #150). So Qt Core: nenhuma
// biblioteca de rede entra no processo (RNF06).
#include "catalog.h"
#include "recentstore.h"
#include "searchindex.h"
#include "searchmodel.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QTest>
#include <algorithm>

namespace
{
QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

// Catalogo simulado com a pagina de Rede e Internet, que ainda nao existe no catalogo real.
Catalog simulated()
{
    // Uma linha por trecho: o moc nao le literal bruto com varias linhas.
    const QByteArray json = QString::fromUtf8(
        R"({"version": 1, "groups": [)"
        R"({"id": "connectivity", "title": "Conectividade", "pages": [)"
        R"({"id": "network", "title": "Rede e Internet", "icon": "network-wireless", "description": "Conexoes e proxy", )"
        R"("keywords": ["network", "internet", "ethernet", "wi-fi"], )"
        R"("options": [{"id": "airplane", "title": "Modo avião", "anchor": "airplaneSwitch", "keywords": ["airplane mode"]}]}]}, )"
        R"({"id": "personal", "title": "Pessoal", "pages": [)"
        R"({"id": "appearance", "title": "Aparência", "icon": "preferences-desktop-theme", "description": "Tema e destaque", )"
        R"("keywords": ["theme", "tema", "dark", "escuro"], )"
        R"("options": [{"id": "dark", "title": "Tema escuro", "anchor": "darkCard", "keywords": ["dark theme"]}, )"
        R"({"id": "toconfirm", "title": "Papel de parede", "keywords": ["wallpaper"], "toConfirm": true}]}, )"
        R"({"id": "apps", "title": "Aplicativos", "icon": "applications-all", "description": "Aparência dos aplicativos padrão"}]}]})")
                                  .toUtf8();    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    Q_ASSERT_X(error.isEmpty(), "simulated", qPrintable(error));
    return c;
}

QStringList ids(const QList<SearchResult> &r)
{
    QStringList out;
    for (const SearchResult &s : r) {
        out << s.entryId;
    }
    return out;
}

SearchIndex buildIndex(const Catalog &c)
{
    SearchIndex index;
    index.build(c, [](const QString &s) { return s; });
    QString error;
    index.setSynonyms(SearchIndex::parseSynonyms(readAll(QStringLiteral(SYNONYMS_FILE)), &error));
    return index;
}
} // namespace

class TstSearch : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void normalizeStripsAccentsCaseAndHyphens_data();
    void normalizeStripsAccentsCaseAndHyphens();
    void sameFirstResultForAccentsAndCase();
    void fragmentsAndPrefixesMatch();
    void rankingFollowsTheTiers();
    void everyTermMustMatch();
    void optionsAreFoundWithPageAndAnchor();
    void synonymsReachTheNetworkPage_data();
    void synonymsReachTheNetworkPage();
    void emptyQueryFindsNothing();
    void titleInAnotherLanguageStillFindsTheSourceTitle();
    void extraKeywordsFromPluginAreIndexed();
    void productionCatalogEveryPageIsSearchable();
    void productionAnchorsExistInTheAppearancePage();
    void productionAppearanceOptionsAreFoundInPortugueseAndEnglish_data();
    void productionAppearanceOptionsAreFoundInPortugueseAndEnglish();
    void productionSystemEntriesAreFoundInPortugueseAndEnglish_data();
    void productionSystemEntriesAreFoundInPortugueseAndEnglish();
    void productionSystemOptionsAreToConfirmAndOpenOnlyThePage();
    void productionDeviceEntriesAreFoundInPortugueseAndEnglish_data();
    void productionDeviceEntriesAreFoundInPortugueseAndEnglish();
    void productionAccessibilityEntriesAreFoundInPortugueseAndEnglish_data();
    void productionAccessibilityEntriesAreFoundInPortugueseAndEnglish();
    void productionTimeAndLanguageEntriesAreFoundInPortugueseAndEnglish_data();
    void productionTimeAndLanguageEntriesAreFoundInPortugueseAndEnglish();
    void productionKeyboardLayoutOptionsStayOnTheKeyboardPage();
    void productionAccountEntriesAreFoundInPortugueseAndEnglish_data();
    void productionAccountEntriesAreFoundInPortugueseAndEnglish();
    void productionAboutEntriesAreFoundInPortugueseAndEnglish_data();
    void productionAboutEntriesAreFoundInPortugueseAndEnglish();
    void productionLegalAnchorsExistInTheLegalPage();
    void productionUpdateEntriesAreFoundInPortugueseAndEnglish_data();
    void productionUpdateEntriesAreFoundInPortugueseAndEnglish();
    void productionUpdatesAnchorsExistInThePage();
    void productionSynonymsAreValid();
    void badSynonymsAreRejected();
    void performanceWith300Entries();
    void recentsKeepTenAndClearDeletesTheFile();
    void recentsIgnoreCorruptFileAndKeepPermissions();
    void modelShowsRecentsThenResults();
    void noNetworkLibraryIsLoaded();
};

void TstSearch::normalizeStripsAccentsCaseAndHyphens_data()
{
    QTest::addColumn<QString>("text");
    QTest::addColumn<QString>("expected");
    QTest::newRow("accent") << QStringLiteral("Aparência") << QStringLiteral("aparencia");
    QTest::newRow("upper") << QStringLiteral("APARENCIA") << QStringLiteral("aparencia");
    QTest::newRow("cedilla and tilde") << QStringLiteral("Ações e Configurações") << QStringLiteral("acoes e configuracoes");
    QTest::newRow("hyphen") << QStringLiteral("Wi-Fi") << QStringLiteral("wifi");
    QTest::newRow("punctuation") << QStringLiteral("  Rede,   e  Internet! ") << QStringLiteral("rede e internet");
    QTest::newRow("empty") << QString() << QString();
    QTest::newRow("only punctuation") << QStringLiteral("--  ,") << QString();
}

void TstSearch::normalizeStripsAccentsCaseAndHyphens()
{
    QFETCH(QString, text);
    QFETCH(QString, expected);
    QCOMPARE(SearchIndex::normalize(text), expected);
}

// Criterio de aceite: aparencia, Aparência e APARENCIA devolvem o mesmo primeiro resultado.
void TstSearch::sameFirstResultForAccentsAndCase()
{
    const SearchIndex index = buildIndex(simulated());
    const QStringList a = ids(index.search(QStringLiteral("aparencia")));
    const QStringList b = ids(index.search(QStringLiteral("Aparência")));
    const QStringList c = ids(index.search(QStringLiteral("APARENCIA")));
    QVERIFY(!a.isEmpty());
    QCOMPARE(a.first(), QStringLiteral("appearance"));
    QCOMPARE(b.first(), a.first());
    QCOMPARE(c.first(), a.first());
    QCOMPARE(b, a);
    QCOMPARE(c, a);
}

void TstSearch::fragmentsAndPrefixesMatch()
{
    const SearchIndex index = buildIndex(simulated());
    QVERIFY(ids(index.search(QStringLiteral("apar"))).contains(QStringLiteral("appearance"))); // prefixo
    QVERIFY(ids(index.search(QStringLiteral("internet"))).contains(QStringLiteral("network"))); // palavra do titulo
    QVERIFY(ids(index.search(QStringLiteral("renc"))).contains(QStringLiteral("appearance"))); // fragmento
    QVERIFY(ids(index.search(QStringLiteral("rede inter"))).contains(QStringLiteral("network"))); // dois termos
}

// Ordem: titulo exato, prefixo no titulo, palavra-chave, descricao.
void TstSearch::rankingFollowsTheTiers()
{
    const QByteArray json = R"({"version": 1, "groups": [{"id": "g", "title": "G", "pages": [)"
                            R"({"id": "d", "title": "Only in description", "icon": "i", "description": "talks about sound here"}, )"
                            R"({"id": "k", "title": "Keyword page", "icon": "i", "keywords": ["sound"]}, )"
                            R"({"id": "p", "title": "Sound card", "icon": "i"}, )"
                            R"({"id": "e", "title": "Sound", "icon": "i"}]}]})";    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    SearchIndex index;
    index.build(c, [](const QString &s) { return s; });
    const QList<SearchResult> r = index.search(QStringLiteral("sound"));
    QCOMPARE(ids(r), (QStringList{"e", "p", "k", "d"}));
    QCOMPARE(r.at(0).score, int(SearchIndex::TitleExact));
    QCOMPARE(r.at(1).score, int(SearchIndex::TitlePrefix));
    QCOMPARE(r.at(2).score, int(SearchIndex::KeywordExact));
    QCOMPARE(r.at(3).score, int(SearchIndex::Description));
}

void TstSearch::everyTermMustMatch()
{
    const SearchIndex index = buildIndex(simulated());
    QVERIFY(ids(index.search(QStringLiteral("rede zzzz"))).isEmpty());
    QVERIFY(ids(index.search(QStringLiteral("zzzz"))).isEmpty());
}

void TstSearch::optionsAreFoundWithPageAndAnchor()
{
    const SearchIndex index = buildIndex(simulated());
    const QStringList r = ids(index.search(QStringLiteral("tema escuro")));
    QVERIFY(!r.isEmpty());
    QCOMPARE(r.first(), QStringLiteral("appearance/dark"));
    const SearchEntry *e = index.entry(QStringLiteral("appearance/dark"));
    QVERIFY(e);
    QVERIFY(e->isOption);
    QCOMPARE(e->pageId, QStringLiteral("appearance"));
    QCOMPARE(e->anchor, QStringLiteral("darkCard"));
    QCOMPARE(e->pageTitle, QStringLiteral("Aparência"));
    QCOMPARE(e->groupTitle, QStringLiteral("Pessoal"));
    // Palavra-chave em outro idioma da mesma opcao.
    QCOMPARE(ids(index.search(QStringLiteral("dark theme"))).first(), QStringLiteral("appearance/dark"));
    // Opcao marcada a confirmar tambem e achada, e a marca fica no indice.
    QCOMPARE(ids(index.search(QStringLiteral("wallpaper"))).first(), QStringLiteral("appearance/toconfirm"));
    QVERIFY(index.entry(QStringLiteral("appearance/toconfirm"))->toConfirm);
    // A pagina vem antes das opcoes dela no empate (consulta pelo nome da pagina).
    const QStringList byPage = ids(index.search(QStringLiteral("aparencia")));
    QCOMPARE(byPage.first(), QStringLiteral("appearance"));
    QVERIFY(byPage.contains(QStringLiteral("appearance/dark")));
    // Entrada que nao existe.
    QVERIFY(!index.entry(QStringLiteral("appearance/nope")));
}

// Criterio de aceite: wifi, wi-fi e rede sem fio levam a Rede e Internet (entradas simuladas).
void TstSearch::synonymsReachTheNetworkPage_data()
{
    QTest::addColumn<QString>("query");
    QTest::newRow("wifi") << QStringLiteral("wifi");
    QTest::newRow("wi-fi") << QStringLiteral("wi-fi");
    QTest::newRow("Wi-Fi") << QStringLiteral("Wi-Fi");
    QTest::newRow("rede sem fio") << QStringLiteral("rede sem fio");
    QTest::newRow("wireless") << QStringLiteral("WIRELESS");
}

void TstSearch::synonymsReachTheNetworkPage()
{
    QFETCH(QString, query);
    const SearchIndex index = buildIndex(simulated());
    const QStringList r = ids(index.search(query));
    QVERIFY2(!r.isEmpty(), qPrintable(query));
    QCOMPARE(r.first(), QStringLiteral("network"));
}

void TstSearch::emptyQueryFindsNothing()
{
    const SearchIndex index = buildIndex(simulated());
    QVERIFY(index.search(QString()).isEmpty());
    QVERIFY(index.search(QStringLiteral("  -- ")).isEmpty());
    QVERIFY(index.search(QStringLiteral("rede"), 0).isEmpty());
    QCOMPARE(index.search(QStringLiteral("a"), 2).size(), 2);
}

// Com o idioma ativo diferente, o titulo de origem (en-US) continua achando a pagina.
void TstSearch::titleInAnotherLanguageStillFindsTheSourceTitle()
{
    const QByteArray json = R"({"version": 1, "groups": [{"id": "g", "title": "Personal", "pages": [)"
                            R"({"id": "appearance", "title": "Appearance", "icon": "i"}]}]})";    const Catalog c = Catalog::fromJson(json, nullptr);
    SearchIndex index;
    index.build(c, [](const QString &s) { return s == QLatin1String("Appearance") ? QStringLiteral("Aparência") : s; });
    QCOMPARE(ids(index.search(QStringLiteral("aparencia"))).first(), QStringLiteral("appearance"));
    QCOMPARE(ids(index.search(QStringLiteral("appearance"))).first(), QStringLiteral("appearance"));
}

// Palavras-chave dos metadados do plugin (X-KDE-Keywords) entram pelo provedor do indice.
void TstSearch::extraKeywordsFromPluginAreIndexed()
{
    SearchIndex index;
    index.build(
        simulated(),
        [](const QString &s) { return s; },
        [](const CatalogPage &p) { return p.id == QLatin1String("network") ? QStringList{QStringLiteral("hotspot")} : QStringList(); });
    QCOMPARE(ids(index.search(QStringLiteral("hotspot"))).first(), QStringLiteral("network"));
}

// Risco da issue: pagina registrada sem nenhuma entrada de busca. Toda pagina do catalogo real
// tem titulo, grupo e ao menos uma palavra-chave (da pagina ou de uma opcao), e e achada pelo titulo.
void TstSearch::productionCatalogEveryPageIsSearchable()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    SearchIndex index;
    index.build(c, [](const QString &s) { return s; });
    QVERIFY(!c.pages().isEmpty());
    for (const CatalogPage &p : c.pages()) {
        const SearchEntry *e = index.entry(p.id);
        QVERIFY2(e, qPrintable(p.id));
        QVERIFY2(!e->title.isEmpty() && !e->groupTitle.isEmpty(), qPrintable(p.id));
        QVERIFY2(!p.keywords.isEmpty() || !p.options.isEmpty(), qPrintable(QStringLiteral("sem palavras-chave nem opcoes: ") + p.id));
        QVERIFY2(ids(index.search(p.title)).contains(p.id), qPrintable(p.id));
        for (const CatalogOption &o : p.options) {
            QVERIFY2(ids(index.search(o.title)).contains(p.id + QLatin1Char('/') + o.id), qPrintable(p.id + o.id));
        }
    }
}

// As ancoras das opcoes da Aparencia existem como objectName na pagina do KCM.
void TstSearch::productionAnchorsExistInTheAppearancePage()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const CatalogPage *page = c.page(QStringLiteral("appearance"));
    QVERIFY(page);
    const QString qml = QString::fromUtf8(readAll(QStringLiteral(APPEARANCE_PAGE)));
    if (qml.isEmpty()) {
        QSKIP("AppearancePage.qml fora da arvore de fontes (so o CI com a pagina montada confere)");
    }
    for (const CatalogOption &o : page->options) {
        QVERIFY2(!o.anchor.isEmpty(), qPrintable(o.id));
        // "accent-<cor>" e montado em tempo de execucao: confere o prefixo.
        const QString needle = o.anchor.startsWith(QLatin1String("accent-")) ? QStringLiteral("objectName: \"accent-\"")
                                                                             : QStringLiteral("objectName: \"%1\"").arg(o.anchor);
        QVERIFY2(qml.contains(needle), qPrintable(o.anchor));
    }
}

// CF24 (#151): tema, vidro, destaque e intensidade da Aparencia sao achados por palavras em pt-BR e en-US
// (o indice de teste usa os textos de origem; o titulo em pt-BR vem do .po, coberto no tst_catalog).
void TstSearch::productionAppearanceOptionsAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    QTest::newRow("pt tema escuro") << QStringLiteral("tema escuro") << QStringLiteral("appearance/dark-theme");
    QTest::newRow("pt tema claro") << QStringLiteral("tema claro") << QStringLiteral("appearance/light-theme");
    QTest::newRow("pt cor de destaque") << QStringLiteral("cor de destaque") << QStringLiteral("appearance/accent-color");
    QTest::newRow("pt destaque") << QStringLiteral("destaque") << QStringLiteral("appearance/accent-color");
    QTest::newRow("pt vidro fosco") << QStringLiteral("vidro fosco") << QStringLiteral("appearance/frosted-glass");
    QTest::newRow("pt desfoque") << QStringLiteral("desfoque") << QStringLiteral("appearance/blur-intensity");
    QTest::newRow("pt intensidade do blur") << QStringLiteral("intensidade do blur") << QStringLiteral("appearance/blur-intensity");
    QTest::newRow("en dark theme") << QStringLiteral("dark theme") << QStringLiteral("appearance/dark-theme");
    QTest::newRow("en light theme") << QStringLiteral("light theme") << QStringLiteral("appearance/light-theme");
    QTest::newRow("en accent color") << QStringLiteral("accent color") << QStringLiteral("appearance/accent-color");
    QTest::newRow("en frosted glass") << QStringLiteral("frosted glass") << QStringLiteral("appearance/frosted-glass");
    QTest::newRow("en transparency") << QStringLiteral("transparency") << QStringLiteral("appearance/frosted-glass");
    QTest::newRow("en blur intensity") << QStringLiteral("blur intensity") << QStringLiteral("appearance/blur-intensity");
    QTest::newRow("pt escuro") << QStringLiteral("escuro") << QStringLiteral("appearance/dark-theme");
    QTest::newRow("pt claro") << QStringLiteral("claro") << QStringLiteral("appearance/light-theme");
    QTest::newRow("pt transparencia com acento") << QStringLiteral("transparência") << QStringLiteral("appearance/frosted-glass");
    QTest::newRow("pt suave") << QStringLiteral("suave") << QStringLiteral("appearance/blur-intensity");
}

void TstSearch::productionAppearanceOptionsAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
}

// Tela, Som e Notificacoes (CF25, #152): paginas e opcoes achaveis em pt-BR e en-US, com e sem acento.
void TstSearch::productionSystemEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    QTest::newRow("pt tela") << QStringLiteral("tela") << QStringLiteral("display");
    QTest::newRow("pt monitor") << QStringLiteral("monitor") << QStringLiteral("display");
    QTest::newRow("en display") << QStringLiteral("display") << QStringLiteral("display");
    QTest::newRow("en screen") << QStringLiteral("screen") << QStringLiteral("display");
    QTest::newRow("pt resolucao com acento") << QStringLiteral("resolu\u00e7\u00e3o") << QStringLiteral("display/resolution");
    QTest::newRow("en resolution") << QStringLiteral("resolution") << QStringLiteral("display/resolution");
    QTest::newRow("pt escala") << QStringLiteral("escala") << QStringLiteral("display/scale");
    QTest::newRow("en scaling") << QStringLiteral("scaling") << QStringLiteral("display/scale");
    QTest::newRow("pt girar a tela") << QStringLiteral("girar a tela") << QStringLiteral("display/orientation");
    QTest::newRow("en rotation") << QStringLiteral("rotation") << QStringLiteral("display/orientation");
    QTest::newRow("pt taxa de atualizacao") << QStringLiteral("taxa de atualiza\u00e7\u00e3o") << QStringLiteral("display/refresh-rate");
    QTest::newRow("en refresh rate") << QStringLiteral("refresh rate") << QStringLiteral("display/refresh-rate");
    QTest::newRow("pt segundo monitor") << QStringLiteral("segundo monitor") << QStringLiteral("display/multiple-monitors");
    QTest::newRow("en mirror") << QStringLiteral("mirror") << QStringLiteral("display/multiple-monitors");
    // Luz noturna (R24-5, #152): pagina propria do kcm_nightlight, logo depois da Tela no grupo Sistema.
    QTest::newRow("pt luz noturna") << QStringLiteral("luz noturna") << QStringLiteral("night-light");
    QTest::newRow("en night light") << QStringLiteral("night light") << QStringLiteral("night-light");
    QTest::newRow("pt filtro de luz azul") << QStringLiteral("filtro de luz azul") << QStringLiteral("night-light");
    QTest::newRow("pt luz azul") << QStringLiteral("luz azul") << QStringLiteral("night-light");
    QTest::newRow("en blue light") << QStringLiteral("blue light") << QStringLiteral("night-light");
    QTest::newRow("pt ligar a luz noturna") << QStringLiteral("ligar a luz noturna") << QStringLiteral("night-light/night-light-on");
    QTest::newRow("en turn on night light") << QStringLiteral("turn on night light") << QStringLiteral("night-light/night-light-on");
    QTest::newRow("pt por do sol com acento") << QStringLiteral("p\u00f4r do sol") << QStringLiteral("night-light/schedule");
    QTest::newRow("en sunset") << QStringLiteral("sunset") << QStringLiteral("night-light/schedule");
    QTest::newRow("pt temperatura de cor") << QStringLiteral("temperatura de cor") << QStringLiteral("night-light/temperature");
    QTest::newRow("en color temperature") << QStringLiteral("color temperature") << QStringLiteral("night-light/temperature");
    QTest::newRow("pt som") << QStringLiteral("som") << QStringLiteral("sound");
    QTest::newRow("en sound") << QStringLiteral("sound") << QStringLiteral("sound");
    QTest::newRow("pt audio com acento") << QStringLiteral("\u00e1udio") << QStringLiteral("sound");
    QTest::newRow("pt saida de som") << QStringLiteral("sa\u00edda de som") << QStringLiteral("sound/output-device");
    QTest::newRow("en speakers") << QStringLiteral("speakers") << QStringLiteral("sound/output-device");
    QTest::newRow("pt microfone") << QStringLiteral("microfone") << QStringLiteral("sound/input-device");
    QTest::newRow("en microphone") << QStringLiteral("microphone") << QStringLiteral("sound/input-device");
    QTest::newRow("pt silenciar") << QStringLiteral("silenciar") << QStringLiteral("sound/volume");
    QTest::newRow("en mute") << QStringLiteral("mute") << QStringLiteral("sound/volume");
    QTest::newRow("pt volume por aplicativo") << QStringLiteral("volume por aplicativo") << QStringLiteral("sound/app-volume");
    QTest::newRow("en app volume") << QStringLiteral("app volume") << QStringLiteral("sound/app-volume");
    QTest::newRow("pt notificacoes com acento") << QStringLiteral("notifica\u00e7\u00f5es") << QStringLiteral("notifications");
    QTest::newRow("en notifications") << QStringLiteral("notifications") << QStringLiteral("notifications");
    QTest::newRow("pt avisos") << QStringLiteral("avisos") << QStringLiteral("notifications");
    QTest::newRow("pt desligar notificacoes") << QStringLiteral("desligar notifica\u00e7\u00f5es") << QStringLiteral("notifications/notifications-on-off");
    QTest::newRow("en disable notifications") << QStringLiteral("disable notifications") << QStringLiteral("notifications/notifications-on-off");
    QTest::newRow("pt silenciar aplicativo") << QStringLiteral("silenciar aplicativo") << QStringLiteral("notifications/notifications-per-app");
    QTest::newRow("en per app") << QStringLiteral("mute app") << QStringLiteral("notifications/notifications-per-app");
    QTest::newRow("pt nao perturbe") << QStringLiteral("n\u00e3o perturbe") << QStringLiteral("notifications/do-not-disturb");
    QTest::newRow("pt nao incomodar") << QStringLiteral("nao incomodar") << QStringLiteral("notifications/do-not-disturb");
    QTest::newRow("en do not disturb") << QStringLiteral("do not disturb") << QStringLiteral("notifications/do-not-disturb");
    // Energia e Bateria (CF27, #154). O sinonimo aprovado energia/power/bateria/battery liga as duas paginas.
    QTest::newRow("pt energia") << QStringLiteral("energia") << QStringLiteral("power");
    QTest::newRow("en power") << QStringLiteral("power") << QStringLiteral("power");
    QTest::newRow("pt economia de energia") << QStringLiteral("economia de energia") << QStringLiteral("power/power-mode");
    QTest::newRow("en power saver") << QStringLiteral("power saver") << QStringLiteral("power/power-mode");
    QTest::newRow("pt desempenho") << QStringLiteral("desempenho") << QStringLiteral("power/power-mode");
    QTest::newRow("en performance") << QStringLiteral("performance") << QStringLiteral("power/power-mode");
    QTest::newRow("pt apagar a tela") << QStringLiteral("apagar a tela") << QStringLiteral("power/screen-off");
    QTest::newRow("en screen off") << QStringLiteral("screen off") << QStringLiteral("power/screen-off");
    QTest::newRow("pt suspender") << QStringLiteral("suspender") << QStringLiteral("power/sleep-timer");
    QTest::newRow("en sleep") << QStringLiteral("sleep") << QStringLiteral("power/sleep-timer");
    QTest::newRow("pt fechar a tampa") << QStringLiteral("fechar a tampa") << QStringLiteral("power/lid-action");
    QTest::newRow("en lid") << QStringLiteral("lid") << QStringLiteral("power/lid-action");
    QTest::newRow("pt botao de energia com acento") << QStringLiteral("bot\u00e3o de energia") << QStringLiteral("power/power-button-action");
    QTest::newRow("en power button") << QStringLiteral("power button") << QStringLiteral("power/power-button-action");
    QTest::newRow("pt na tomada") << QStringLiteral("na tomada") << QStringLiteral("power/on-battery");
    QTest::newRow("en plugged in") << QStringLiteral("plugged in") << QStringLiteral("power/on-battery");
    QTest::newRow("pt bateria") << QStringLiteral("bateria") << QStringLiteral("battery");
    QTest::newRow("en battery") << QStringLiteral("battery") << QStringLiteral("battery");
    QTest::newRow("pt nivel da bateria") << QStringLiteral("n\u00edvel da bateria") << QStringLiteral("battery/charge-level");
    QTest::newRow("en charge level") << QStringLiteral("charge level") << QStringLiteral("battery/charge-level");
    QTest::newRow("pt saude da bateria") << QStringLiteral("sa\u00fade da bateria") << QStringLiteral("battery/battery-health");
    QTest::newRow("en battery health") << QStringLiteral("battery health") << QStringLiteral("battery/battery-health");
    QTest::newRow("pt historico de energia") << QStringLiteral("hist\u00f3rico de energia") << QStringLiteral("battery/energy-history");
    QTest::newRow("en energy history") << QStringLiteral("energy history") << QStringLiteral("battery/energy-history");
    // O sinonimo aprovado: quem busca "bateria" tambem acha a pagina de energia, e "power" acha a de bateria.
    QTest::newRow("synonym bateria to power") << QStringLiteral("bateria") << QStringLiteral("power");
    QTest::newRow("synonym power to battery") << QStringLiteral("power") << QStringLiteral("battery");
}

void TstSearch::productionSystemEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
}

// As opcoes dos KCMs do KDE nao tem ancora conferida: aparecem como "a confirmar" e levam so a pagina.
void TstSearch::productionSystemOptionsAreToConfirmAndOpenOnlyThePage()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    int checked = 0;
    for (const char *pageId : {"display", "night-light", "sound", "notifications", "power", "battery"}) {
        const CatalogPage *page = c.page(QString::fromLatin1(pageId));
        QVERIFY2(page, pageId);
        for (const CatalogOption &o : page->options) {
            const SearchEntry *e = index.entry(page->id + QLatin1Char('/') + o.id);
            QVERIFY2(e, qPrintable(o.id));
            QVERIFY2(e->toConfirm, qPrintable(o.id));
            QCOMPARE(e->pageId, page->id);
            QVERIFY2(e->anchor.isEmpty(), qPrintable(o.id));
            ++checked;
        }
    }
    QCOMPARE(checked, 24); // Tela 5 (a luz noturna saiu dela), Luz noturna 3
}

// CF29 (#156): Bluetooth, impressoras, mouse, touchpad, teclado e demais dispositivos, por palavras em pt-BR
// e en-US. As opcoes dos KCMs do KDE sao "a confirmar" (toConfirm) ate o teste com o hardware.
void TstSearch::productionDeviceEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt fone de ouvido", "fone de ouvido", "bluetooth");
    row("en headphones", "headphones", "bluetooth");
    row("pt parear", "parear", "bluetooth/pair-device");
    row("en pair", "pair", "bluetooth/pair-device");
    row("pt esquecer dispositivo", "esquecer dispositivo", "bluetooth/remove-device");
    row("en turn bluetooth off", "turn off", "bluetooth/turn-bluetooth-on");
    row("pt impressora", "impressora", "printers");
    row("en printer", "printer", "printers");
    row("pt adicionar impressora", "adicionar impressora", "printers/add-printer");
    row("en add printer", "add printer", "printers/add-printer");
    row("pt impressora padrao", "impressora padrão", "printers/default-printer");
    row("pt fila de impressao", "fila de impressão", "printers/print-queue");
    row("en print queue", "print queue", "printers/print-queue");
    row("pt mouse velocidade", "velocidade do mouse", "mouse/pointer-speed");
    row("en pointer speed", "pointer speed", "mouse/pointer-speed");
    row("pt canhoto", "canhoto", "mouse/primary-button");
    row("en swap buttons", "swap buttons", "mouse/primary-button");
    row("pt roda do mouse", "roda do mouse", "mouse/mouse-scrolling");
    row("pt touchpad", "touchpad", "touchpad");
    row("en trackpad", "trackpad", "touchpad");
    row("pt teclado", "teclado", "keyboard");
    row("en keyboard", "keyboard", "keyboard");
    row("pt repeticao de teclas", "repetição de teclas", "keyboard/key-repeat");
    row("en keyboard layout", "keyboard layout", "keyboard/keyboard-layout");
    row("pt atalhos", "atalhos", "shortcuts");
    row("en shortcuts", "shortcuts", "shortcuts");
    row("pt mesa digitalizadora", "mesa digitalizadora", "tablet");
    row("en drawing tablet", "drawing tablet", "tablet");
    row("pt tela de toque", "tela de toque", "touchscreen");
    row("en touchscreen", "touchscreen", "touchscreen");
    row("pt controle de jogo", "controle de jogo", "game-controllers");
    row("en game controller", "game controller", "game-controllers");
    row("pt pendrive", "pendrive", "device-actions");
    row("en autoplay", "autoplay", "device-actions");
}

void TstSearch::productionDeviceEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    // Opcao de KCM do KDE ainda nao conferida na pagina real: marcada como "a confirmar".
    if (entry.contains(QLatin1Char('/'))) {
        QVERIFY2(index.entry(entry)->toConfirm, qPrintable(entry));
    }
}

// CF33 (#160): as paginas de Acessibilidade, por palavras de acessibilidade em pt-BR e en-US. As opcoes sao dos
// KCMs do KDE e ficam "a confirmar" ate o roteiro com leitor de tela real.
void TstSearch::productionAccessibilityEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt acessibilidade", "acessibilidade", "accessibility");
    row("en accessibility", "accessibility", "accessibility");
    row("en a11y", "a11y", "accessibility");
    row("pt baixa visao", "baixa visão", "accessibility");
    row("en low vision", "low vision", "accessibility");
    row("pt lupa", "lupa", "accessibility/zoom-magnifier");
    row("en magnifier", "magnifier", "accessibility/zoom-magnifier");
    row("pt leitor de tela", "leitor de tela", "accessibility/screen-reader");
    row("en screen reader", "screen reader", "accessibility/screen-reader");
    row("en orca", "orca", "accessibility/screen-reader");
    row("pt aviso visual", "aviso visual", "accessibility/visual-bell");
    row("en visual bell", "visual bell", "accessibility/visual-bell");
    row("pt teclas de aderencia", "teclas de aderência", "accessibility/sticky-keys");
    row("en sticky keys", "sticky keys", "accessibility/sticky-keys");
    row("pt teclas lentas", "teclas lentas", "accessibility/slow-keys");
    row("en slow keys", "slow keys", "accessibility/slow-keys");
    row("pt mouse por teclado", "mouse por teclado", "accessibility/mouse-keys");
    row("en mouse keys", "mouse keys", "accessibility/mouse-keys");
    row("pt daltonismo", "daltonismo", "accessibility/color-blindness");
    row("en color blindness", "color blindness", "accessibility/color-blindness");
    row("pt inverter cores", "inverter cores", "accessibility/invert-colors");
    row("en invert colors", "invert colors", "accessibility/invert-colors");
    row("pt tamanho do texto", "tamanho do texto", "text-size");
    row("en text size", "text size", "text-size");
    row("pt aumentar a letra", "aumentar a letra", "text-size/font-size");
    row("pt escala do texto", "escala do texto", "text-size/text-scale");
    row("en text scale", "text scale", "text-size/text-scale");
    row("en bigger text", "bigger text", "text-size");
    row("pt tamanho do cursor", "tamanho do cursor", "cursor-size");
    row("en cursor size", "cursor size", "cursor-size");
    row("pt cursor maior", "cursor maior", "cursor-size/bigger-cursor");
    row("pt alto contraste", "alto contraste", "contrast/color-scheme");
    row("en high contrast", "high contrast", "contrast/color-scheme");
    row("pt reduzir animacoes", "reduzir animações", "reduce-motion");
    row("en reduce motion", "reduce motion", "reduce-motion/animation-speed");
    row("pt teclado de tela", "teclado de tela", "on-screen-keyboard");
    row("en on-screen keyboard", "on-screen keyboard", "on-screen-keyboard");
}

void TstSearch::productionAccessibilityEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    if (entry.startsWith(QLatin1String("text-size/"))) {
        // Pagina propria do app (RF26-28): a ancora e o controle da barra, conferida no tst_textscale.
        const SearchEntry *e = index.entry(entry);
        QVERIFY2(!e->toConfirm, qPrintable(entry));
        QCOMPARE(e->anchor, QStringLiteral("textScaleSlider"));
    } else if (entry.contains(QLatin1Char('/'))) {
        const SearchEntry *e = index.entry(entry);
        QVERIFY2(e->toConfirm, qPrintable(entry));
        QVERIFY2(e->anchor.isEmpty(), qPrintable(entry)); // sem ancora conferida: leva so a pagina
    }
}

// CF32 (#159): Data e hora, Idioma e regiao e as opcoes de layout do Teclado, por palavras em pt-BR e en-US. As
// opcoes dos KCMs do KDE ficam "a confirmar" e levam so a pagina.
void TstSearch::productionTimeAndLanguageEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt data e hora", "data e hora", "date-time");
    row("en date and time", "date and time", "date-time");
    row("pt relogio", "relógio", "date-time");
    row("en clock", "clock", "date-time");
    row("pt fuso horario", "fuso horário", "date-time/time-zone");
    row("en time zone", "time zone", "date-time/time-zone");
    row("pt hora automatica", "hora automática", "date-time/automatic-time");
    row("en ntp", "ntp", "date-time/automatic-time");
    row("pt acertar o relogio", "acertar o relógio", "date-time/set-date-time");
    row("en change the time", "change the time", "date-time/set-date-time");
    row("pt 24 horas", "24 horas", "date-time/clock-format");
    row("en 24 hour", "24 hour", "date-time/clock-format");
    row("pt idioma", "idioma", "language-region");
    row("en language", "language", "language-region");
    row("pt regiao", "região", "language-region");
    row("en region", "region", "language-region");
    row("pt idioma do sistema", "idioma do sistema", "language-region/system-language");
    row("en system language", "system language", "language-region/system-language");
    row("pt formato de data", "formato de data", "language-region/regional-formats");
    row("en currency", "currency", "language-region/regional-formats");
    row("pt adicionar layout", "adicionar layout", "keyboard/add-keyboard-layout");
    row("en add layout", "add layout", "keyboard/add-keyboard-layout");
    row("pt trocar de teclado", "trocar de teclado", "keyboard/switch-layout-shortcut");
    row("en switch layout", "switch layout", "keyboard/switch-layout-shortcut");
}

void TstSearch::productionTimeAndLanguageEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    if (entry.contains(QLatin1Char('/'))) {
        const SearchEntry *e = index.entry(entry);
        QVERIFY2(e->toConfirm, qPrintable(entry));
        QVERIFY2(e->anchor.isEmpty(), qPrintable(entry));
    }
}

// As duas opcoes novas do Teclado (CF32) ficam isoladas: nenhuma palavra delas repete a de outra entrada do catalogo
// (o #179 ja tinha o Teclado), elas so aparecem sob a pagina keyboard, e as consultas de layout nao puxam Idioma e
// regiao nem Data e hora.
void TstSearch::productionKeyboardLayoutOptionsStayOnTheKeyboardPage()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    const QStringList mine{QStringLiteral("keyboard/add-keyboard-layout"), QStringLiteral("keyboard/switch-layout-shortcut")};
    for (const QString &id : mine) {
        const SearchEntry *own = index.entry(id);
        QVERIFY2(own, qPrintable(id));
        QVERIFY(own->isOption);
        QCOMPARE(own->pageId, QStringLiteral("keyboard"));
        QVERIFY2(own->toConfirm && own->anchor.isEmpty(), qPrintable(id));
        for (const QString &k : own->nKeywords) {
            QVERIFY2(!k.isEmpty(), qPrintable(id));
            for (const SearchResult &r : index.search(k, 200)) {
                // Palavra de layout nunca leva a Idioma e regiao nem a Data e hora.
                QVERIFY2(!r.entryId.startsWith(QStringLiteral("language-region")) && !r.entryId.startsWith(QStringLiteral("date-time")),
                         qPrintable(k + QStringLiteral(" -> ") + r.entryId));
            }
            for (const char *other : {"keyboard/keyboard-layout", "keyboard/key-repeat"}) {
                const SearchEntry *e = index.entry(QString::fromLatin1(other));
                QVERIFY(e);
                QVERIFY2(!e->nKeywords.contains(k), qPrintable(k));
            }
        }
    }
    for (const char *query : {"adicionar layout", "add layout", "trocar de teclado", "switch layout"}) {
        const QStringList found = ids(index.search(QString::fromUtf8(query)));
        QVERIFY2(!found.isEmpty(), query);
        QVERIFY2(mine.contains(found.first()), query);
        for (const QString &id : found) {
            QVERIFY2(!id.startsWith(QStringLiteral("language-region")) && !id.startsWith(QStringLiteral("date-time")), query);
        }
    }
    QCOMPARE(ids(index.search(QStringLiteral("idioma"))).first(), QStringLiteral("language-region"));
}

// CF31 (#158): Usuarios, Tela de login e Contas online, por palavras em pt-BR e en-US. As opcoes dos KCMs do KDE ficam
// "a confirmar" e levam so a pagina. A consulta tem de ACHAR a entrada esperada (nao precisa ser a primeira: "senha" tambem
// e sinonimo de "password" e a Wi-Fi pode citar senha).
void TstSearch::productionAccountEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt usuarios", "usuários", "users");
    row("en users", "users", "users");
    row("pt minha conta", "minha conta", "users");
    row("en account", "account", "users");
    row("pt nome de exibicao", "nome de exibição", "users/display-name");
    row("en display name", "display name", "users/display-name");
    row("pt foto de perfil", "foto de perfil", "users/profile-photo");
    row("en profile picture", "profile picture", "users/profile-photo");
    row("pt trocar a senha", "trocar a senha", "users/change-password");
    row("en change password", "change password", "users/change-password");
    row("pt adicionar usuario", "adicionar usuário", "users/add-user");
    row("en add user", "add user", "users/add-user");
    row("pt remover usuario", "remover usuário", "users/remove-user");
    row("en delete user", "delete user", "users/remove-user");
    row("pt tipo de conta", "tipo de conta", "users/account-type");
    row("en administrator", "administrator", "users/account-type");
    row("pt tela de login", "tela de login", "login-screen");
    row("en login screen", "login screen", "login-screen");
    row("pt login automatico", "login automático", "login-screen/automatic-login");
    row("pt entrar sem senha", "entrar sem senha", "login-screen/automatic-login");
    row("en automatic login", "automatic login", "login-screen/automatic-login");
    row("en autologin", "autologin", "login-screen/automatic-login");
    row("pt contas online", "contas online", "online-accounts");
    row("en online accounts", "online accounts", "online-accounts");
    row("pt conta do google", "conta do google", "online-accounts/add-online-account");
    row("en nextcloud", "nextcloud", "online-accounts/add-online-account");
    row("pt remover conta online", "remover conta online", "online-accounts/remove-online-account");
}

void TstSearch::productionAccountEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    QVERIFY2(index.entry(entry), qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    if (entry.contains(QLatin1Char('/'))) {
        const SearchEntry *e = index.entry(entry);
        QVERIFY2(e->toConfirm, qPrintable(entry));
        QVERIFY2(e->anchor.isEmpty(), qPrintable(entry));
    }
}

// CF20 (#144): Sobre (versao, base, kernel, copiar) e Licencas e marca, por palavras em pt-BR e en-US, com e sem acento. As
// opcoes do Sobre (modulo do KDE) ficam "a confirmar" e levam so a pagina; as de Licencas e marca apontam para um botao.
void TstSearch::productionAboutEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt sobre", "sobre", "about");
    row("pt sobre o sistema", "sobre o sistema", "about");
    row("pt sobre o danos", "sobre o danos", "about");
    row("en about", "about", "about");
    row("en about this system", "about this system", "about");
    row("pt versao com acento", "versão", "about");
    row("en version", "version", "about");
    row("pt versao do danos", "versão do danos", "about/danos-version");
    row("en danos version", "danos version", "about/danos-version");
    row("pt qual a versao", "qual a versão", "about/danos-version");
    row("en what version", "what version", "about/danos-version");
    row("pt versao do plasma", "versão do plasma", "about/base-system");
    row("en plasma version", "plasma version", "about/base-system");
    row("pt sistema base", "sistema base", "about/base-system");
    row("pt versao do kernel", "versão do kernel", "about/kernel-version");
    row("en kernel version", "kernel version", "about/kernel-version");
    row("pt copiar informacoes", "copiar informações", "about/copy-system-info");
    row("pt relatar problema", "relatar problema", "about/copy-system-info");
    row("en copy details", "copy details", "about/copy-system-info");
    row("en report a problem", "report a problem", "about/copy-system-info");
    row("pt licencas com acento", "licenças", "legal");
    row("en licenses", "licenses", "legal");
    row("pt marcas", "marcas", "legal");
    row("en trademarks", "trademarks", "legal");
    row("pt avisos legais", "avisos legais", "legal");
    row("en legal", "legal", "legal");
    row("pt licenca do danos", "licença do danos", "legal/project-license");
    row("en mit license", "mit license", "legal/project-license");
    row("pt componentes de terceiros", "componentes de terceiros", "legal/third-party");
    row("en third party", "third party", "legal/third-party");
    row("pt nao afiliado", "não afiliado", "legal/trademarks");
    row("en not affiliated with canonical", "not affiliated with canonical", "legal/trademarks");
    row("pt baseado em ubuntu", "baseado em ubuntu", "legal/trademarks");
    row("en canonical", "canonical", "legal/trademarks");
}

void TstSearch::productionAboutEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    const SearchEntry *e = index.entry(entry);
    QVERIFY2(e, qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    if (entry.startsWith(QLatin1String("about/"))) {
        QVERIFY2(e->toConfirm && e->anchor.isEmpty(), qPrintable(entry));
    } else if (entry.startsWith(QLatin1String("legal/"))) {
        QVERIFY2(!e->toConfirm && !e->anchor.isEmpty(), qPrintable(entry));
    }
}

// As ancoras das opcoes de Licencas e marca existem como objectName na pagina QML do app.
void TstSearch::productionLegalAnchorsExistInTheLegalPage()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const CatalogPage *page = c.page(QStringLiteral("legal"));
    QVERIFY(page);
    const QString qml = QString::fromUtf8(readAll(QStringLiteral(LEGAL_PAGE)));
    QVERIFY2(!qml.isEmpty(), "LegalPage.qml nao encontrada");
    QCOMPARE(page->options.size(), 3);
    for (const CatalogOption &o : page->options) {
        QVERIFY2(!o.anchor.isEmpty(), qPrintable(o.id));
        QVERIFY2(qml.contains(QStringLiteral("objectName: \"%1\"").arg(o.anchor)), qPrintable(o.anchor));
    }
}

// CF35 (#162): Atualizacoes (pagina QML propria, opcoes com ancora) e opcoes de atualizacao (KCM, opcoes a confirmar),
// por palavras em pt-BR (com e sem acento) e en-US.
void TstSearch::productionUpdateEntriesAreFoundInPortugueseAndEnglish_data()
{
    QTest::addColumn<QString>("query");
    QTest::addColumn<QString>("entry");
    const auto row = [](const char *name, const char *query, const char *entry) {
        QTest::newRow(name) << QString::fromUtf8(query) << QString::fromUtf8(entry);
    };
    row("pt atualizacao", "atualizacao", "updates");
    row("pt atualizacoes com acento", "atualiza\u00e7\u00f5es", "updates");
    row("en updates", "updates", "updates");
    row("en discover", "discover", "updates");
    row("pt verificar atualizacoes", "verificar atualizacoes", "updates/check-updates");
    row("en check for updates", "check for updates", "updates/check-updates");
    row("pt instalar atualizacoes", "instalar atualizacoes", "updates/install-updates");
    row("en install updates", "install updates", "updates/install-updates");
    row("pt reinicio necessario", "reinicio necessario", "updates/restart-required");
    row("pt reinicio com acento", "rein\u00edcio necess\u00e1rio", "updates/restart-required");
    row("en restart required", "restart required", "updates/restart-required");
    row("pt avisar sobre atualizacoes", "avisar sobre atualizacoes", "update-options/update-notifications");
    row("en update notifications", "update notifications", "update-options/update-notifications");
    row("pt atualizacao automatica", "atualizacao automatica", "update-options/automatic-updates");
    row("en automatic updates", "automatic updates", "update-options/automatic-updates");
    row("pt atualizar ao reiniciar", "atualizar ao reiniciar", "update-options/offline-updates");
    row("en offline updates", "offline updates", "update-options/offline-updates");
}

void TstSearch::productionUpdateEntriesAreFoundInPortugueseAndEnglish()
{
    QFETCH(QString, query);
    QFETCH(QString, entry);
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const SearchIndex index = buildIndex(c);
    const SearchEntry *e = index.entry(entry);
    QVERIFY2(e, qPrintable(entry));
    QVERIFY2(ids(index.search(query)).contains(entry), qPrintable(query));
    if (entry.startsWith(QLatin1String("update-options/"))) {
        QVERIFY2(e->toConfirm && e->anchor.isEmpty(), qPrintable(entry)); // opcao de KCM do KDE: a confirmar, leva so a pagina
    } else if (entry.contains(QLatin1Char('/'))) {
        QVERIFY2(!e->toConfirm, qPrintable(entry)); // controle nosso, conferido por productionUpdatesAnchorsExistInThePage
    }
}

// As ancoras das opcoes da pagina Atualizacoes existem como objectName na pagina.
void TstSearch::productionUpdatesAnchorsExistInThePage()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const CatalogPage *page = c.page(QStringLiteral("updates"));
    QVERIFY(page);
    const QString qml = QString::fromUtf8(readAll(QStringLiteral(UPDATES_PAGE)));
    QVERIFY2(!qml.isEmpty(), UPDATES_PAGE);
    int withAnchor = 0;
    for (const CatalogOption &o : page->options) {
        if (o.anchor.isEmpty()) {
            continue;
        }
        QVERIFY2(qml.contains(QStringLiteral("objectName: \"%1\"").arg(o.anchor)), qPrintable(o.id + QLatin1Char(' ') + o.anchor));
        ++withAnchor;
    }
    QCOMPARE(withAnchor, 2);
}

void TstSearch::productionSynonymsAreValid()
{
    QString error;
    const QList<QStringList> groups = SearchIndex::parseSynonyms(readAll(QStringLiteral(SYNONYMS_FILE)), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QVERIFY(!groups.isEmpty());
    const SearchIndex index = buildIndex(simulated());
    QVERIFY(!ids(index.search(QStringLiteral("wi-fi"))).isEmpty());
}

void TstSearch::badSynonymsAreRejected()
{
    QString error;
    QVERIFY(SearchIndex::parseSynonyms("nope", &error).isEmpty());
    QVERIFY(!error.isEmpty());
    QVERIFY(SearchIndex::parseSynonyms(R"({"version": 2, "groups": []})", &error).isEmpty());
    QVERIFY(!error.isEmpty());
    QVERIFY(SearchIndex::parseSynonyms(R"({"version": 1, "groups": [["so um"]]})", &error).isEmpty());
    QVERIFY(!error.isEmpty());
    QVERIFY(SearchIndex::parseSynonyms(R"({"version": 1, "groups": [["a", 3]]})", &error).isEmpty());
    QVERIFY(!error.isEmpty());
    QVERIFY(SearchIndex::parseSynonyms(R"({"version": 1, "groups": [["a", "b"]]})", &error).size() == 1);
    QVERIFY(error.isEmpty());
}

// Meta PROVISORIA: com 300 entradas simuladas, p95 do tempo da busca de ate 50 ms.
void TstSearch::performanceWith300Entries()
{
    QStringList pages;
    for (int p = 0; p < 30; ++p) {
        QStringList options;
        for (int o = 0; o < 9; ++o) {
            options << QStringLiteral(R"({"id": "o%1", "title": "Opção %1 da página %2", "anchor": "a%1", "keywords": ["chave%1", "palavra %2"]})")
                           .arg(o)
                           .arg(p);
        }
        pages << QStringLiteral(R"({"id": "p%1", "title": "Página %1", "icon": "i", "description": "Descrição da página %1", "keywords": ["k%1", "tema"], "options": [%2]})")
                     .arg(p)
                     .arg(options.join(QLatin1Char(',')));
    }
    const QByteArray json = QStringLiteral(R"({"version": 1, "groups": [{"id": "g", "title": "Grupo", "pages": [%1]}]})")
                                .arg(pages.join(QLatin1Char(',')))
                                .toUtf8();
    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    const SearchIndex index = buildIndex(c);
    QCOMPARE(index.size(), 300);

    const QStringList queries{QStringLiteral("pagina 7"), QStringLiteral("opcao"), QStringLiteral("tema"), QStringLiteral("zzz"),
                              QStringLiteral("chave3 pagina"), QStringLiteral("wi-fi"), QStringLiteral("p"), QStringLiteral("descricao da")};
    QList<qint64> micros;
    for (int round = 0; round < 25; ++round) {
        for (const QString &q : queries) {
            QElapsedTimer t;
            t.start();
            const auto r = index.search(q);
            micros << t.nsecsElapsed() / 1000;
            Q_UNUSED(r)
        }
    }
    std::sort(micros.begin(), micros.end());
    const qint64 p95 = micros.at(int(micros.size() * 95 / 100));
    qInfo().noquote() << "busca com 300 entradas: p95 =" << p95 << "us";
    QVERIFY2(p95 <= 50 * 1000, qPrintable(QStringLiteral("p95 %1 us").arg(p95)));
}

void TstSearch::recentsKeepTenAndClearDeletesTheFile()
{
    QTemporaryDir dir;
    QVERIFY(dir.isValid());
    const QString path = dir.filePath(QStringLiteral("estado/recentes.json"));
    {
        RecentStore store(path);
        QVERIFY(store.ids().isEmpty());
        for (int i = 0; i < 15; ++i) {
            store.add(QStringLiteral("e%1").arg(i));
        }
        QCOMPARE(store.ids().size(), 10);
        QCOMPARE(store.ids().first(), QStringLiteral("e14"));
        QCOMPARE(store.ids().last(), QStringLiteral("e5"));
        // Repetir leva ao topo sem duplicar.
        store.add(QStringLiteral("e7"));
        QCOMPARE(store.ids().size(), 10);
        QCOMPARE(store.ids().first(), QStringLiteral("e7"));
    }
    QVERIFY(QFile::exists(path));
    // A pasta do app, criada pelo store, so e acessivel ao dono.
    QVERIFY(!(QFile::permissions(QFileInfo(path).absolutePath()) & (QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ReadGroup | QFileDevice::WriteGroup)));
    // Outra instancia le o que a primeira gravou.
    RecentStore again(path);
    QCOMPARE(again.ids().size(), 10);
    QCOMPARE(again.ids().first(), QStringLiteral("e7"));
    again.remove(QStringLiteral("e7"));
    QCOMPARE(again.ids().size(), 9);
    again.clear();
    QVERIFY(again.ids().isEmpty());
    QVERIFY(!QFile::exists(path));
    QVERIFY(RecentStore(path).ids().isEmpty());

    // Sem caminho: so em memoria, nada em disco.
    RecentStore memory;
    memory.add(QStringLiteral("x"));
    QCOMPARE(memory.ids(), QStringList{QStringLiteral("x")});
    // O caminho padrao segue XDG_STATE_HOME e a pasta do app.
    qputenv("XDG_STATE_HOME", dir.path().toUtf8());
    QCOMPARE(RecentStore::defaultPath(QStringLiteral("danos-settings")), dir.path() + QStringLiteral("/danos-settings/recentes.json"));
    qputenv("XDG_STATE_HOME", "relativo");
    QVERIFY(RecentStore::defaultPath(QStringLiteral("danos-settings")).endsWith(QStringLiteral("/.local/state/danos-settings/recentes.json")));
    qunsetenv("XDG_STATE_HOME");
}

void TstSearch::recentsIgnoreCorruptFileAndKeepPermissions()
{
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("recentes.json"));
    QFile bad(path);
    QVERIFY(bad.open(QIODevice::WriteOnly));
    bad.write("{ nao e json");
    bad.close();
    RecentStore store(path);
    QVERIFY(store.ids().isEmpty());
    store.add(QStringLiteral("a"));
    QCOMPARE(RecentStore(path).ids(), QStringList{QStringLiteral("a")});
    // So o dono le e grava.
    QVERIFY(QFile::permissions(path) & QFileDevice::ReadOwner);
    QVERIFY(!(QFile::permissions(path) & (QFileDevice::ReadOther | QFileDevice::WriteOther | QFileDevice::ReadGroup)));

    // Arquivo com mais de 10 ids ou repetidos: le no maximo 10 sem repetir.
    QFile many(path);
    QVERIFY(many.open(QIODevice::WriteOnly | QIODevice::Truncate));
    many.write(R"({"version": 1, "recent": ["a","a","b","c","d","e","f","g","h","i","j","k","l"]})");
    many.close();
    QCOMPARE(RecentStore(path).ids().size(), 10);
}

void TstSearch::modelShowsRecentsThenResults()
{
    const SearchIndex index = buildIndex(simulated());
    RecentStore recents;
    recents.add(QStringLiteral("network"));
    recents.add(QStringLiteral("appearance/dark"));
    recents.add(QStringLiteral("gone/entry")); // entrada que deixou de existir nao aparece
    SearchModel model(&index, &recents);
    QVERIFY(model.showingRecents());
    QCOMPARE(model.rowCount(), 2);
    QCOMPARE(model.entryIdAt(0), QStringLiteral("appearance/dark"));
    QVERIFY(!model.noResults());

    model.setQuery(QStringLiteral("rede"));
    QVERIFY(!model.showingRecents());
    QCOMPARE(model.entryIdAt(0), QStringLiteral("network"));
    QCOMPARE(model.index(0).data(SearchModel::TitleRole).toString(), QStringLiteral("Rede e Internet"));
    QCOMPARE(model.index(0).data(SearchModel::GroupTitleRole).toString(), QStringLiteral("Conectividade"));
    QVERIFY(!model.index(0).data(SearchModel::IsOptionRole).toBool());
    QVERIFY(!model.index(5).data(SearchModel::TitleRole).isValid());

    model.setQuery(QStringLiteral("zzzz"));
    QVERIFY(model.noResults());
    QCOMPARE(model.rowCount(), 0);

    model.setQuery(QStringLiteral("  "));
    QVERIFY(model.showingRecents());
    model.clearRecents();
    QCOMPARE(model.rowCount(), 0);
    QVERIFY(!model.noResults()); // sem texto nao ha "sem resultado"
}

// Criterio de aceite: nenhuma conexao de rede. A biblioteca de busca so liga com Qt Core e o
// processo de teste nao carrega Qt Network, entao a busca nao tem como falar com a rede.
void TstSearch::noNetworkLibraryIsLoaded()
{
    const QString maps = QString::fromUtf8(readAll(QStringLiteral("/proc/self/maps")));
    if (maps.isEmpty()) {
        QSKIP("sem /proc/self/maps (so Linux)");
    }
    QVERIFY(!maps.contains(QStringLiteral("libQt6Network")));
}

QTEST_APPLESS_MAIN(TstSearch)
#include "tst_search.moc"
