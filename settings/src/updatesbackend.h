// SPDX-License-Identifier: MIT
// Pagina Atualizacoes (CF35, #162, RF35): o que a pagina sabe e faz, so com Qt Core (sem rede, de proposito: RNF06).
// A pagina nao verifica nem instala nada: quem consulta os repositorios e aplica as atualizacoes e o Discover (com o
// PackageKit como motor), que ela abre na secao de atualizacoes. Aqui so ficam duas coisas:
//  - ler (so leitura) se o sistema pede reinicio (/var/run/reboot-required, que o update-notifier cria depois de
//    atualizar o kernel e outros pacotes). A pagina so mostra o aviso: nunca reinicia e nunca pede reinicio;
//  - abrir o Discover com `--mode update`, um processo separado e desanexado, como o usuario.
//
// Ligacao com o app: contrato oficial de pagina QML com backend C++ (ADR 0006, adendo CF33): o catalogo declara
// source.backend = "updates", PageBackends::create cria o objeto ao abrir a pagina (estado lido de novo a cada abertura) e o
// Shell o destroi ao trocar de pagina; a pagina o recebe na propriedade "backend".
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

    // Criado pela fabrica de backends, com o Discover e o arquivo de reinicio da maquina (ou os que um teste de janela
    // pediu em useForTesting).
    explicit UpdatesBackend(QObject *parent = nullptr);
    // `program`: nome ou caminho do Discover; `rebootFile`: arquivo que o sistema cria quando pede reinicio.
    UpdatesBackend(const QString &program, const QString &rebootFile, QObject *parent = nullptr);

    // So para testes: o que o construtor sem argumentos usa dali em diante (a fabrica nao tem como passar outros).
    static void useForTesting(const QString &program, const QString &rebootFile);
    static void resetForTesting();

    bool discoverAvailable() const { return m_discoverAvailable; }
    bool rebootRequired() const { return m_rebootRequired; }
    bool launchFailed() const { return m_launchFailed; }

    // Le de novo o estado do sistema (o construtor ja le; a pagina chama ao voltar para a janela).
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
