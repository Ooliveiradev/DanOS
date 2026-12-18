// SPDX-License-Identifier: MIT
// Estado do shell das Configuracoes (CF22, #149): catalogo, pagina aberta e o estado dela.
// A janela QML so desenha o que o Shell expoe. Falha ao carregar uma pagina vira estado
// "error" com mensagem na area da pagina; nunca derruba o app.
#pragma once

#include "catalog.h"
#include "modulehost.h"
#include "sidebarmodel.h"

#include <QObject>
#include <QQmlEngine>

class Shell : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString appName READ appName CONSTANT)
    Q_PROPERTY(QString appIcon READ appIcon CONSTANT)
    Q_PROPERTY(SidebarModel *sidebar READ sidebar CONSTANT)
    Q_PROPERTY(ModuleHost *host READ host CONSTANT)
    Q_PROPERTY(QString initialPageId READ initialPageId WRITE setInitialPageId NOTIFY initialPageIdChanged)
    Q_PROPERTY(QString currentPageId READ currentPageId NOTIFY pageChanged)
    Q_PROPERTY(QString currentTitle READ currentTitle NOTIFY pageChanged)
    // "kcm", "qml" ou "none".
    Q_PROPERTY(QString pageKind READ pageKind NOTIFY pageChanged)
    Q_PROPERTY(QString qmlSource READ qmlSource NOTIFY pageChanged)
    // "ready", "unavailable", "noPermission" ou "error".
    Q_PROPERTY(QString pageState READ pageState NOTIFY stateChanged)
    // Texto para a area da pagina quando ela nao esta pronta (ja traduzido).
    Q_PROPERTY(QString pageMessage READ pageMessage NOTIFY stateChanged)

public:
    // `engine` hospeda os KCMs; o Shell nao e dono dele.
    Shell(const Catalog &catalog, const QString &catalogError, QQmlEngine *engine, QObject *parent = nullptr);
    ~Shell() override;
    // Chamar antes de destruir o motor QML: a interface larga a pagina e o modulo hospedado
    // e descarregado, sem a janela ainda apontar para ele.
    void shutdown();

    QString appName() const;
    QString appIcon() const;
    SidebarModel *sidebar() const { return m_sidebar; }
    ModuleHost *host() const { return m_host; }
    QString initialPageId() const;
    void setInitialPageId(const QString &id);
    QString currentPageId() const { return m_page.id; }
    QString currentTitle() const { return m_page.title; }
    QString pageKind() const;
    QString qmlSource() const { return m_page.source.type == PageSource::Qml ? m_page.source.value : QString(); }
    QString pageState() const { return m_state; }
    QString pageMessage() const;

    // Abre a pagina `id`. Devolve false se o id nao existe (o estado nao muda).
    Q_INVOKABLE bool openPage(const QString &id);
    // A pagina QML propria, ja criada, declara o estado: "ready", "unavailable" ou
    // "noPermission", com a razao (texto da propria pagina, ja traduzido).
    Q_INVOKABLE void reportPageState(const QString &state, const QString &reason);
    // A interface nao conseguiu criar a pagina QML. `detail` vai so para o registro.
    Q_INVOKABLE void reportLoadError(const QString &detail);

Q_SIGNALS:
    // Antes de trocar a pagina: a interface larga a pagina atual, que pode morrer.
    void aboutToChangePage();
    void pageChanged();
    void stateChanged();
    void initialPageIdChanged();

private:
    void setState(const QString &state, const QString &reason);

    Catalog m_catalog;
    QString m_catalogError;
    SidebarModel *m_sidebar;
    ModuleHost *m_host;
    QString m_initialPageId;
    CatalogPage m_page;
    QString m_state;
    QString m_reason;
};
