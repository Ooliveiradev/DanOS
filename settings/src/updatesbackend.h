// SPDX-License-Identifier: MIT
// Pagina Atualizacoes (CF35, #162, RF35): o que a pagina sabe e faz, so com Qt Core (sem rede, de proposito: RNF06).
// A pagina nao verifica nem instala nada: quem consulta os repositorios e aplica as atualizacoes e o Discover (com o
// PackageKit como motor), que ela abre na secao de atualizacoes. Aqui so ficam duas coisas:
//  - ler (so leitura) se o sistema pede reinicio (/var/run/reboot-required, que o update-notifier cria depois de
//    atualizar o kernel e outros pacotes). A pagina so mostra o aviso: nunca reinicia e nunca pede reinicio;
//  - abrir o Discover com `--mode update`, um processo separado e desanexado, como o usuario.
//
// Ligacao com o app (provisoria, um unico caminho): o main() cria um UpdatesBackend e o poe no contexto do motor como
// `updatesBackend`, porque o contrato oficial de pagina QML com backend C++ (ADR 0006, adendo CF33: `source.backend` no
// catalogo, `PageBackends::create`, `Shell::backend`) esta no #192, ainda nao mesclado. O #192 entra primeiro. Migracao
// depois dele, sem manter os dois caminhos: acrescentar "updates" a `Catalog::knownBackends()` e uma linha em
// `PageBackends::create`, colocar `"backend": "updates"` na `source` da pagina `updates` do catalogo, trocar em UpdatesPage.qml
// `updatesBackend` por `property var backend`, e remover o `setContextProperty` do main.cpp e do tst_updates.cpp (e o
// teste que confere o nome em main.cpp). Esta classe nao muda, so ganha o construtor que a fabrica chama.
#pragma once

#include <QObject>
#include <QString>

class UpdatesBackend : public QObject
{
    Q_OBJECT
    // O Discover esta instalado (o programa existe e e executavel).
    Q_PROPERTY(bool discoverAvailable READ discoverAvailable NOTIFY changed)
    // O sistema pede reinicio para terminar atualizacoes ja instaladas.
    Q_PROPERTY(bool rebootRequired READ rebootRequired NOTIFY changed)
    // A ultima tentativa de abrir o Discover falhou (a pagina mostra o texto, traduzido por ela).
    Q_PROPERTY(bool launchFailed READ launchFailed NOTIFY changed)

public:
    static constexpr const char *kDefaultProgram = "plasma-discover";
    static constexpr const char *kDefaultRebootFile = "/var/run/reboot-required";

    // `program`: nome ou caminho do Discover; `rebootFile`: arquivo que o sistema cria quando pede reinicio.
    // Os padroes sao os da maquina; so os testes passam outros.
    explicit UpdatesBackend(const QString &program = QString::fromLatin1(kDefaultProgram),
                            const QString &rebootFile = QString::fromLatin1(kDefaultRebootFile),
                            QObject *parent = nullptr);

    bool discoverAvailable() const { return m_discoverAvailable; }
    bool rebootRequired() const { return m_rebootRequired; }
    bool launchFailed() const { return m_launchFailed; }

    // Le de novo o estado do sistema (a pagina chama ao abrir e ao voltar para a janela).
    Q_INVOKABLE void refresh();
    // Abre o Discover na secao de atualizacoes. Se ele ja esta aberto, o proprio Discover traz a janela dele para a
    // frente (instancia unica). Devolve false e liga launchFailed se nao deu para abrir.
    Q_INVOKABLE bool openDiscoverUpdates();

Q_SIGNALS:
    void changed();

private:
    QString m_program;
    QString m_rebootFile;
    bool m_discoverAvailable = false;
    bool m_rebootRequired = false;
    bool m_launchFailed = false;
};
