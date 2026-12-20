// SPDX-License-Identifier: MIT
// Configuracoes do DanOS (CF22, #149): janela Kirigami, barra lateral agrupada e paginas do
// catalogo. Linha de comando (--page, --help, --version) e instancia unica: uma segunda
// execucao entrega os argumentos a primeira (KDBusService) e termina.
#include "appinfo.h"
#include "catalog.h"
#include "launch.h"
#include "shell.h"
#include "updatesbackend.h"

#include <KDBusService>
#include <KLocalizedContext>
#include <KLocalizedString>

#include <QCommandLineParser>
#include <QDebug>
#include <QFile>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <cstdio>
#include <memory>

int main(int argc, char **argv)
{
    // A pagina Privacidade (CF18, #142) le o data/coletores.json do recurso do app (qrc:) por XMLHttpRequest, e o Qt trata
    // qrc: como arquivo local, que o XMLHttpRequest nega por padrao. Ligar a leitura vale so para este processo, que ja
    // carrega plugins de KCM como codigo nativo. PENDENCIA (docs/privacidade-coletores.md): a variavel vale para todo QML do
    // processo e os processos filhos a herdam; ela nao toca na rede (o XMLHttpRequest de rede ja era permitido), mas qualquer
    // pagina futura com XHR passaria a poder ler arquivos locais. Sai quando o backend do #192 entregar o coletores.json por C++
    // (como o main() ja le o synonyms.json), sem mecanismo novo aqui. Tem de vir antes do primeiro uso.
    if (!qEnvironmentVariableIsSet("QML_XHR_ALLOW_FILE_READ")) {
        qputenv("QML_XHR_ALLOW_FILE_READ", "1");
    }
    QGuiApplication app(argc, argv);
    // --version imprime "<nome do app> <versao>": ate o parser, o nome e o do executavel.
    app.setApplicationName(QStringLiteral(DANOS_SETTINGS_EXE_NAME));
    app.setApplicationVersion(QStringLiteral(DANOS_SETTINGS_VERSION));
    app.setDesktopFileName(QStringLiteral(DANOS_SETTINGS_APP_ID));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral(DANOS_SETTINGS_APP_ICON)));
    KLocalizedString::setApplicationDomain("danos_settings");

    QString catalogError;
    const Catalog catalog = Catalog::fromFile(QStringLiteral(":/danos/settings/catalog.json"), &catalogError);

    // --help e --version saem aqui, antes de registrar a instancia: so a primeira instancia
    // abre janela, e uma segunda execucao com opcao invalida nunca chega a ela.
    QCommandLineParser parser;
    Launch::setupParser(parser, catalog);
    parser.process(app);
    const QString unexpected = Launch::unexpectedArguments(parser);
    if (!unexpected.isEmpty()) {
        std::fprintf(stderr, "%s\n", qPrintable(unexpected));
        return 2;
    }
    QString warning;
    const QString initialPage = Launch::resolvePage(catalog, Launch::requestedPage(parser), &warning);
    if (!warning.isEmpty()) {
        std::fprintf(stderr, "%s\n", qPrintable(warning));
    }

    // O KDBusService registra "<dominio invertido>.<nome do app>". Com o dominio danos.org e o nome
    // curto, o servico e o id do app (org.danos.settings, o mesmo do .desktop e do desktopFileName).
    app.setOrganizationDomain(QStringLiteral(DANOS_SETTINGS_ORG_DOMAIN));
    app.setApplicationName(QStringLiteral(DANOS_SETTINGS_SHORT_NAME));

    // Instancia unica: se ja ha uma janela aberta, estes argumentos vao para ela e este
    // processo termina aqui (status 0). Sem barramento de sessao o app nao abre, como os apps
    // do KDE.
    KDBusService service(KDBusService::Unique);

    // Pagina Atualizacoes (CF35): vive mais que o motor, que guarda so o ponteiro dele no contexto. Ligacao provisoria ate o
    // contrato de pagina com backend do #192 (ver o fim do comentario de updatesbackend.h): depois dele sai daqui.
    UpdatesBackend updates;

    auto engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    engine->rootContext()->setContextObject(i18nContext);
    engine->rootContext()->setContextProperty(QStringLiteral("updatesBackend"), &updates);

    Shell shell(catalog, catalogError, engine.get());
    shell.setInitialPageId(initialPage);
    // Sinonimos da busca (lista editavel); sem a lista, a busca segue sem eles.
    QFile synonymsFile(QStringLiteral(":/danos/settings/synonyms.json"));
    if (synonymsFile.open(QIODevice::ReadOnly)) {
        QString synonymsError;
        const auto groups = SearchIndex::parseSynonyms(synonymsFile.readAll(), &synonymsError);
        if (!synonymsError.isEmpty()) {
            qWarning().noquote() << "danos-settings: synonyms error:" << synonymsError;
        }
        shell.setSynonyms(groups);
    }
    engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(&shell)}});
    engine->loadFromModule(QStringLiteral("Danos.Settings"), QStringLiteral("Main"));
    if (engine->rootObjects().isEmpty()) {
        return 1;
    }
    auto *window = qobject_cast<QQuickWindow *>(engine->rootObjects().constFirst());

    // Segunda execucao: abre a pagina pedida e traz a janela para a frente. A conexao e direta
    // (mesmo fio), como o KDBusService exige para setExitValue.
    QObject::connect(&service, &KDBusService::activateRequested, &app, [&](const QStringList &arguments, const QString &) {
        QString activationWarning;
        if (!Launch::handleActivation(arguments, catalog, &shell, window, &activationWarning)) {
            service.setExitValue(1);
        }
        if (!activationWarning.isEmpty()) {
            qWarning().noquote() << activationWarning;
        }
    });

    // Fechar a ultima janela encerra o app (quitOnLastWindowClosed): nada fica residente.
    const int rc = app.exec();
    // A pagina e o modulo hospedado saem antes do motor QML.
    shell.shutdown();
    engine.reset();
    return rc;
}
