// SPDX-License-Identifier: MIT
// Catalogo declarativo das paginas das Configuracoes (CF22, #149): grupos, paginas e a fonte
// de cada pagina. So dados; a barra lateral e uma view deste modelo (SidebarModel).
#pragma once

#include <QList>
#include <QString>
#include <QStringList>

// De onde vem o conteudo da pagina.
struct PageSource {
    enum Type {
        None, // sem conteudo ainda: a pagina aparece como indisponivel
        Kcm, // modulo QML do KCMUtils; `value` e o id do plugin ou o caminho do .so
        Qml, // componente QML proprio; `value` e a URL (qrc:/ ou file:)
    };
    Type type = None;
    QString value;
};

struct CatalogPage {
    QString id;
    QString title; // texto de origem (en-US); a interface traduz
    QString icon; // nome de icone do tema Breeze
    QString description;
    QStringList keywords; // palavras-chave para a busca (#150)
    PageSource source;
    QString groupId;
    QString groupTitle;
};

struct CatalogGroup {
    QString id;
    QString title;
    QList<CatalogPage> pages;
};

class Catalog
{
public:
    static constexpr int kSupportedVersion = 1;

    // Em caso de erro devolve um catalogo vazio e preenche `error` (texto tecnico, em ingles).
    static Catalog fromJson(const QByteArray &json, QString *error);
    static Catalog fromFile(const QString &path, QString *error);

    const QList<CatalogGroup> &groups() const { return m_groups; }
    // Paginas na ordem da barra lateral (grupos sem pagina nao entram).
    QList<CatalogPage> pages() const;
    const CatalogPage *page(const QString &id) const;
    QString firstPageId() const;

private:
    QList<CatalogGroup> m_groups;
};
