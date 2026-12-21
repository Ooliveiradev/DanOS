// SPDX-License-Identifier: MIT
#include "catalog.h"

#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>
#include <QUrl>

namespace
{
bool validId(const QString &id)
{
    static const QRegularExpression re(QStringLiteral("^[a-z0-9][a-z0-9_-]*$"));
    return re.match(id).hasMatch();
}

// Le um texto obrigatorio; devolve false e preenche `error` se faltar ou nao for texto.
bool requiredString(const QJsonObject &o, const QString &key, const QString &where, QString *out, QString *error)
{
    const QJsonValue v = o.value(key);
    if (!v.isString() || v.toString().trimmed().isEmpty()) {
        *error = QStringLiteral("%1: missing or empty \"%2\"").arg(where, key);
        return false;
    }
    *out = v.toString();
    return true;
}

bool parseOptions(const QJsonObject &o, const QString &pageWhere, CatalogPage *page, QString *error)
{
    const QJsonValue ov = o.value(QStringLiteral("options"));
    if (ov.isUndefined()) {
        return true;
    }
    if (!ov.isArray()) {
        *error = pageWhere + QStringLiteral(": \"options\" must be a list");
        return false;
    }
    QSet<QString> seen;
    for (const QJsonValue &v : ov.toArray()) {
        const QJsonObject oo = v.toObject();
        CatalogOption opt;
        if (!requiredString(oo, QStringLiteral("id"), pageWhere + QStringLiteral(" option"), &opt.id, error)) {
            return false;
        }
        const QString where = pageWhere + QStringLiteral(" option \"%1\"").arg(opt.id);
        if (!validId(opt.id) || seen.contains(opt.id)) {
            *error = where + QStringLiteral(": invalid or duplicate id");
            return false;
        }
        seen.insert(opt.id);
        if (!requiredString(oo, QStringLiteral("title"), where, &opt.title, error)) {
            return false;
        }
        opt.description = oo.value(QStringLiteral("description")).toString();
        opt.anchor = oo.value(QStringLiteral("anchor")).toString();
        opt.toConfirm = oo.value(QStringLiteral("toConfirm")).toBool(false);
        const QJsonValue kw = oo.value(QStringLiteral("keywords"));
        if (!kw.isUndefined() && !kw.isArray()) {
            *error = where + QStringLiteral(": \"keywords\" must be a list");
            return false;
        }
        for (const QJsonValue &k : kw.toArray()) {
            if (!k.isString()) {
                *error = where + QStringLiteral(": \"keywords\" must hold only text");
                return false;
            }
            opt.keywords << k.toString();
        }
        page->options << opt;
    }
    return true;
}
bool parsePage(const QJsonObject &o, const CatalogGroup &group, QSet<QString> *seen, CatalogPage *page, QString *error)
{
    QString id;
    const QString where = QStringLiteral("group \"%1\"").arg(group.id);
    if (!requiredString(o, QStringLiteral("id"), where, &id, error)) {
        return false;
    }
    const QString pageWhere = QStringLiteral("page \"%1\"").arg(id);
    if (!validId(id)) {
        *error = pageWhere + QStringLiteral(": invalid id (use a-z, 0-9, - and _)");
        return false;
    }
    if (seen->contains(id)) {
        *error = pageWhere + QStringLiteral(": duplicate id");
        return false;
    }
    page->id = id;
    if (!requiredString(o, QStringLiteral("title"), pageWhere, &page->title, error)
        || !requiredString(o, QStringLiteral("icon"), pageWhere, &page->icon, error)) {
        return false;
    }
    page->description = o.value(QStringLiteral("description")).toString();
    const QJsonValue kw = o.value(QStringLiteral("keywords"));
    if (!kw.isUndefined() && !kw.isArray()) {
        *error = pageWhere + QStringLiteral(": \"keywords\" must be a list");
        return false;
    }
    for (const QJsonValue &k : kw.toArray()) {
        if (!k.isString()) {
            *error = pageWhere + QStringLiteral(": \"keywords\" must hold only text");
            return false;
        }
        page->keywords << k.toString();
    }

    const QJsonValue needs = o.value(QStringLiteral("needs"));
    if (!needs.isUndefined() && !needs.isArray()) {
        *error = pageWhere + QStringLiteral(": \"needs\" must be a list");
        return false;
    }
    for (const QJsonValue &n : needs.toArray()) {
        if (!n.isString() || !Catalog::knownServices().contains(n.toString())) {
            *error = pageWhere + QStringLiteral(": unknown service in \"needs\" (use %1)").arg(Catalog::knownServices().join(QStringLiteral(", ")));
            return false;
        }
        if (!page->needs.contains(n.toString())) {
            page->needs << n.toString();
        }
    }

    const QJsonValue parent = o.value(QStringLiteral("parent"));
    if (!parent.isUndefined()) {
        if (!parent.isString() || parent.toString().isEmpty()) {
            *error = pageWhere + QStringLiteral(": \"parent\" must be the id of a page");
            return false;
        }
        page->parent = parent.toString();
    }

    if (!parseOptions(o, pageWhere, page, error)) {
        return false;
    }

    const QJsonValue src = o.value(QStringLiteral("source"));
    if (!src.isUndefined()) {
        if (!src.isObject()) {
            *error = pageWhere + QStringLiteral(": \"source\" must be an object");
            return false;
        }
        const QJsonObject so = src.toObject();
        const QString type = so.value(QStringLiteral("type")).toString();
        if (type == QLatin1String("none")) {
            page->source = {PageSource::None, QString()};
        } else if (type == QLatin1String("kcm")) {
            if (so.contains(QStringLiteral("backend"))) {
                *error = pageWhere + QStringLiteral(": \"backend\" only applies to \"qml\" pages");
                return false;
            }
            page->source.type = PageSource::Kcm;
            if (!requiredString(so, QStringLiteral("id"), pageWhere + QStringLiteral(" source"), &page->source.value, error)) {
                return false;
            }
        } else if (type == QLatin1String("qml")) {
            page->source.type = PageSource::Qml;
            if (!requiredString(so, QStringLiteral("url"), pageWhere + QStringLiteral(" source"), &page->source.value, error)) {
                return false;
            }
            // So recurso do app ou arquivo local: nunca QML baixado da rede.
            const QString scheme = QUrl(page->source.value).scheme();
            if (scheme != QLatin1String("qrc") && scheme != QLatin1String("file")) {
                *error = pageWhere + QStringLiteral(": \"url\" must use qrc: or file:");
                return false;
            }
            const QJsonValue backend = so.value(QStringLiteral("backend"));
            if (!backend.isUndefined()) {
                if (!backend.isString() || !Catalog::knownBackends().contains(backend.toString())) {
                    *error = pageWhere + QStringLiteral(": unknown \"backend\" (use %1)").arg(Catalog::knownBackends().join(QStringLiteral(", ")));
                    return false;
                }
                page->source.backend = backend.toString();
            }
        } else {
            *error = pageWhere + QStringLiteral(": unknown source type \"%1\"").arg(type);
            return false;
        }
    }
    // `needs` so faz sentido onde o shell confere antes de carregar o modulo (KCM); em outra origem seria
    // ignorado em silencio, entao o catalogo recusa.
    if (!page->needs.isEmpty() && page->source.type != PageSource::Kcm) {
        *error = pageWhere + QStringLiteral(": \"needs\" only applies to \"kcm\" pages");
        return false;
    }
    page->groupId = group.id;
    page->groupTitle = group.title;
    seen->insert(id);
    return true;
}
} // namespace

QStringList Catalog::knownBackends()
{
    return {QStringLiteral("text-scale"), QStringLiteral("updates"), QStringLiteral("privacy")};
}

QStringList Catalog::knownServices()
{
    return {QStringLiteral("pipewire"), QStringLiteral("compositor"), QStringLiteral("bluez"), QStringLiteral("cups"), QStringLiteral("upower"), QStringLiteral("powerdevil"), QStringLiteral("accountsservice"), QStringLiteral("packagekit")};
}

Catalog Catalog::fromJson(const QByteArray &json, QString *error)
{
    QString err;
    if (!error) {
        error = &err;
    }
    error->clear();

    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(json, &parseError);
    if (doc.isNull() || !doc.isObject()) {
        *error = QStringLiteral("invalid JSON: %1").arg(parseError.errorString());
        return {};
    }
    const QJsonObject root = doc.object();
    const int version = root.value(QStringLiteral("version")).toInt(-1);
    if (version != kSupportedVersion) {
        *error = QStringLiteral("unsupported catalog version %1 (expected %2)").arg(version).arg(kSupportedVersion);
        return {};
    }
    if (!root.value(QStringLiteral("groups")).isArray()) {
        *error = QStringLiteral("\"groups\" must be a list");
        return {};
    }

    Catalog catalog;
    QSet<QString> seenPages;
    QSet<QString> seenGroups;
    for (const QJsonValue &gv : root.value(QStringLiteral("groups")).toArray()) {
        const QJsonObject go = gv.toObject();
        CatalogGroup group;
        if (!requiredString(go, QStringLiteral("id"), QStringLiteral("group"), &group.id, error)
            || !requiredString(go, QStringLiteral("title"), QStringLiteral("group \"%1\"").arg(group.id), &group.title, error)) {
            return {};
        }
        if (!validId(group.id) || seenGroups.contains(group.id)) {
            *error = QStringLiteral("group \"%1\": invalid or duplicate id").arg(group.id);
            return {};
        }
        seenGroups.insert(group.id);
        const QJsonValue pagesValue = go.value(QStringLiteral("pages"));
        if (!pagesValue.isUndefined() && !pagesValue.isArray()) {
            *error = QStringLiteral("group \"%1\": \"pages\" must be a list").arg(group.id);
            return {};
        }
        for (const QJsonValue &pv : pagesValue.toArray()) {
            CatalogPage page;
            if (!parsePage(pv.toObject(), group, &seenPages, &page, error)) {
                return {};
            }
            group.pages << page;
        }
        catalog.m_groups << group;
    }
    // Subpagina: o pai existe, e do mesmo grupo e nao e subpagina tambem (um nivel so).
    for (const CatalogGroup &g : catalog.m_groups) {
        for (const CatalogPage &p : g.pages) {
            if (p.parent.isEmpty()) {
                continue;
            }
            const CatalogPage *parent = catalog.page(p.parent);
            if (!parent || parent->groupId != g.id || !parent->parent.isEmpty() || p.parent == p.id) {
                *error = QStringLiteral("page \"%1\": \"parent\" must be a page of the same group that is not a subpage").arg(p.id);
                return {};
            }
        }
    }
    // Pagina inicial explicita: acrescentar ou reordenar grupos nao muda em que pagina o app abre.
    const QJsonValue defaultPage = root.value(QStringLiteral("defaultPage"));
    if (!defaultPage.isUndefined()) {
        const CatalogPage *start = defaultPage.isString() ? catalog.page(defaultPage.toString()) : nullptr;
        if (!start || !start->parent.isEmpty()) { // uma subpagina nao esta na barra lateral
            *error = QStringLiteral("\"defaultPage\" must be the id of a page of the catalog that is not a subpage");
            return {};
        }
        catalog.m_defaultPage = defaultPage.toString();
    }
    return catalog;
}

Catalog Catalog::fromFile(const QString &path, QString *error)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        if (error) {
            *error = QStringLiteral("cannot read %1: %2").arg(path, f.errorString());
        }
        return {};
    }
    return fromJson(f.readAll(), error);
}

QList<CatalogPage> Catalog::pages() const
{
    QList<CatalogPage> all;
    for (const CatalogGroup &g : m_groups) {
        all << g.pages;
    }
    return all;
}

const CatalogPage *Catalog::page(const QString &id) const
{
    for (const CatalogGroup &g : m_groups) {
        for (const CatalogPage &p : g.pages) {
            if (p.id == id) {
                return &p;
            }
        }
    }
    return nullptr;
}

QString Catalog::defaultPageId() const
{
    return m_defaultPage.isEmpty() ? firstPageId() : m_defaultPage;
}

QString Catalog::firstPageId() const
{
    for (const CatalogGroup &g : m_groups) {
        if (!g.pages.isEmpty()) {
            return g.pages.first().id;
        }
    }
    return {};
}
