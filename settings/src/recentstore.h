// SPDX-License-Identifier: MIT
// Recentes da busca (CF23, #150): ids das ultimas 10 entradas abertas, guardados so no disco
// local do usuario (RNF06), em ${XDG_STATE_HOME:-~/.local/state}/<app>/recentes.json. Nada
// sai da maquina e nao ha sincronizacao.
#pragma once

#include <QString>
#include <QStringList>

class RecentStore
{
public:
    static constexpr int kMax = 10;

    // Caminho padrao (provisorio; a pasta segue o id do app).
    static QString defaultPath(const QString &appId);

    // `path` vazio: so em memoria (nada e lido nem gravado).
    explicit RecentStore(const QString &path = {});

    const QStringList &ids() const { return m_ids; }
    const QString &path() const { return m_path; }

    // Poe `id` no topo (sem repetir) e grava; guarda no maximo kMax.
    void add(const QString &id);
    // Remove `id` (entrada que deixou de existir) e grava.
    void remove(const QString &id);
    // Apaga a lista e o arquivo.
    void clear();

private:
    void load();
    void save() const;

    QString m_path;
    QStringList m_ids;
};
