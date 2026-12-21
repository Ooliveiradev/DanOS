// SPDX-License-Identifier: MIT
// Testes da linha de comando (CF22, #149): --page, validacao do id contra o catalogo, --help e
// --version, e os argumentos soltos. Sem janela: so o parser e o catalogo. O texto sai em
// ingles (origem); a cobertura pt-BR e conferida pelo teste `catalog`.
#include "appinfo.h"
#include "catalog.h"
#include "launch.h"

#include <QCommandLineParser>
#include <QTest>

namespace
{
Catalog catalogOf(const QByteArray &json)
{
    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    return error.isEmpty() ? c : Catalog();
}

Catalog threePages()
{
    return catalogOf(R"({"version": 1, "groups": [
        {"id": "g1", "title": "G1", "pages": [
            {"id": "alpha", "title": "Alpha", "icon": "configure", "description": "A", "source": {"type": "none"}},
            {"id": "beta", "title": "Beta", "icon": "configure", "description": "B", "source": {"type": "none"}}]},
        {"id": "g2", "title": "G2", "pages": [
            {"id": "gamma", "title": "Gamma", "icon": "configure", "description": "C", "source": {"type": "none"}}]}]})");
}
} // namespace

class TstLaunch : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void noRequestOpensTheFirstPageWithoutWarning();
    void knownIdIsKept();
    void unknownIdFallsBackToTheFirstPageAndWarns();
    void emptyIdIsAnUnknownPage();
    void warningDoesNotEchoControlCharacters();
    void warningTruncatesLongIds();
    void emptyCatalogHasNoPage();
    void parserAcceptsPageHelpAndVersion();
    void parserRejectsUnknownOptions();
    void helpListsTheAppNameAndThePageIds();
    void looseArgumentsAreReported();
    void productionCatalogIsTheDefault();
};

void TstLaunch::noRequestOpensTheFirstPageWithoutWarning()
{
    QString warning = QStringLiteral("old");
    QCOMPARE(Launch::resolvePage(threePages(), std::nullopt, &warning), QStringLiteral("alpha"));
    QVERIFY(warning.isEmpty());
}

void TstLaunch::knownIdIsKept()
{
    QString warning;
    QCOMPARE(Launch::resolvePage(threePages(), QStringLiteral("gamma"), &warning), QStringLiteral("gamma"));
    QVERIFY(warning.isEmpty());
    // Sem ponteiro de aviso tambem funciona.
    QCOMPARE(Launch::resolvePage(threePages(), QStringLiteral("beta"), nullptr), QStringLiteral("beta"));
}

void TstLaunch::unknownIdFallsBackToTheFirstPageAndWarns()
{
    QString warning;
    QCOMPARE(Launch::resolvePage(threePages(), QStringLiteral("nope"), &warning), QStringLiteral("alpha"));
    // O aviso e uma frase de uma linha com o id pedido e a lista dos ids validos.
    QVERIFY2(warning.contains(QStringLiteral("\"nope\"")), qPrintable(warning));
    QVERIFY2(warning.contains(QStringLiteral("alpha, beta, gamma")), qPrintable(warning));
    QVERIFY2(!warning.contains(QLatin1Char('\n')), qPrintable(warning));
    // Maiusculas e minusculas importam: ids sao exatos.
    QCOMPARE(Launch::resolvePage(threePages(), QStringLiteral("ALPHA"), &warning), QStringLiteral("alpha"));
    QVERIFY(!warning.isEmpty());
}

// `--page=` (id vazio) foi pedido e nao existe: avisa, em vez de agir como se nao tivesse pedido.
void TstLaunch::emptyIdIsAnUnknownPage()
{
    QCommandLineParser p;
    Launch::setupParser(p, threePages());
    QVERIFY(p.parse({QStringLiteral("prog"), QStringLiteral("--page=")}));
    QVERIFY(Launch::requestedPage(p).has_value());
    QString warning;
    QCOMPARE(Launch::resolvePage(threePages(), Launch::requestedPage(p), &warning), QStringLiteral("alpha"));
    QVERIFY(!warning.isEmpty());

    QCommandLineParser none;
    Launch::setupParser(none, threePages());
    QVERIFY(none.parse({QStringLiteral("prog")}));
    QVERIFY(!Launch::requestedPage(none).has_value());
}

void TstLaunch::warningDoesNotEchoControlCharacters()
{
    // Sequencia de escape do terminal na linha de comando nao pode voltar para o terminal.
    QString warning;
    Launch::resolvePage(threePages(), QStringLiteral("a\x1b[31mb\nc\x7f"), &warning);
    QVERIFY2(!warning.contains(QChar(0x1b)), qPrintable(warning));
    QVERIFY2(!warning.contains(QChar(0x7f)), qPrintable(warning));
    QVERIFY2(!warning.contains(QLatin1Char('\n')), qPrintable(warning));
    QVERIFY2(warning.contains(QStringLiteral("a?[31mb?c?")), qPrintable(warning));
}

void TstLaunch::warningTruncatesLongIds()
{
    QString warning;
    Launch::resolvePage(threePages(), QString(500, QLatin1Char('x')), &warning);
    QVERIFY2(!warning.contains(QString(65, QLatin1Char('x'))), "id longo nao foi cortado");
    QVERIFY(warning.contains(QString(64, QLatin1Char('x'))));
    QVERIFY(warning.size() < 300);
}

void TstLaunch::emptyCatalogHasNoPage()
{
    QString warning;
    QVERIFY(Launch::resolvePage(Catalog(), std::nullopt, &warning).isEmpty());
    QVERIFY(warning.isEmpty());
    QVERIFY(Launch::resolvePage(Catalog(), QStringLiteral("x"), &warning).isEmpty());
    QVERIFY(!warning.isEmpty());
}

void TstLaunch::parserAcceptsPageHelpAndVersion()
{
    {
        QCommandLineParser p;
        Launch::setupParser(p, threePages());
        QVERIFY2(p.parse({QStringLiteral("prog"), QStringLiteral("--page"), QStringLiteral("beta")}), qPrintable(p.errorText()));
        QVERIFY(p.isSet(Launch::pageOptionName()));
        QCOMPARE(p.value(Launch::pageOptionName()), QStringLiteral("beta"));
    }
    {
        // A forma --page=<id> tambem vale.
        QCommandLineParser p;
        Launch::setupParser(p, threePages());
        QVERIFY(p.parse({QStringLiteral("prog"), QStringLiteral("--page=gamma")}));
        QCOMPARE(p.value(Launch::pageOptionName()), QStringLiteral("gamma"));
    }
    {
        QCommandLineParser p;
        Launch::setupParser(p, threePages());
        QVERIFY(p.parse({QStringLiteral("prog"), QStringLiteral("--help")}));
        QVERIFY(p.isSet(QStringLiteral("help")));
    }
    {
        QCommandLineParser p;
        Launch::setupParser(p, threePages());
        QVERIFY(p.parse({QStringLiteral("prog"), QStringLiteral("--version")}));
        QVERIFY(p.isSet(QStringLiteral("version")));
    }
    {
        QCommandLineParser p;
        Launch::setupParser(p, threePages());
        QVERIFY(p.parse({QStringLiteral("prog")}));
        QVERIFY(!p.isSet(Launch::pageOptionName()));
    }
}

void TstLaunch::parserRejectsUnknownOptions()
{
    QCommandLineParser p;
    Launch::setupParser(p, threePages());
    QVERIFY(!p.parse({QStringLiteral("prog"), QStringLiteral("--bogus")}));
    QVERIFY(!p.errorText().isEmpty());
    // --page sem valor tambem e erro.
    QCommandLineParser q;
    Launch::setupParser(q, threePages());
    QVERIFY(!q.parse({QStringLiteral("prog"), QStringLiteral("--page")}));
}

void TstLaunch::helpListsTheAppNameAndThePageIds()
{
    QCommandLineParser p;
    Launch::setupParser(p, threePages());
    // A ajuda quebra linhas em 79 colunas: compara com os espacos normalizados.
    const QString help = p.helpText().simplified();
    // O nome do app vem da constante unica do CMake (appinfo.h), nunca de texto fixo aqui.
    QVERIFY2(help.contains(QString::fromUtf8(DANOS_SETTINGS_APP_NAME)), qPrintable(help));
    QVERIFY2(help.contains(QStringLiteral("--page")), qPrintable(help));
    QVERIFY2(help.contains(QStringLiteral("alpha, beta, gamma")), qPrintable(help));
    QVERIFY2(help.contains(QStringLiteral("--version")), qPrintable(help));
}

void TstLaunch::looseArgumentsAreReported()
{
    QCommandLineParser p;
    Launch::setupParser(p, threePages());
    QVERIFY(p.parse({QStringLiteral("prog"), QStringLiteral("appearance")}));
    const QString message = Launch::unexpectedArguments(p);
    QVERIFY2(message.contains(QStringLiteral("appearance")), qPrintable(message));

    QCommandLineParser ok;
    Launch::setupParser(ok, threePages());
    QVERIFY(ok.parse({QStringLiteral("prog"), QStringLiteral("--page"), QStringLiteral("beta")}));
    QVERIFY(Launch::unexpectedArguments(ok).isEmpty());
}

// O catalogo de producao tem a Aparencia: `--page appearance` e valido nele.
void TstLaunch::productionCatalogIsTheDefault()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QString warning;
    QCOMPARE(Launch::resolvePage(c, QStringLiteral("appearance"), &warning), QStringLiteral("appearance"));
    QVERIFY(warning.isEmpty());
    // As paginas do Sistema do CF25 (#152, com a Luz noturna do R24-5) e do CF27 (#154) tambem abrem por --page.
    // As do CF35 (#162, Atualizacoes e opcoes de atualizacao) tambem.
    for (const char *id : {"display", "night-light", "sound", "notifications", "power", "battery", "updates", "update-options"}) {
        QCOMPARE(Launch::resolvePage(c, QString::fromLatin1(id), &warning), QString::fromLatin1(id));
        QVERIFY2(warning.isEmpty(), id);
    }
    // Sem --page, o app abre na Aparencia: a ordem dos grupos (Conectividade primeiro) nao muda a pagina inicial.
    QCOMPARE(Launch::resolvePage(c, std::nullopt, &warning), QStringLiteral("appearance"));
    QVERIFY(warning.isEmpty());
    QCOMPARE(Launch::resolvePage(c, QStringLiteral("nope"), &warning), QStringLiteral("appearance"));
    QVERIFY(!warning.isEmpty());
}

QTEST_MAIN(TstLaunch)
#include "tst_launch.moc"
