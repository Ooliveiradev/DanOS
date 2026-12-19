// SPDX-License-Identifier: MIT
#include "searchmodel.h"

SearchModel::SearchModel(const SearchIndex *index, RecentStore *recents, QObject *parent)
    : QAbstractListModel(parent)
    , m_index(index)
    , m_recents(recents)
{
    refresh();
}

int SearchModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_ids.size();
}

QVariant SearchModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_ids.size()) {
        return {};
    }
    const SearchEntry *e = m_index->entry(m_ids.at(index.row()));
    if (!e) {
        return {};
    }
    switch (role) {
    case EntryIdRole:
        return e->id;
    case TitleRole:
    case Qt::DisplayRole:
        return e->title;
    case PageTitleRole:
        return e->pageTitle;
    case GroupTitleRole:
        return e->groupTitle;
    case IconNameRole:
        return e->iconName;
    case IsOptionRole:
        return e->isOption;
    case ToConfirmRole:
        return e->toConfirm;
    }
    return {};
}

QHash<int, QByteArray> SearchModel::roleNames() const
{
    return {
        {EntryIdRole, "entryId"},
        {TitleRole, "title"},
        {PageTitleRole, "pageTitle"},
        {GroupTitleRole, "groupTitle"},
        {IconNameRole, "iconName"},
        {IsOptionRole, "isOption"},
        {ToConfirmRole, "toConfirm"},
    };
}

void SearchModel::setQuery(const QString &query)
{
    if (query == m_query) {
        return;
    }
    m_query = query;
    refresh();
    Q_EMIT queryChanged();
}

bool SearchModel::showingRecents() const
{
    return SearchIndex::normalize(m_query).isEmpty();
}

QString SearchModel::entryIdAt(int row) const
{
    return row >= 0 && row < m_ids.size() ? m_ids.at(row) : QString();
}

void SearchModel::clearRecents()
{
    m_recents->clear();
    refresh();
}

void SearchModel::refresh()
{
    QStringList ids;
    if (showingRecents()) {
        for (const QString &id : m_recents->ids()) {
            if (m_index->entry(id)) { // entrada que deixou de existir nao aparece
                ids << id;
            }
        }
    } else {
        for (const SearchResult &r : m_index->search(m_query, kMaxResults)) {
            ids << r.entryId;
        }
    }
    beginResetModel();
    m_ids = ids;
    endResetModel();
    Q_EMIT resultsChanged();
}
