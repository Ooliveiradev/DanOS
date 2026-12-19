// SPDX-License-Identifier: MIT
// Indice de busca das Configuracoes (CF23, #150): paginas e opcoes do catalogo, em memoria,
// montado ao abrir o app e ao mudar o idioma. Sem rede, sem arquivo, sem processo residente.
// Casa sem diferenca de maiusculas e acentos (pt-BR), por prefixo e fragmento de palavra, e
// expande sinonimos de uma lista editavel (data/synonyms.json).
#pragma once

#include "catalog.h"

#include <QHash>
#include <QList>
#include <QString>
#include <QStringList>
#include <functional>

struct SearchEntry {
    QString id; // "<pagina>" ou "<pagina>/<opcao>": estavel, e o que os recentes guardam
    QString pageId;
    QString anchor; // objectName do controle a destacar; vazio para a pagina
    QString title; // ja no idioma ativo
    QString pageTitle;
    QString groupTitle;
    QString iconName;
    QString description;
    QStringList keywords;
    bool isOption = false;
    bool toConfirm = false;

    // Texto normalizado (so para o casamento).
    QString nTitle;
    QString nPageTitle;
    QStringList nKeywords;
    QString nDescription;
};

struct SearchResult {
    QString entryId;
    int score = 0;
};

class SearchIndex
{
public:
    // Traduz um texto de origem do catalogo para o idioma ativo.
    using Translate = std::function<QString(const QString &)>;
    // Palavras-chave extras de uma pagina (metadados X-KDE-Keywords do plugin, por exemplo).
    using ExtraKeywords = std::function<QStringList(const CatalogPage &)>;

    // Minusculas, sem acentos, sem hifen e sem pontuacao, espacos unicos: "Wi-Fi" vira "wifi".
    static QString normalize(const QString &text);

    // Le a lista de sinonimos (versao 1: {"groups": [["wifi", "wi-fi", ...], ...]}).
    static QList<QStringList> parseSynonyms(const QByteArray &json, QString *error);

    void build(const Catalog &catalog, const Translate &translate, const ExtraKeywords &extra = {});
    void setSynonyms(const QList<QStringList> &groups);

    // Entradas que casam, da melhor para a pior; no maximo `limit`.
    QList<SearchResult> search(const QString &query, int limit = 50) const;

    const SearchEntry *entry(const QString &id) const;
    const QList<SearchEntry> &entries() const { return m_entries; }
    int size() const { return m_entries.size(); }

    // Pontuacao por camada, da mais forte a mais fraca (publica para os testes).
    enum Tier {
        TitleExact = 1000,
        TitlePrefix = 800,
        TitleWord = 700,
        TitleFragment = 500,
        KeywordPhrase = 450, // a consulta inteira e uma palavra-chave (ou frase) declarada
        KeywordExact = 400,
        KeywordPrefix = 350,
        KeywordFragment = 250,
        Description = 100,
    };

private:
    int scoreEntry(const SearchEntry &e, const QString &query, const QStringList &tokens) const;
    QStringList expandQuery(const QString &normalizedQuery) const;

    QList<SearchEntry> m_entries;
    QHash<QString, int> m_byId;
    QList<QStringList> m_synonyms; // frases ja normalizadas
};
