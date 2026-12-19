// SPDX-License-Identifier: MIT
// Configuracoes do DanOS (CF22, #149): janela Kirigami, barra lateral agrupada e paginas do
// catalogo. Linha de comando (--page), instancia unica e empacotamento chegam no PR seguinte.
#include "appinfo.h"
#include "catalog.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KLocalizedString>

#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <memory>

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral(DANOS_SETTINGS_APP_ID));
    app.setDesktopFileName(QStringLiteral(DANOS_SETTINGS_APP_ID));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral(DANOS_SETTINGS_APP_ICON)));
    KLocalizedString::setApplicationDomain("danos_settings");

    QString catalogError;
    const Catalog catalog = Catalog::fromFile(QStringLiteral(":/danos/settings/catalog.json"), &catalogError);

    auto engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    engine->rootContext()->setContextObject(i18nContext);

    Shell shell(catalog, catalogError, engine.get());
    engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(&shell)}});
    engine->loadFromModule(QStringLiteral("Danos.Settings"), QStringLiteral("Main"));
    if (engine->rootObjects().isEmpty()) {
        return 1;
    }
    const int rc = app.exec();
    // A pagina e o modulo hospedado saem antes do motor QML.
    shell.shutdown();
    engine.reset();
    return rc;
}
