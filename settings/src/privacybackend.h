// SPDX-License-Identifier: MIT
// Backend da pagina Privacidade (CF18, #142, RF18, RNF06): le o estado real de cada coletor de dados e executa o "Desligar
// tudo". So Qt Core, de proposito (nenhuma conexao de rede; o teste tst_privacybackend confere que Qt Network nao e carregada).
//
// A lista vem de data/coletores.json, lida por aqui do recurso do app (nao ha mais XMLHttpRequest nem
// QML_XHR_ALLOW_FILE_READ). Cada comando do arquivo e uma LISTA DE ARGUMENTOS executada direto pelo QProcess, sem shell.
//
// Estado de cada coletor: "on", "off", "absent" (pacote nao instalado) ou "unknown". Qualquer falha de leitura (programa que
// nao existe, saida fora de `on` e `off`, tempo esgotado, arquivo ilegivel) e "unknown", nunca "off".
//
// Desligar tudo (decisao do dono): os coletores sem administrador (`needsAdmin: false`) sao desligados aqui, com a conta do
// usuario. Os que exigem administrador vao por UMA acao polkit propria (org.danos.settings.privacy.disable-collectors): o
// pkexec executa o auxiliar privilegiado (danos-privacy-disable), que nao recebe argumento nenhum e so desliga o que a lista
// instalada em /usr/share traz. Este processo nunca diz ao auxiliar o que fazer: so le o que ele relata e confere de novo o
// estado de cada coletor.
//
// Ligacao com o app: contrato oficial de pagina com backend (ADR 0006, adendo CF33): source.backend = "privacy".
#pragma once

#include <QHash>
#include <QJsonObject>
#include <QList>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>

class QProcess;

class PrivacyBackend : public QObject
{
    Q_OBJECT
    // Lista pronta para a pagina: id, name e sends (no idioma do usuario), isoDefault, needsAdmin, state e result.
    Q_PROPERTY(QVariantList collectors READ collectors NOTIFY changed)
    // A lista de coletores foi lida e e valida.
    Q_PROPERTY(bool available READ available NOTIFY changed)
    // Lendo o estado agora.
    Q_PROPERTY(bool reading READ reading NOTIFY changed)
    // Desligando agora (inclui a espera pela senha).
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    // Ha algo ligado ou desconhecido para desligar e nada esta em andamento.
    Q_PROPERTY(bool canDisableAll READ canDisableAll NOTIFY changed)
    // Resultado geral do ultimo "Desligar tudo": "" (nenhum), "done", "denied" (sem permissao de administrador),
    // "helperMissing" (pkexec ou auxiliar nao instalados) ou "failed".
    Q_PROPERTY(QString outcome READ outcome NOTIFY changed)

public:
    struct Config {
        QString collectorsFile;
        QString dpkgStatus;
        QString pkexec;
        QString helper;
        int probeTimeoutMs = 5000;
        int disableTimeoutMs = 15000;
        int helperTimeoutMs = 300000; // inclui o tempo de digitar a senha
    };

    // Os caminhos da maquina (recurso do app, /var/lib/dpkg/status, /usr/bin/pkexec e o auxiliar que o CMake instala).
    static Config defaultConfig();
    // So para testes: o que o construtor sem argumentos usa dali em diante.
    static void useForTesting(const Config &config);
    static void resetForTesting();

    explicit PrivacyBackend(QObject *parent = nullptr);
    PrivacyBackend(const Config &config, QObject *parent = nullptr);
    ~PrivacyBackend() override;

    QVariantList collectors() const;
    bool available() const { return m_available; }
    bool reading() const { return m_reading; }
    bool busy() const { return m_busy; }
    bool canDisableAll() const;
    QString outcome() const { return m_outcome; }

    // Le de novo o estado de todos os coletores (o construtor ja comeca a ler). Nao faz nada se ja esta lendo ou desligando.
    Q_INVOKABLE void refresh();
    // Desliga todos os coletores ligados ou desconhecidos (ver o topo). A pagina so chama depois do aviso e da confirmacao.
    // false se nao pode comecar agora.
    Q_INVOKABLE bool disableAll();

Q_SIGNALS:
    void changed();

private:
    struct Collector {
        QString id;
        QJsonObject name;
        QJsonObject sends;
        QString package;
        QString isoDefault;
        bool needsAdmin = false;
        QStringList readArgv;
        QStringList readFiles; // `file` e `fallbackFile`, nessa ordem
        QString key;
        QString separator = QStringLiteral("=");
        QStringList on;
        QStringList off;
        QString missing; // "on", "off" ou vazio
        QStringList disableArgv;
        QString state = QStringLiteral("unknown");
        QString before;
        QString result;
        bool attempted = false;
        bool attemptOk = false;
    };

    bool load();
    void startRead();
    void finishRead();
    void startProbe(int index);
    void probeDone(int index, QProcess *process, const QString &line);
    void conclude(int index, const QString &line);
    QString fileState(const Collector &c) const;
    void nextUserDisable();
    void startHelper();
    void helperDone(int exitCode, bool normalExit, const QByteArray &output);
    void computeResults();
    QProcess *makeProcess(const QString &program, const QStringList &args);

    Config m_config;
    QList<Collector> m_items;
    bool m_available = false;
    bool m_reading = false;
    bool m_busy = false;
    QString m_outcome;
    int m_pending = 0;
    QList<int> m_userQueue;
    bool m_needHelper = false;
};
