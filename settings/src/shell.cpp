// SPDX-License-Identifier: MIT
#include "shell.h"

#include "appinfo.h"
#include "findshortcut.h"
#include "pagebackend.h"
#include "servicecheck.h"

#include <KLocalizedString>
#include <KPluginMetaData>

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QEvent>
#include <QHash>
#include <QLocale>
#include <QQuickWindow>
#include <QRegularExpression>

namespace
{
const QLatin1String kReady("ready");
const QLatin1String kUnavailable("unavailable");
const QLatin1String kNoPermission("noPermission");
const QLatin1String kError("error");

// Metadados do KCM por id. A pasta dos plugins e varrida uma vez por processo (findPluginById
// varreria de novo a cada pagina, na partida e a cada troca de idioma); caminho absoluto de .so
// segue direto. Um plugin instalado com o app aberto so entra na proxima execucao.
KPluginMetaData kcmMetaData(const QString &idOrPath)
{
    if (QDir::isAbsolutePath(idOrPath)) {
        return ModuleHost::findMetaData(idOrPath);
    }
    static const QHash<QString, KPluginMetaData> byId = [] {
        QHash<QString, KPluginMetaData> h;
        for (const QString &dir : {QStringLiteral("plasma/kcms/systemsettings"), QStringLiteral("plasma/kcms/systemsettings_qwidgets")}) {
            for (const KPluginMetaData &m : KPluginMetaData::findPlugins(dir)) {
                if (!h.contains(m.pluginId())) { // o QML tem prioridade sobre o QtWidgets, como em ModuleHost
                    h.insert(m.pluginId(), m);
                }
            }
        }
        return h;
    }();
    return byId.value(idOrPath);
}
// Palavras-chave do plugin do KCM (X-KDE-Keywords, separadas por virgula ou ponto e virgula).
// Sem plugin ou sem a chave, nada entra: o que nao der fica a confirmar no catalogo.
QStringList kcmKeywords(const CatalogPage &page)
{
    if (page.source.type != PageSource::Kcm) {
        return {};
    }
    const KPluginMetaData meta = kcmMetaData(page.source.value);
    if (!meta.isValid()) {
        return {};
    }
    // A chave sem sufixo e o texto de origem; a do idioma ativo ("X-KDE-Keywords[pt_BR]"), se houver.
    const QString key = QStringLiteral("X-KDE-Keywords");
    const QString localized = key + QLatin1Char('[') + QLocale().name() + QLatin1Char(']');
    static const QRegularExpression separators(QStringLiteral("[,;]"));
    QStringList out;
    for (const QString &raw : {meta.value(key), meta.value(localized)}) {
        for (const QString &k : raw.split(separators, Qt::SkipEmptyParts)) {
            out << k.trimmed();
        }
    }
    return out;
}

// Traduz um texto de origem do catalogo (o dominio vem de TRANSLATION_DOMAIN).
QString translated(const QString &text)
{
    const QByteArray utf8 = text.toUtf8();
    return ki18n(utf8.constData()).toString();
}

// Motivo mostrado quando o servico de que a pagina depende nao esta rodando.
QString serviceReason(const QString &service)
{
    if (service == QLatin1String("pipewire")) {
        return i18n("The sound service (PipeWire) is not running.");
    }
    if (service == QLatin1String("compositor")) {
        return i18n("The desktop compositor (KWin) is not running.");
    }
    if (service == QLatin1String("bluez")) {
        return i18n("The Bluetooth service (BlueZ) is not running.");
    }
    if (service == QLatin1String("cups")) {
        return i18n("The printing service (CUPS) is not running.");
    }
    if (service == QLatin1String("upower")) {
        return i18n("The battery service (UPower) is not running.");
    }
    if (service == QLatin1String("powerdevil")) {
        return i18n("The power management service (PowerDevil) is not running.");
    }
    if (service == QLatin1String("accountsservice")) {
        return i18n("The accounts service (AccountsService) is not running.");
    }
    if (service == QLatin1String("packagekit")) {
        return i18n("The update service (PackageKit) is not running.");
    }
    return i18n("A service this page needs is not running.");
}
} // namespace

Shell::Shell(const Catalog &catalog, const QString &catalogError, QQmlEngine *engine, const QString &recentsPath, QObject *parent)
    : QObject(parent)
    , m_catalog(catalog)
    , m_catalogError(catalogError)
    , m_sidebar(new SidebarModel(catalog, this))
    , m_host(new ModuleHost(engine, this))
    , m_recents(recentsPath.isEmpty() ? RecentStore::defaultPath(QStringLiteral(DANOS_SETTINGS_APP_ID)) : recentsPath)
    , m_state(catalogError.isEmpty() ? kUnavailable : kError)
    , m_probe(ServiceCheck::isRunning)
{
    if (!catalogError.isEmpty()) {
        qWarning().noquote() << "danos-settings: catalog error:" << catalogError;
    }
    m_index.build(m_catalog, translated, kcmKeywords);
    m_search = new SearchModel(&m_index, &m_recents, this);
    // O indice so vive no idioma ativo: troca de idioma refaz.
    if (qApp) {
        qApp->installEventFilter(this);
    }
}

bool Shell::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == qApp && event->type() == QEvent::LanguageChange) {
        rebuildSearchIndex();
    }
    return QObject::eventFilter(watched, event);
}

void Shell::rebuildSearchIndex()
{
    m_index.build(m_catalog, translated, kcmKeywords);
    m_search->refresh();
}

void Shell::setSynonyms(const QList<QStringList> &groups)
{
    m_index.setSynonyms(groups);
    m_search->refresh();
}

bool Shell::openEntry(const QString &entryId)
{
    const SearchEntry *entry = m_index.entry(entryId);
    if (!entry) {
        m_recents.remove(entryId);
        m_search->refresh();
        return false;
    }
    // Copia: o indice pode ser refeito durante a troca de pagina.
    const QString pageId = entry->pageId;
    const QString anchor = entry->anchor;
    m_recents.add(entry->id);
    m_search->refresh();
    if (!openPage(pageId)) {
        return false;
    }
    if (!anchor.isEmpty()) {
        Q_EMIT anchorRequested(anchor);
    }
    return true;
}

Shell::~Shell()
{
    shutdown();
}

void Shell::shutdown()
{
    Q_EMIT aboutToChangePage();
    m_host->close();
    closeBackend();
}

// O destrutor do backend pode gravar (a pagina Tamanho do texto reverte o que ficou sem Manter), entao e sincrono.
void Shell::closeBackend()
{
    if (m_backend) {
        QObject *old = m_backend;
        m_backend = nullptr;
        delete old;
    }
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
    return m_catalog.page(m_initialPageId) ? m_initialPageId : m_catalog.defaultPageId();
}

void Shell::setInitialPageId(const QString &id)
{
    if (id == m_initialPageId) {
        return;
    }
    m_initialPageId = id;
    Q_EMIT initialPageIdChanged();
}

QString Shell::parentTitle() const
{
    const CatalogPage *parent = m_page.parent.isEmpty() ? nullptr : m_catalog.page(m_page.parent);
    return parent ? parent->title : QString();
}

QVariantList Shell::subPages() const
{
    QVariantList list;
    for (const CatalogPage &p : m_catalog.pages()) {
        if (!m_page.id.isEmpty() && p.parent == m_page.id) {
            list << QVariantMap{{QStringLiteral("pageId"), p.id}, {QStringLiteral("title"), p.title}, {QStringLiteral("iconName"), p.icon}};
        }
    }
    return list;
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

void Shell::setServiceProbe(ServiceProbe probe)
{
    m_probe = probe ? std::move(probe) : ServiceProbe(ServiceCheck::isRunning);
}

QString Shell::firstMissingService(const CatalogPage &page) const
{
    for (const QString &name : page.needs) {
        if (!m_probe(name)) {
            return name;
        }
    }
    return {};
}

bool Shell::openPage(const QString &id)
{
    const CatalogPage *page = m_catalog.page(id);
    if (!page) {
        return false;
    }
    Q_EMIT aboutToChangePage();
    m_host->close();
    closeBackend();
    m_page = *page;
    m_state = kReady;
    m_reason.clear();

    switch (m_page.source.type) {
    case PageSource::Kcm: {
        // Servico de que a pagina depende (PipeWire, compositor): sem ele o modulo nem e carregado.
        const QString missing = firstMissingService(m_page);
        if (!missing.isEmpty()) {
            m_state = kUnavailable;
            m_reason = serviceReason(missing);
            break;
        }
        if (!m_host->open(m_page.source.value)) {
            // Modulo QtWidgets e esperado (ADR 0006): estado "unavailable", sem aviso de falha no terminal.
            if (!m_host->notQml()) {
                qWarning().noquote() << "danos-settings: page" << id << "failed to load:" << m_host->error();
            }
            if (m_host->error().startsWith(QLatin1String("not-found"))) {
                // Plugin ausente (pacote do modulo nao instalado): a pagina fica indisponivel, com o motivo.
                m_state = kUnavailable;
                m_reason = i18n("The module of this page is not installed.");
            } else if (m_host->notQml()) {
                // Modulo QtWidgets: nao carrega no shell (ADR 0006). Estado claro, nao erro; a pagina propria
                // fica para uma issue a parte.
                m_state = kUnavailable;
                m_reason = i18n("This module still uses an older interface and has no page in this app yet.");
            } else {
                m_state = kError;
            }
        }
        break;
    }
    case PageSource::Qml:
        if (!m_page.source.backend.isEmpty()) {
            m_backend = PageBackends::create(m_page.source.backend, this);
            if (!m_backend) {
                qWarning().noquote() << "danos-settings: page" << id << "has no backend" << m_page.source.backend;
                m_state = kError;
            }
        }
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

void Shell::attachFindShortcut(QObject *window)
{
    auto *quickWindow = qobject_cast<QQuickWindow *>(window);
    if (!quickWindow || quickWindow->findChild<FindShortcut *>(QString(), Qt::FindDirectChildrenOnly)) {
        return;
    }
    new FindShortcut(quickWindow);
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
