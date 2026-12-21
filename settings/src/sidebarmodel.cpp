// SPDX-License-Identifier: MIT
#include "sidebarmodel.h"

SidebarModel::SidebarModel(const Catalog &catalog, QObject *parent)
    : QAbstractListModel(parent)
{
    // Subpaginas (parent) ficam fora da barra lateral: abrem por um atalho na pagina pai.
    for (const CatalogPage &p : catalog.pages()) {
        if (p.parent.isEmpty()) {
            m_pages << p;
        }
    }
    for (const CatalogPage &p : catalog.pages()) {
        if (!p.parent.isEmpty()) {
            m_parents.insert(p.id, p.parent);
        }
    }
}

int SidebarModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_pages.size());
}

QVariant SidebarModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_pages.size()) {
        return {};
    }
    const CatalogPage &p = m_pages.at(index.row());
    switch (role) {
    case PageIdRole:
        return p.id;
    case TitleRole:
    case Qt::DisplayRole:
        return p.title;
    case IconNameRole:
        return p.icon;
    case DescriptionRole:
        return p.description;
    case KeywordsRole:
        return p.keywords;
    case GroupIdRole:
        return p.groupId;
    case GroupTitleRole:
        return p.groupTitle;
    default:
        return {};
    }
}

QHash<int, QByteArray> SidebarModel::roleNames() const
{
    return {
        {PageIdRole, "pageId"},
        {TitleRole, "title"},
        {IconNameRole, "iconName"},
        {DescriptionRole, "description"},
        {KeywordsRole, "keywords"},
        {GroupIdRole, "groupId"},
        {GroupTitleRole, "groupTitle"},
    };
}

int SidebarModel::indexOfPage(const QString &rawId) const
{
    // Uma subpagina marca na barra lateral a pagina pai.
    const QString id = m_parents.value(rawId, rawId);
    for (int i = 0; i < m_pages.size(); ++i) {
        if (m_pages.at(i).id == id) {
            return i;
        }
    }
    return -1;
}
