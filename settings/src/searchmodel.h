// SPDX-License-Identifier: MIT
// Lista que a caixa de busca mostra (CF23, #150): os resultados da consulta ou, sem texto,
// os recentes. So le o indice e o armazenamento de recentes; quem abre a pagina e o Shell.
#pragma once

#include "recentstore.h"
#include "searchindex.h"

#include <QAbstractListModel>

class SearchModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    // Sem texto digitado a lista mostra os recentes.
    Q_PROPERTY(bool showingRecents READ showingRecents NOTIFY queryChanged)
    // Ha texto e nada casou.
    Q_PROPERTY(bool noResults READ noResults NOTIFY resultsChanged)
    Q_PROPERTY(int count READ count NOTIFY resultsChanged)

public:
    enum Role {
        EntryIdRole = Qt::UserRole + 1,
        TitleRole,
        PageTitleRole,
        GroupTitleRole,
        IconNameRole,
        IsOptionRole,
        ToConfirmRole,
    };

    static constexpr int kMaxResults = 50;

    SearchModel(const SearchIndex *index, RecentStore *recents, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString query() const { return m_query; }
    void setQuery(const QString &query);
    bool showingRecents() const;
    bool noResults() const { return !showingRecents() && m_ids.isEmpty(); }
    int count() const { return m_ids.size(); }

    // Id da entrada na linha `row` (vazio se nao existe).
    Q_INVOKABLE QString entryIdAt(int row) const;
    // Apaga os recentes (lista e arquivo).
    Q_INVOKABLE void clearRecents();

    // Refaz a lista: o indice foi reconstruido ou os recentes mudaram.
    void refresh();

Q_SIGNALS:
    void queryChanged();
    void resultsChanged();

private:
    const SearchIndex *m_index;
    RecentStore *m_recents;
    QString m_query;
    QStringList m_ids;
};
