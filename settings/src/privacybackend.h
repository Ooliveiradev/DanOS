// SPDX-License-Identifier: MIT
// Backend da pagina Privacidade (CF18, #142, RF18, RNF06): le o estado real de cada coletor de dados. So Qt Core, de proposito
// (nenhuma conexao de rede; o teste tst_privacybackend confere que Qt Network nao e carregada). O "Desligar tudo" vem no PR
// seguinte da #142.
//
// A lista vem de data/coletores.json, lida por aqui do recurso do app (nao ha mais XMLHttpRequest nem
// QML_XHR_ALLOW_FILE_READ). Cada comando do arquivo e uma LISTA DE ARGUMENTOS executada direto pelo QProcess, sem shell.
//
// Estado de cada coletor: "on", "off", "absent" (pacote nao instalado) ou "unknown". Qualquer falha de leitura (programa que
// nao existe, saida fora de `on` e `off`, tempo esgotado, arquivo ilegivel) e "unknown", nunca "off".
//
// Ligacao com o app: contrato oficial de pagina com backend (ADR 0006, adendo CF33): source.backend = "privacy".
#pragma once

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
    // Lista pronta para a pagina: id, name e sends (no idioma do usuario), isoDefault, needsAdmin e state.
    Q_PROPERTY(QVariantList collectors READ collectors NOTIFY changed)
    // A lista de coletores foi lida e e valida.
    Q_PROPERTY(bool available READ available NOTIFY changed)
    // Lendo o estado agora.
    Q_PROPERTY(bool reading READ reading NOTIFY changed)

public:
    struct Config {
        QString collectorsFile;
        QString dpkgStatus;
        int probeTimeoutMs = 5000;
    };

    // Os caminhos da maquina (recurso do app e /var/lib/dpkg/status).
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

    // Le de novo o estado de todos os coletores (o construtor ja comeca a ler). Nao faz nada se ja esta lendo.
    Q_INVOKABLE void refresh();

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
        QStringList disableArgv; // validado na carga; executado so pelo "Desligar tudo" (PR seguinte)
        QString state = QStringLiteral("unknown");
    };

    bool load();
    void startRead();
    void finishRead();
    void startProbe(int index);
    void probeDone(int index, QProcess *process, const QString &line);
    void conclude(int index, const QString &line);
    QString fileState(const Collector &c) const;
    QProcess *makeProcess(const QString &program, const QStringList &args);

    Config m_config;
    QList<Collector> m_items;
    bool m_available = false;
    bool m_reading = false;
    int m_pending = 0;
};
