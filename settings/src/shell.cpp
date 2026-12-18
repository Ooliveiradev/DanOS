// SPDX-License-Identifier: MIT
#include "shell.h"

#include "appinfo.h"

#include <KLocalizedString>

#include <QDebug>

namespace
{
const QLatin1String kReady("ready");
const QLatin1String kUnavailable("unavailable");
const QLatin1String kNoPermission("noPermission");
const QLatin1String kError("error");
} // namespace

Shell::Shell(const Catalog &catalog, const QString &catalogError, QQmlEngine *engine, QObject *parent)
    : QObject(parent)
    , m_catalog(catalog)
    , m_catalogError(catalogError)
    , m_sidebar(new SidebarModel(catalog, this))
    , m_host(new ModuleHost(engine, this))
    , m_state(catalogError.isEmpty() ? kUnavailable : kError)
{
    if (!catalogError.isEmpty()) {
        qWarning().noquote() << "danos-settings: catalog error:" << catalogError;
    }
}

Shell::~Shell()
{
    shutdown();
}

void Shell::shutdown()
{
    Q_EMIT aboutToChangePage();
    m_host->close();
}

QString Shell::appName() const
{
    return QString::fromUtf8(DANOS_SETTINGS_APP_NAME);
}

QString Shell::appIcon() const
{
    return QString::fromUtf8(DANOS_SETTINGS_APP_ICON);
}

QString Shell::initialPageId() const
{
    return m_catalog.page(m_initialPageId) ? m_initialPageId : m_catalog.firstPageId();
}

void Shell::setInitialPageId(const QString &id)
{
    if (id == m_initialPageId) {
        return;
    }
    m_initialPageId = id;
    Q_EMIT initialPageIdChanged();
}

QString Shell::pageKind() const
{
    switch (m_page.source.type) {
    case PageSource::Kcm:
        return QStringLiteral("kcm");
    case PageSource::Qml:
        return QStringLiteral("qml");
    case PageSource::None:
        break;
    }
    return QStringLiteral("none");
}

QString Shell::pageMessage() const
{
    if (m_state == kReady) {
        return {};
    }
    if (m_state == kError) {
        return m_catalogError.isEmpty() ? i18n("This page could not be loaded. The other pages still work.")
                                        : i18n("The list of pages could not be read.");
    }
    const bool noPermission = (m_state == kNoPermission);
    if (m_reason.isEmpty()) {
        return noPermission ? i18n("You do not have permission to change these settings.") : i18n("This page is not available.");
    }
    // A razao entra por placeholder: o tradutor decide onde ela fica na frase.
    return noPermission ? i18n("You do not have permission to change these settings. %1", m_reason)
                        : i18n("This page is not available. %1", m_reason);
}

bool Shell::openPage(const QString &id)
{
    const CatalogPage *page = m_catalog.page(id);
    if (!page) {
        return false;
    }
    Q_EMIT aboutToChangePage();
    m_host->close();
    m_page = *page;
    m_state = kReady;
    m_reason.clear();

    switch (m_page.source.type) {
    case PageSource::Kcm:
        if (!m_host->open(m_page.source.value)) {
            qWarning().noquote() << "danos-settings: page" << id << "failed to load:" << m_host->error();
            m_state = kError;
        }
        break;
    case PageSource::Qml:
        break; // a interface cria o componente e chama reportPageState ou reportLoadError
    case PageSource::None:
        m_state = kUnavailable;
        break;
    }
    Q_EMIT pageChanged();
    Q_EMIT stateChanged();
    return true;
}

void Shell::reportPageState(const QString &state, const QString &reason)
{
    if (state == kReady || state == kUnavailable || state == kNoPermission) {
        setState(state, reason);
    } else {
        // Estado que o contrato nao conhece: trata como falha da pagina.
        reportLoadError(QStringLiteral("unknown page state \"%1\"").arg(state));
    }
}

void Shell::reportLoadError(const QString &detail)
{
    qWarning().noquote() << "danos-settings: page" << m_page.id << "failed to load:" << detail;
    setState(kError, QString());
}

void Shell::setState(const QString &state, const QString &reason)
{
    if (state == m_state && reason == m_reason) {
        return;
    }
    m_state = state;
    m_reason = reason;
    Q_EMIT stateChanged();
}
