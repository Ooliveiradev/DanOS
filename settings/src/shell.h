// SPDX-License-Identifier: MIT
// Estado do shell das Configuracoes (CF22, #149): catalogo, pagina aberta e o estado dela.
// A janela QML so desenha o que o Shell expoe. Falha ao carregar uma pagina vira estado
// "error" com mensagem na area da pagina; nunca derruba o app.
#pragma once

#include "catalog.h"
#include "modulehost.h"
#include "recentstore.h"
#include "searchindex.h"
#include "searchmodel.h"
#include "sidebarmodel.h"

#include <QObject>
#include <QQmlEngine>
#include <QVariantList>
#include <functional>

class Shell : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString appName READ appName CONSTANT)
    Q_PROPERTY(QString appIcon READ appIcon CONSTANT)
    Q_PROPERTY(SidebarModel *sidebar READ sidebar CONSTANT)
    Q_PROPERTY(ModuleHost *host READ host CONSTANT)
    // Busca (CF23, #150): resultados da consulta ou, sem texto, os recentes.
    Q_PROPERTY(SearchModel *search READ search CONSTANT)
    Q_PROPERTY(QString initialPageId READ initialPageId WRITE setInitialPageId NOTIFY initialPageIdChanged)
    Q_PROPERTY(QString currentPageId READ currentPageId NOTIFY pageChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY pageChanged)
    // "kcm", "qml" ou "none".
    Q_PROPERTY(QString pageKind READ pageKind NOTIFY pageChanged)
    Q_PROPERTY(QString qmlSource READ qmlSource NOTIFY pageChanged)
    // Backend C++ da pagina QML aberta (catalogo: source.backend), ou nulo. Nasce ao abrir a pagina e morre ao trocar
    // de pagina ou no shutdown, como o modulo do ModuleHost (ADR 0006, adendo CF33).
    Q_PROPERTY(QObject *backend READ backend NOTIFY pageChanged)
    // Subpaginas (catalogo: parent): id da pagina que marca a barra lateral (a pagina pai, se a aberta e subpagina), o pai e os atalhos
    // para as subpaginas da pagina aberta ({pageId, title, iconName}, titulo no idioma de origem).
    Q_PROPERTY(QString sidebarPageId READ sidebarPageId NOTIFY pageChanged)
    Q_PROPERTY(QString parentPageId READ parentPageId NOTIFY pageChanged)
    Q_PROPERTY(QString parentTitle READ parentTitle NOTIFY pageChanged)
    Q_PROPERTY(QVariantList subPages READ subPages NOTIFY pageChanged)
    // "ready", "unavailable", "noPermission" ou "error".
    Q_PROPERTY(QString pageState READ pageState NOTIFY stateChanged)
    // Texto para a area da pagina quando ela nao esta pronta (ja traduzido).
    Q_PROPERTY(QString pageMessage READ pageMessage NOTIFY stateChanged)

public:
    // `engine` hospeda os KCMs; o Shell nao e dono dele. `recentsPath` e o arquivo dos recentes
    // da busca (vazio: o caminho padrao do app).
    Shell(const Catalog &catalog, const QString &catalogError, QQmlEngine *engine, const QString &recentsPath = {}, QObject *parent = nullptr);
    ~Shell() override;
    // Chamar antes de destruir o motor QML: a interface larga a pagina e o modulo hospedado
    // e descarregado, sem a janela ainda apontar para ele.
    void shutdown();

    QString appName() const;
    QString appIcon() const;
    SidebarModel *sidebar() const { return m_sidebar; }
    ModuleHost *host() const { return m_host; }
    SearchModel *search() const { return m_search; }
    RecentStore &recents() { return m_recents; }
    QString initialPageId() const;
    void setInitialPageId(const QString &id);
    QString currentPageId() const { return m_page.id; }
    QString currentTitle() const { return m_page.title; }
    QString pageKind() const;
    QString qmlSource() const { return m_page.source.type == PageSource::Qml ? m_page.source.value : QString(); }
    QObject *backend() const { return m_backend; }
    QString pageState() const { return m_state; }
    QString parentPageId() const { return m_page.parent; }
    QString sidebarPageId() const { return m_page.parent.isEmpty() ? m_page.id : m_page.parent; }
    QString parentTitle() const;
    QVariantList subPages() const;
    QString pageMessage() const;

    // Abre a pagina `id`. Devolve false se o id nao existe (o estado nao muda).
    Q_INVOKABLE bool openPage(const QString &id);
    // Abre o resultado da busca: guarda nos recentes, abre a pagina e pede o destaque do controle
    // (anchorRequested). Devolve false se a entrada nao existe.
    Q_INVOKABLE bool openEntry(const QString &entryId);
    // Sinonimos da busca (lista editavel, data/synonyms.json); refaz o indice.
    void setSynonyms(const QList<QStringList> &groups);
    // Refaz o indice no idioma ativo (ao abrir o app e ao mudar o idioma).
    void rebuildSearchIndex();
    // Confere se um servico de `needs` esta rodando (padrao: ServiceCheck::isRunning). Os testes trocam.
    using ServiceProbe = std::function<bool(const QString &)>;
    void setServiceProbe(ServiceProbe probe);

    // A pagina QML propria, ja criada, declara o estado: "ready", "unavailable" ou
    // "noPermission", com a razao (texto da propria pagina, ja traduzido).
    Q_INVOKABLE void reportPageState(const QString &state, const QString &reason);
    // A interface nao conseguiu criar a pagina QML. `detail` vai so para o registro.
    Q_INVOKABLE void reportLoadError(const QString &detail);
    // Liga o Ctrl+F da janela (FindShortcut, D4). A janela chama ao ficar pronta; uma vez por janela.
    Q_INVOKABLE void attachFindShortcut(QObject *window);

Q_SIGNALS:
    // Antes de trocar a pagina: a interface larga a pagina atual, que pode morrer.
    void aboutToChangePage();
    void pageChanged();
    void stateChanged();
    void initialPageIdChanged();
    // Depois de abrir a pagina de um resultado: a interface foca o controle com este objectName.
    void anchorRequested(const QString &anchor);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void setState(const QString &state, const QString &reason);
    void closeBackend();
    QString firstMissingService(const CatalogPage &page) const;

    Catalog m_catalog;
    QString m_catalogError;
    SidebarModel *m_sidebar;
    ModuleHost *m_host;
    QObject *m_backend = nullptr; // filho do Shell; destruido por closeBackend()
    SearchIndex m_index;
    RecentStore m_recents;
    SearchModel *m_search;
    QString m_initialPageId;
    CatalogPage m_page;
    QString m_state;
    QString m_reason;
    ServiceProbe m_probe;
};
