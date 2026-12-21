// SPDX-License-Identifier: MIT
// Testes do catalogo, do modelo da barra lateral e da cobertura de traducao (CF22, #149).
#include "catalog.h"
#include "sidebarmodel.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSet>
#include <QTest>

namespace
{
QString unescape(QString s)
{
    s.replace(QLatin1String("\\\""), QLatin1String("\""));
    s.replace(QLatin1String("\\n"), QLatin1String("\n"));
    s.replace(QLatin1String("\\\\"), QLatin1String("\\"));
    return s;
}

QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

// Catalogo de teste em JSON de uma linha por trecho (o moc nao le literal bruto com varias linhas).
const QByteArray kTwoGroups = QByteArray(R"({"version": 1, "groups": [)")
    + R"({"id": "a", "title": "Group A", "pages": [)"
    + R"({"id": "one", "title": "One", "icon": "configure", "description": "First", "keywords": ["x", "y"], )"
    + R"("source": {"type": "kcm", "id": "kcm_one"}},)"
    + R"({"id": "two", "title": "Two", "icon": "configure", "source": {"type": "qml", "url": "qrc:/Two.qml"}}]},)"
    + R"({"id": "empty", "title": "Empty group", "pages": []},)"
    + R"({"id": "b", "title": "Group B", "pages": [{"id": "three", "title": "Three", "icon": "configure"}]}]})";

// Catalogo com uma unica pagina, para os casos invalidos.
QByteArray withPage(const char *pageJson)
{
    return QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [)") + pageJson + "]}]}";
}} // namespace

class TstCatalog : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void productionCatalogIsValid();
    void everyQmlPageOfTheCatalogIsAFileOfTheAppModule();
    void parsesGroupsAndPages();
    void sourceDefaultsToNone();
    void defaultPageIsExplicitAndSurvivesGroupOrder();
    void sidebarModelFlattensAndSkipsEmptyGroups();
    void subPagesStayOutOfTheSidebarAndMarkTheirParent();
    void rejectsInvalidSubPages_data();
    void rejectsInvalidSubPages();
    void rejectsInvalidCatalog_data();
    void rejectsInvalidCatalog();
    void missingFileIsAnError();
    void ptBrCoversEveryUserVisibleString();
};

void TstCatalog::productionCatalogIsValid()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QStringList groups;
    for (const CatalogGroup &g : c.groups()) {
        groups << g.id;
    }
    QCOMPARE(groups, (QStringList{"connectivity", "personal", "system", "privacy"}));
    // Conectividade vem primeiro na barra lateral (docs/configuracoes-paginas.md), mas o app abre onde sempre abriu:
    // a pagina inicial e o campo "defaultPage" do catalogo (Aparencia, decisao do dono pendente), nao a ordem dos grupos.
    QCOMPARE(c.firstPageId(), QStringLiteral("bluetooth"));
    QCOMPARE(c.defaultPageId(), QStringLiteral("appearance"));
    QVERIFY(c.page(c.defaultPageId()));
    // Sistema (CF25, #152): Tela, Som e Notificacoes, nessa ordem, com icone do Breeze e opcoes a confirmar.
    QStringList system;
    for (const CatalogGroup &g : c.groups()) {
        if (g.id == QLatin1String("system")) {
            for (const CatalogPage &p : g.pages) {
                system << p.id;
                QVERIFY2(!p.icon.isEmpty() && !p.description.isEmpty() && !p.keywords.isEmpty(), qPrintable(p.id));
                QVERIFY2(!p.options.isEmpty(), qPrintable(p.id));
                for (const CatalogOption &o : p.options) {
                    if (p.source.type == PageSource::Qml) {
                        // Pagina QML propria (Licencas e marca, CF20; Atualizacoes, CF35): o controle e nosso, entao a opcao nao fica
                        // a confirmar; a ancora (objectName de um botao) e conferida pelos testes de busca de cada pagina.
                        QVERIFY2(!o.toConfirm, qPrintable(p.id + QLatin1Char('/') + o.id));
                    } else {
                        // Controles de KCM do KDE: sem ancora conferida, a opcao leva so a pagina e fica a confirmar.
                        QVERIFY2(o.toConfirm && o.anchor.isEmpty(), qPrintable(p.id + QLatin1Char('/') + o.id));
                    }
                }
            }
        }
    }
    // Luz noturna (R24-5, #152, decisao do dono): subpagina de Tela, fora da barra lateral.
    QCOMPARE(c.page(QStringLiteral("night-light"))->parent, QStringLiteral("display"));
    QCOMPARE(SidebarModel(c).indexOfPage(QStringLiteral("night-light")), SidebarModel(c).indexOfPage(QStringLiteral("display")));
    QCOMPARE(system, (QStringList{"display", "night-light", "sound", "notifications", "power", "battery", "about", "legal", "updates", "update-options"}));
    // Privacidade (CF18, #142): a pagina propria (QML, com o backend "privacy") e o KCM de feedback do KDE, nessa ordem. A pagina
    // propria vem do recurso do app; as opcoes dela apontam para controles que existem (conferido no tst_privacy).
    const CatalogPage *privacy = c.page(QStringLiteral("privacy"));
    QVERIFY(privacy);
    QCOMPARE(privacy->groupId, QStringLiteral("privacy"));
    QCOMPARE(privacy->source.type, PageSource::Qml);
    QVERIFY(privacy->source.value.startsWith(QLatin1String("qrc:/qt/qml/Danos/Settings/ui/pages/")));
    const CatalogPage *feedback = c.page(QStringLiteral("feedback"));
    QVERIFY(feedback);
    QCOMPARE(feedback->groupId, QStringLiteral("privacy"));
    QCOMPARE(feedback->source.type, PageSource::Kcm);
    QCOMPARE(feedback->source.value, QStringLiteral("kcm_feedback"));
    QVERIFY(feedback->needs.isEmpty());
    const CatalogPage *appearance = c.page(QStringLiteral("appearance"));
    QVERIFY(appearance);
    QCOMPARE(appearance->source.type, PageSource::Kcm);
    QCOMPARE(appearance->source.value, QStringLiteral("kcm_danos_appearance"));
    QVERIFY(!appearance->icon.isEmpty());
    // As opcoes da Apariencia apontam para controles que existem na pagina (objectName).
    QCOMPARE(appearance->options.size(), 5);
    QCOMPARE(appearance->options.at(0).anchor, QStringLiteral("lightCard"));
}

// A pagina QML propria e achada pelo endereco qrc: o do catalogo tem de ser o caminho de recurso do arquivo que o
// CMakeLists.txt registra em QML_FILES (qt_add_qml_module mantem o caminho relativo: ui/X.qml vira Danos/Settings/ui/X.qml).
void TstCatalog::everyQmlPageOfTheCatalogIsAFileOfTheAppModule()
{
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    const QString prefix = QStringLiteral("qrc:/qt/qml/Danos/Settings/");
    const QString cmake = QString::fromUtf8(readAll(QStringLiteral(SETTINGS_DIR "/CMakeLists.txt")));
    int checked = 0;
    for (const CatalogPage &p : c.pages()) {
        if (p.source.type != PageSource::Qml) {
            continue;
        }
        QVERIFY2(p.source.value.startsWith(prefix), qPrintable(p.id + QStringLiteral(": ") + p.source.value));
        const QString relative = p.source.value.mid(prefix.size());
        QVERIFY2(QFileInfo::exists(QStringLiteral(SETTINGS_DIR "/") + relative), qPrintable(relative));
        QVERIFY2(cmake.contains(QRegularExpression(QStringLiteral("(?m)^\\s+") + QRegularExpression::escape(relative) + QStringLiteral("\\s*$"))),
                 qPrintable(relative + QStringLiteral(" nao esta em QML_FILES")));
        ++checked;
    }
    QVERIFY2(checked >= 1, "o catalogo de producao tem ao menos a pagina Licencas e marca");
}

void TstCatalog::parsesGroupsAndPages()
{
    QString error;
    const Catalog c = Catalog::fromJson(kTwoGroups, &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QCOMPARE(c.groups().size(), 3);
    const CatalogPage *one = c.page(QStringLiteral("one"));
    QVERIFY(one);
    QCOMPARE(one->groupId, QStringLiteral("a"));
    QCOMPARE(one->groupTitle, QStringLiteral("Group A"));
    QCOMPARE(one->description, QStringLiteral("First"));
    QCOMPARE(one->keywords, (QStringList{"x", "y"}));
    QCOMPARE(one->source.type, PageSource::Kcm);
    QCOMPARE(c.page(QStringLiteral("two"))->source.type, PageSource::Qml);
    QCOMPARE(c.page(QStringLiteral("two"))->source.value, QStringLiteral("qrc:/Two.qml"));
    QVERIFY(!c.page(QStringLiteral("nope")));
}

void TstCatalog::sourceDefaultsToNone()
{
    const Catalog c = Catalog::fromJson(kTwoGroups, nullptr);
    QCOMPARE(c.page(QStringLiteral("three"))->source.type, PageSource::None);
}

// A pagina inicial vem do campo "defaultPage"; sem ele, da primeira pagina. Reordenar ou acrescentar grupos
// antes dela nao muda a escolha (regressao do R14-2: o app passou a abrir no Bluetooth).
void TstCatalog::defaultPageIsExplicitAndSurvivesGroupOrder()
{
    const QByteArray pageB = R"({"id": "b", "title": "B", "pages": [{"id": "beta", "title": "Beta", "icon": "i"}]})";
    const QByteArray pageA = R"({"id": "a", "title": "A", "pages": [{"id": "alpha", "title": "Alpha", "icon": "i"}]})";
    QString error;
    // Sem o campo: a primeira pagina.
    const Catalog implicit = Catalog::fromJson(R"({"version": 1, "groups": [)" + pageA + "," + pageB + "]}", &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QCOMPARE(implicit.defaultPageId(), QStringLiteral("alpha"));
    // Com o campo, em qualquer ordem dos grupos.
    for (const QByteArray &groups : {pageA + "," + pageB, pageB + "," + pageA}) {
        const Catalog c = Catalog::fromJson(R"({"version": 1, "defaultPage": "alpha", "groups": [)" + groups + "]}", &error);
        QVERIFY2(error.isEmpty(), qPrintable(error));
        QCOMPARE(c.defaultPageId(), QStringLiteral("alpha"));
    }
    // Uma subpagina (parent) nao pode ser a pagina inicial: nao esta na barra lateral.
    const Catalog sub = Catalog::fromJson(R"({"version": 1, "defaultPage": "kid", "groups": [{"id": "a", "title": "A", "pages": [
        {"id": "alpha", "title": "Alpha", "icon": "i"}, {"id": "kid", "title": "Kid", "icon": "i", "parent": "alpha"}]}]})", &error);
    QVERIFY(error.contains(QStringLiteral("defaultPage")));
    QVERIFY(sub.groups().isEmpty());
    // Pagina inexistente ou valor que nao e texto: o catalogo e recusado.
    for (const char *bad : {R"("defaultPage": "nope",)", R"("defaultPage": 1,)", R"("defaultPage": "",)"}) {
        const Catalog c = Catalog::fromJson(R"({"version": 1, )" + QByteArray(bad) + R"( "groups": [)" + pageA + "]}", &error);
        QVERIFY2(error.contains(QStringLiteral("defaultPage")), bad);
        QVERIFY(c.groups().isEmpty());
        QVERIFY(c.defaultPageId().isEmpty());
    }
}

void TstCatalog::sidebarModelFlattensAndSkipsEmptyGroups()
{
    const Catalog c = Catalog::fromJson(kTwoGroups, nullptr);
    SidebarModel m(c);
    QCOMPARE(m.rowCount(), 3);
    QCOMPARE(m.index(0).data(SidebarModel::PageIdRole).toString(), QStringLiteral("one"));
    QCOMPARE(m.index(1).data(SidebarModel::GroupTitleRole).toString(), QStringLiteral("Group A"));
    QCOMPARE(m.index(2).data(SidebarModel::GroupTitleRole).toString(), QStringLiteral("Group B"));
    QCOMPARE(m.index(0).data(SidebarModel::IconNameRole).toString(), QStringLiteral("configure"));
    QCOMPARE(m.indexOfPage(QStringLiteral("three")), 2);
    QCOMPARE(m.indexOfPage(QStringLiteral("nope")), -1);
    QVERIFY(!m.index(9).data(SidebarModel::PageIdRole).isValid());
    const QHash<int, QByteArray> roles = m.roleNames();
    QCOMPARE(roles.value(SidebarModel::PageIdRole), QByteArray("pageId"));
}

// Subpagina (R24-5, #152): "parent" tira a pagina da barra lateral e a barra marca o pai quando ela esta aberta.
void TstCatalog::subPagesStayOutOfTheSidebarAndMarkTheirParent()
{
    QString error;
    const Catalog c = Catalog::fromJson(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [
        {"id": "main", "title": "Main", "icon": "i"},
        {"id": "child", "title": "Child", "icon": "i", "parent": "main"},
        {"id": "other", "title": "Other", "icon": "i"}]}]})", &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    QCOMPARE(c.pages().size(), 3); // a busca e o --page ainda a veem
    QCOMPARE(c.page(QStringLiteral("child"))->parent, QStringLiteral("main"));
    SidebarModel m(c);
    QCOMPARE(m.rowCount(), 2);
    QCOMPARE(m.index(1).data(SidebarModel::PageIdRole).toString(), QStringLiteral("other"));
    QCOMPARE(m.indexOfPage(QStringLiteral("child")), 0); // marca o pai
    QCOMPARE(m.indexOfPage(QStringLiteral("other")), 1);
}

void TstCatalog::rejectsInvalidSubPages_data()
{
    QTest::addColumn<QByteArray>("pages");
    const QByteArray main = R"({"id": "main", "title": "Main", "icon": "i"})";
    QTest::newRow("pai inexistente") << QByteArray(R"({"id": "c", "title": "C", "parent": "nope"})");
    QTest::newRow("pai nao e texto") << QByteArray(R"({"id": "c", "title": "C", "parent": 1})");
    QTest::newRow("pai vazio") << QByteArray(R"({"id": "c", "title": "C", "parent": ""})");
    QTest::newRow("pagina e o proprio pai") << QByteArray(R"({"id": "c", "title": "C", "parent": "c"})");
    QTest::newRow("dois niveis") << main + R"(,{"id": "c", "title": "C", "parent": "main"},{"id": "d", "title": "D", "parent": "c"})";
}

void TstCatalog::rejectsInvalidSubPages()
{
    QFETCH(QByteArray, pages);
    QString error;
    const Catalog c = Catalog::fromJson(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [)" + pages + "]}]}", &error);
    QVERIFY(!error.isEmpty());
    QVERIFY(c.groups().isEmpty());
}

void TstCatalog::rejectsInvalidCatalog_data()
{
    QTest::addColumn<QByteArray>("json");
    QTest::addColumn<QString>("expected");
    QTest::newRow("not json") << QByteArray("{") << QStringLiteral("invalid JSON");
    QTest::newRow("version") << QByteArray(R"({"version": 2, "groups": []})") << QStringLiteral("version");
    QTest::newRow("groups not a list") << QByteArray(R"({"version": 1, "groups": {}})") << QStringLiteral("groups");
    QTest::newRow("group without title") << QByteArray(R"({"version": 1, "groups": [{"id": "a"}]})") << QStringLiteral("title");
    QTest::newRow("duplicate group")
        << QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A"}, {"id": "a", "title": "B"}]})")
        << QStringLiteral("duplicate");
    QTest::newRow("duplicate page")
        << QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": [{"id": "p", "title": "P", "icon": "i"}]},)"
                      R"({"id": "b", "title": "B", "pages": [{"id": "p", "title": "P", "icon": "i"}]}]})")
        << QStringLiteral("duplicate");
    QTest::newRow("page without icon") << withPage(R"({"id": "p", "title": "P"})") << QStringLiteral("icon");
    QTest::newRow("bad page id") << withPage(R"({"id": "Bad Id", "title": "P", "icon": "i"})") << QStringLiteral("invalid id");
    QTest::newRow("unknown source") << withPage(R"({"id": "p", "title": "P", "icon": "i", "source": {"type": "shell"}})")
                                    << QStringLiteral("unknown source type");
    QTest::newRow("kcm without id") << withPage(R"({"id": "p", "title": "P", "icon": "i", "source": {"type": "kcm"}})")
                                    << QStringLiteral("\"id\"");
    QTest::newRow("qml without url") << withPage(R"({"id": "p", "title": "P", "icon": "i", "source": {"type": "qml"}})")
                                     << QStringLiteral("\"url\"");
    QTest::newRow("qml from the network")
        << withPage(R"({"id": "p", "title": "P", "icon": "i", "source": {"type": "qml", "url": "https://example.org/P.qml"}})")
        << QStringLiteral("qrc: or file:");
    QTest::newRow("keywords not a list") << withPage(R"({"id": "p", "title": "P", "icon": "i", "keywords": "a"})")
                                         << QStringLiteral("keywords");
    QTest::newRow("keywords with a number") << withPage(R"({"id": "p", "title": "P", "icon": "i", "keywords": [1]})")
                                            << QStringLiteral("keywords");
    QTest::newRow("source not an object") << withPage(R"({"id": "p", "title": "P", "icon": "i", "source": "kcm"})")
                                          << QStringLiteral("source");
    QTest::newRow("page without title") << withPage(R"({"id": "p", "icon": "i"})") << QStringLiteral("title");
    QTest::newRow("empty page id") << withPage(R"({"id": "", "title": "P", "icon": "i"})") << QStringLiteral("\"id\"");
    QTest::newRow("duplicate page in one group")
        << withPage(R"({"id": "p", "title": "P", "icon": "i"}, {"id": "p", "title": "Q", "icon": "i"})")
        << QStringLiteral("duplicate");
    QTest::newRow("pages not a list")
        << QByteArray(R"({"version": 1, "groups": [{"id": "a", "title": "A", "pages": {}}]})") << QStringLiteral("pages");
    QTest::newRow("group is not an object") << QByteArray(R"({"version": 1, "groups": [1]})") << QStringLiteral("group");
}
void TstCatalog::rejectsInvalidCatalog()
{
    QFETCH(QByteArray, json);
    QFETCH(QString, expected);
    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    QVERIFY(error.contains(expected));
    QVERIFY(c.groups().isEmpty());
    QVERIFY(c.firstPageId().isEmpty());
}

void TstCatalog::missingFileIsAnError()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral("/nonexistent/catalog.json"), &error);
    QVERIFY(!error.isEmpty());
    QVERIFY(c.groups().isEmpty());
}

// Todo texto de origem (catalogo, C++ e QML) precisa ter msgid no pt-BR, com traducao.
void TstCatalog::ptBrCoversEveryUserVisibleString()
{
    QSet<QString> needed;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), nullptr);
    for (const CatalogGroup &g : c.groups()) {
        needed << g.title;
        for (const CatalogPage &p : g.pages) {
            needed << p.title << p.description;
            for (const CatalogOption &o : p.options) {
                needed << o.title << o.description;
            }
        }
    }
    // Literal de i18n com ou sem argumentos: i18n("texto") e i18n("texto %1", valor).
    static const QRegularExpression literal(QStringLiteral("\\bi18n\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"\\s*[,)]"));
    // Texto montado por concatenacao com i18n (o tradutor nao ve a frase inteira) e proibido.
    static const QRegularExpression concat(QStringLiteral("i18n\\([^;\\n]*\\)\\s*\\+|\\+\\s*i18n\\("));
    for (const QString &dir : QString(SOURCE_DIRS).split(QLatin1Char('|'))) {
        const auto files = QDir(dir).entryList({QStringLiteral("*.cpp"), QStringLiteral("*.qml")}, QDir::Files);
        for (const QString &name : files) {
            const QString text = QString::fromUtf8(readAll(dir + QLatin1Char('/') + name));
            QVERIFY2(!concat.match(text).hasMatch(), qPrintable(QStringLiteral("concatenacao com i18n em ") + name));
            auto it = literal.globalMatch(text);
            while (it.hasNext()) {
                needed << unescape(it.next().captured(1));
            }
        }
    }
    needed.remove(QString());
    QVERIFY2(needed.size() >= 10, "o teste nao achou os textos de origem");

    QHash<QString, QString> po;
    QString msgid;
    const QString poText = QString::fromUtf8(readAll(QStringLiteral(PO_FILE)));
    QVERIFY(!poText.isEmpty());
    static const QRegularExpression idLine(QStringLiteral("^msgid \"(.*)\"$"));
    static const QRegularExpression strLine(QStringLiteral("^msgstr \"(.*)\"$"));
    for (const QString &line : poText.split(QLatin1Char('\n'))) {
        const auto id = idLine.match(line);
        const auto str = strLine.match(line);
        if (id.hasMatch()) {
            msgid = unescape(id.captured(1));
        } else if (str.hasMatch()) {
            po[msgid] = unescape(str.captured(1));
        }
    }
    for (const QString &text : needed) {
        QVERIFY2(po.contains(text) && !po.value(text).isEmpty(), qPrintable(QStringLiteral("sem traducao pt-BR: ") + text));
    }
    QVERIFY2(needed.contains(QStringLiteral("This page is not available. %1")), "o teste nao achou o texto com placeholder");
    // Todo placeholder (%1, %2...) do texto de origem aparece na traducao, e nenhum a mais.
    static const QRegularExpression placeholder(QStringLiteral("%\\d"));
    for (auto it = po.cbegin(); it != po.cend(); ++it) {
        QStringList from;
        QStringList to;
        for (auto m = placeholder.globalMatch(it.key()); m.hasNext();) {
            from << m.next().captured();
        }
        for (auto m = placeholder.globalMatch(it.value()); m.hasNext();) {
            to << m.next().captured();
        }
        from.sort();
        to.sort();
        QVERIFY2(from == to, qPrintable(QStringLiteral("placeholders diferentes em: ") + it.key()));
    }
}

QTEST_APPLESS_MAIN(TstCatalog)
#include "tst_catalog.moc"
