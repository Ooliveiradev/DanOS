// SPDX-License-Identifier: MIT
#include "searchindex.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <algorithm>

namespace
{
// O token comeca alguma palavra do texto?
bool hasWordPrefix(const QString &text, const QString &token)
{
    int from = 0;
    while (true) {
        const int i = text.indexOf(token, from);
        if (i < 0) {
            return false;
        }
        if (i == 0 || text.at(i - 1) == QLatin1Char(' ')) {
            return true;
        }
        from = i + 1;
    }
}

// Melhor camada de um token contra o titulo.
int titleTier(const QString &title, const QString &token)
{
    if (title.startsWith(token)) {
        return SearchIndex::TitlePrefix;
    }
    if (hasWordPrefix(title, token)) {
        return SearchIndex::TitleWord;
    }
    return title.contains(token) ? SearchIndex::TitleFragment : 0;
}

int keywordTier(const QString &keyword, const QString &token)
{
    if (keyword == token) {
        return SearchIndex::KeywordExact;
    }
    if (keyword.startsWith(token) || hasWordPrefix(keyword, token)) {
        return SearchIndex::KeywordPrefix;
    }
    return keyword.contains(token) ? SearchIndex::KeywordFragment : 0;
}
} // namespace

QString SearchIndex::normalize(const QString &text)
{
    const QString decomposed = text.normalized(QString::NormalizationForm_D).toCaseFolded();
    QString out;
    out.reserve(decomposed.size());
    bool pendingSpace = false;
    for (const QChar c : decomposed) {
        if (c.category() == QChar::Mark_NonSpacing) {
            continue; // acento
        }
        if (c == QLatin1Char('-') || c == QLatin1Char('\'') || c == QChar(0x2019)) {
            continue; // "wi-fi" e "wifi" sao a mesma palavra
        }
        if (c.isLetterOrNumber()) {
            if (pendingSpace && !out.isEmpty()) {
                out += QLatin1Char(' ');
            }
            pendingSpace = false;
            out += c;
        } else {
            pendingSpace = true;
        }
    }
    return out;
}

QList<QStringList> SearchIndex::parseSynonyms(const QByteArray &json, QString *error)
{
    QString err;
    if (!error) {
        error = &err;
    }
    error->clear();
    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(json, &parseError);
    if (doc.isNull() || !doc.isObject()) {
        *error = QStringLiteral("invalid JSON: %1").arg(parseError.errorString());
        return {};
    }
    const QJsonObject root = doc.object();
    if (root.value(QStringLiteral("version")).toInt(-1) != 1) {
        *error = QStringLiteral("unsupported synonyms version");
        return {};
    }
    if (!root.value(QStringLiteral("groups")).isArray()) {
        *error = QStringLiteral("\"groups\" must be a list");
        return {};
    }
    QList<QStringList> groups;
    for (const QJsonValue &gv : root.value(QStringLiteral("groups")).toArray()) {
        if (!gv.isArray()) {
            *error = QStringLiteral("each synonym group must be a list");
            return {};
        }
        QStringList group;
        for (const QJsonValue &v : gv.toArray()) {
            if (!v.isString() || v.toString().trimmed().isEmpty()) {
                *error = QStringLiteral("synonyms must be non-empty text");
                return {};
            }
            group << v.toString();
        }
        if (group.size() < 2) {
            *error = QStringLiteral("a synonym group needs at least 2 terms");
            return {};
        }
        groups << group;
    }
    return groups;
}

void SearchIndex::setSynonyms(const QList<QStringList> &groups)
{
    m_synonyms.clear();
    for (const QStringList &g : groups) {
        QStringList normalized;
        for (const QString &term : g) {
            const QString n = normalize(term);
            if (!n.isEmpty() && !normalized.contains(n)) {
                normalized << n;
            }
        }
        if (normalized.size() >= 2) {
            m_synonyms << normalized;
        }
    }
}

void SearchIndex::build(const Catalog &catalog, const Translate &translate, const ExtraKeywords &extra)
{
    m_entries.clear();
    m_byId.clear();
    const auto tr = [&](const QString &text) { return text.isEmpty() || !translate ? text : translate(text); };

    for (const CatalogPage &page : catalog.pages()) {
        SearchEntry e;
        e.id = page.id;
        e.pageId = page.id;
        e.title = tr(page.title);
        e.pageTitle = e.title;
        e.groupTitle = tr(page.groupTitle);
        e.iconName = page.icon;
        e.description = tr(page.description);
        e.keywords = page.keywords;
        if (extra) {
            e.keywords += extra(page);
        }
        // O titulo de origem (en-US) tambem acha a pagina quando o idioma ativo e outro.
        if (e.title != page.title) {
            e.keywords << page.title;
        }
        m_byId.insert(e.id, m_entries.size());
        m_entries << e;

        for (const CatalogOption &opt : page.options) {
            SearchEntry o;
            o.id = page.id + QLatin1Char('/') + opt.id;
            o.pageId = page.id;
            o.anchor = opt.anchor;
            o.title = tr(opt.title);
            o.pageTitle = e.title;
            o.groupTitle = e.groupTitle;
            o.iconName = page.icon;
            o.description = tr(opt.description);
            o.keywords = opt.keywords;
            if (o.title != opt.title) {
                o.keywords << opt.title;
            }
            o.isOption = true;
            o.toConfirm = opt.toConfirm;
            m_byId.insert(o.id, m_entries.size());
            m_entries << o;
        }
    }
    for (SearchEntry &e : m_entries) {
        e.nTitle = normalize(e.title);
        e.nPageTitle = normalize(e.pageTitle);
        e.nDescription = normalize(e.description);
        e.nKeywords.clear();
        for (const QString &k : std::as_const(e.keywords)) {
            const QString n = normalize(k);
            if (!n.isEmpty()) {
                e.nKeywords << n;
            }
        }
    }
}

const SearchEntry *SearchIndex::entry(const QString &id) const
{
    const auto it = m_byId.constFind(id);
    return it == m_byId.cend() ? nullptr : &m_entries.at(it.value());
}

// A consulta inteira e uma frase de algum grupo (ou o comeco dela, com 3 letras ou mais):
// as outras frases do grupo tambem valem.
QStringList SearchIndex::expandQuery(const QString &q) const
{
    QStringList alternatives;
    for (const QStringList &group : m_synonyms) {
        const bool hit = std::any_of(group.cbegin(), group.cend(), [&](const QString &phrase) {
            return phrase == q || (q.size() >= 3 && phrase.startsWith(q));
        });
        if (!hit) {
            continue;
        }
        for (const QString &phrase : group) {
            if (phrase != q && !alternatives.contains(phrase)) {
                alternatives << phrase;
            }
        }
    }
    return alternatives;
}

int SearchIndex::scoreEntry(const SearchEntry &e, const QString &query, const QStringList &tokens) const
{
    if (e.nTitle == query) {
        return TitleExact;
    }
    int best = TitleExact;
    int phrase = 0;
    for (const QString &k : e.nKeywords) {
        if (tokens.size() > 1 && k == query) {
            phrase = KeywordPhrase;
            break;
        }
    }
    for (const QString &token : tokens) {
        int tokenScore = titleTier(e.nTitle, token);
        for (const QString &k : e.nKeywords) {
            tokenScore = std::max(tokenScore, keywordTier(k, token));
        }
        if (e.isOption && e.nPageTitle.contains(token)) {
            tokenScore = std::max<int>(tokenScore, KeywordFragment);
        }
        if (tokenScore < Description && e.nDescription.contains(token)) {
            tokenScore = Description;
        }
        if (tokenScore == 0) {
            return 0; // todo termo precisa casar em algum campo
        }
        best = std::min(best, tokenScore);
    }
    return std::max(best, phrase);
}

QList<SearchResult> SearchIndex::search(const QString &query, int limit) const
{
    const QString q = normalize(query);
    if (q.isEmpty() || limit <= 0) {
        return {};
    }
    struct Hit {
        int score;
        int order;
    };
    QHash<int, int> best; // posicao no indice -> melhor pontuacao
    const auto run = [&](const QString &text, int percent) {
        const QStringList tokens = text.split(QLatin1Char(' '), Qt::SkipEmptyParts);
        for (int i = 0; i < m_entries.size(); ++i) {
            const int s = scoreEntry(m_entries.at(i), text, tokens) * percent / 100;
            if (s > 0 && s > best.value(i, 0)) {
                best.insert(i, s);
            }
        }
    };
    run(q, 100);
    for (const QString &alt : expandQuery(q)) {
        run(alt, 90); // sinonimo vale um pouco menos que o termo digitado
    }

    QList<Hit> hits;
    hits.reserve(best.size());
    for (auto it = best.cbegin(); it != best.cend(); ++it) {
        hits.append({it.value(), it.key()});
    }
    std::sort(hits.begin(), hits.end(), [&](const Hit &a, const Hit &b) {
        if (a.score != b.score) {
            return a.score > b.score;
        }
        const bool ao = m_entries.at(a.order).isOption;
        const bool bo = m_entries.at(b.order).isOption;
        if (ao != bo) {
            return !ao; // paginas antes das opcoes no empate
        }
        return a.order < b.order; // ordem do catalogo
    });
    QList<SearchResult> out;
    for (int i = 0; i < hits.size() && i < limit; ++i) {
        out.append({m_entries.at(hits.at(i).order).id, hits.at(i).score});
    }
    return out;
}
