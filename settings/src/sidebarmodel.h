// SPDX-License-Identifier: MIT
// View do catalogo para a barra lateral agrupada: uma linha por pagina, com o grupo como
// papel (a lista agrupa por `groupTitle`). Os textos saem no idioma de origem; a interface
// traduz com i18n().
#pragma once

#include "catalog.h"

#include <QAbstractListModel>
#include <QHash>

class SidebarModel : public QAbstractListModel
{
    Q_OBJECT

public:
    enum Role {
        PageIdRole = Qt::UserRole + 1,
        TitleRole,
        IconNameRole,
        DescriptionRole,
        KeywordsRole,
        GroupIdRole,
        GroupTitleRole,
    };

    explicit SidebarModel(const Catalog &catalog, QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    // Linha da pagina na barra lateral; para uma subpagina, a linha da pagina pai.
    Q_INVOKABLE int indexOfPage(const QString &id) const;

private:
    QList<CatalogPage> m_pages; // so as paginas da barra lateral (sem subpaginas)
    QHash<QString, QString> m_parents; // subpagina -> pai
};
