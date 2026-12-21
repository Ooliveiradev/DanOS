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
    // So para Qml: nome do backend C++ da pagina (PageBackends, ADR 0006 adendo CF33); vazio se a pagina nao tem.
    QString backend;
};

// Opcao dentro de uma pagina, achavel pela busca (#150). `anchor` e o objectName do controle na
// pagina; vazio leva so a pagina. `toConfirm`: a opcao ainda nao foi conferida na pagina real.
struct CatalogOption {
    QString id;
    QString title; // texto de origem (en-US); a interface traduz
    QString description;
    QString anchor;
    QStringList keywords;
    bool toConfirm = false;
};

struct CatalogPage {
    QString id;
    QString title; // texto de origem (en-US); a interface traduz
    QString icon; // nome de icone do tema Breeze
    QString description;
    QStringList keywords; // palavras-chave para a busca (#150)
    PageSource source;
    // Servicos do sistema de que a pagina precisa (`pipewire`, `compositor`). Vale para paginas `kcm`: se faltar
    // um, o shell nem carrega o modulo e mostra a pagina como indisponivel, com o motivo (CF25, #152).
    QStringList needs;
    QList<CatalogOption> options;
    // Subpagina (R24-5, #152): id da pagina do mesmo grupo que a abre por um atalho no alto dela. Fica fora da barra lateral;
    // a busca e o --page a abrem como qualquer pagina. Vazio nas paginas da barra lateral.
    QString parent;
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
    // Nomes validos em `needs` de uma pagina.
    static QStringList knownServices();
    // Nomes validos em "backend" de uma pagina qml (a fabrica esta em pagebackend.cpp).
    static QStringList knownBackends();

    // Em caso de erro devolve um catalogo vazio e preenche `error` (texto tecnico, em ingles).
    static Catalog fromJson(const QByteArray &json, QString *error);
    static Catalog fromFile(const QString &path, QString *error);

    const QList<CatalogGroup> &groups() const { return m_groups; }
    // Paginas na ordem da barra lateral (grupos sem pagina nao entram).
    QList<CatalogPage> pages() const;
    const CatalogPage *page(const QString &id) const;
    QString firstPageId() const;
    // Pagina em que o app abre: o campo "defaultPage" do catalogo (explicito, nao depende da ordem dos grupos)
    // ou, sem ele, a primeira pagina. Sempre existe no catalogo, ou e vazia se nao ha pagina.
    QString defaultPageId() const;

private:
    QList<CatalogGroup> m_groups;
    QString m_defaultPage;
};
