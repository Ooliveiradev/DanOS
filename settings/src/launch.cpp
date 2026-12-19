// SPDX-License-Identifier: MIT
#include "launch.h"

#include "appinfo.h"
#include "shell.h"

#include <KLocalizedString>

#include <QCommandLineOption>
#include <QCommandLineParser>
#include <QWindow>

namespace
{
// O id vem da linha de comando e e ecoado no terminal: caracteres de controle (sequencias de
// escape) viram "?" e o texto e cortado, para o aviso nao mexer no terminal de quem o le.
QString printable(const QString &text)
{
    constexpr int kMaxLength = 64;
    QString out = text.left(kMaxLength);
    for (QChar &c : out) {
        if (c.unicode() < 0x20 || c.unicode() == 0x7f || c.category() == QChar::Other_Control || c.category() == QChar::Other_Format) {
            c = QLatin1Char('?');
        }
    }
    if (text.size() > kMaxLength) {
        out += QString(QChar(0x2026));
    }
    return out;
}

QStringList pageIds(const Catalog &catalog)
{
    QStringList ids;
    const QList<CatalogPage> pages = catalog.pages();
    for (const CatalogPage &page : pages) {
        ids << page.id;
    }
    return ids;
}
} // namespace

namespace Launch
{
QString pageOptionName()
{
    return QStringLiteral("page");
}

void setupParser(QCommandLineParser &parser, const Catalog &catalog)
{
    parser.setApplicationDescription(i18n("%1: change the settings of the system.", QString::fromUtf8(DANOS_SETTINGS_APP_NAME)));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addOption(QCommandLineOption(pageOptionName(),
                                        i18n("Open the page with this id instead of the default one. Available pages: %1.", pageIds(catalog).join(QStringLiteral(", "))),
                                        i18n("id")));
}

QString unexpectedArguments(const QCommandLineParser &parser)
{
    const QStringList extra = parser.positionalArguments();
    if (extra.isEmpty()) {
        return {};
    }
    return i18n("Unexpected argument: %1. Use --help to see the options.", printable(extra.first()));
}

std::optional<QString> requestedPage(const QCommandLineParser &parser)
{
    if (!parser.isSet(pageOptionName())) {
        return std::nullopt;
    }
    return parser.value(pageOptionName());
}

QString resolvePage(const Catalog &catalog, const std::optional<QString> &requested, QString *warning)
{
    if (warning) {
        warning->clear();
    }
    if (!requested) {
        return catalog.defaultPageId();
    }
    if (catalog.page(*requested)) {
        return *requested;
    }
    if (warning) {
        *warning = i18n("Unknown page \"%1\". Opening the default page. Available pages: %2.", printable(*requested), pageIds(catalog).join(QStringLiteral(", ")));
    }
    return catalog.defaultPageId();
}

bool handleActivation(const QStringList &arguments, const Catalog &catalog, Shell *shell, QWindow *window, QString *warning)
{
    bool valid = true;
    if (warning) {
        warning->clear();
    }
    // O D-Bus pode entregar uma lista vazia (ativacao sem argumentos): so traz a janela.
    if (!arguments.isEmpty()) {
        QCommandLineParser parser;
        setupParser(parser, catalog);
        if (!parser.parse(arguments)) {
            valid = false;
            if (warning) {
                *warning = i18n("The arguments are not valid: %1", printable(parser.errorText()));
            }
        } else if (const QString extra = unexpectedArguments(parser); !extra.isEmpty()) {
            valid = false;
            if (warning) {
                *warning = extra;
            }
        } else if (const std::optional<QString> requested = requestedPage(parser)) {
            const QString id = resolvePage(catalog, requested, warning);
            if (!id.isEmpty() && shell) {
                shell->openPage(id);
            }
        }
    }
    if (window) {
        window->show();
        window->setWindowStates(window->windowStates() & ~Qt::WindowMinimized);
        window->raise();
        window->requestActivate();
    }
    return valid;
}
} // namespace Launch
