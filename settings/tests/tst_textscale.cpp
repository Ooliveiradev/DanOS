// SPDX-License-Identifier: MIT
// Pagina Tamanho do texto (RF26-28, CF33, #160): o backend que grava a escala nas fontes do kdeglobals, o contrato de
// pagina QML com backend (catalogo, Shell, ciclo de vida) e a pagina em `offscreen` com Manter/Reverter. Nao carrega
// KCM do KDE. A configuracao do usuario vai para uma pasta de teste (XDG_CONFIG_HOME): nada toca no sistema. A
// "leitura independente" do criterio RF26-28 e a leitura do arquivo kdeglobals por um leitor de INI proprio deste
// teste, sem KConfig nem o backend. O efeito em um Plasma Wayland real (que programas mudam na hora) e [NV]: fica
// no roteiro do dono (docs/roteiro-acessibilidade.md).
#include "catalog.h"
#include "pagebackend.h"
#include "shell.h"
#include "textscalebackend.h"

#include <KLocalizedContext>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFile>
#include <QFont>
#include <QJSValue>
#include <QPointer>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include <memory>
#include <optional>

namespace
{
struct FontRole {
    const char *group;
    const char *key;
    double base;
};

// As fontes que a pagina escala (mesmas do kcm_fonts do Plasma 6.6) e o tamanho a 100%.
const FontRole kRoles[] = {
    {"General", "font", 10},
    {"General", "fixed", 10},
    {"General", "smallestReadableFont", 8},
    {"General", "toolBarFont", 10},
    {"General", "menuFont", 10},
    {"WM", "activeFont", 10},
};

QString readText(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

// Leitura independente: o valor de `key` no grupo `group` do arquivo, ou nada se nao existe. Sem KConfig.
std::optional<QString> iniValue(const QString &file, const QString &group, const QString &key)
{
    QString section;
    for (const QString &raw : readText(file).split(QLatin1Char('\n'))) {
        const QString line = raw.trimmed();
        if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
            section = line.mid(1, line.size() - 2);
        } else if (section == group && line.startsWith(key + QLatin1Char('='))) {
            return line.mid(key.size() + 1);
        }
    }
    return std::nullopt;
}

// Tamanho em pontos (segundo campo do texto da fonte), lido do arquivo; -1 se ausente ou ilegivel.
double fileSize(const QString &file, const FontRole &role)
{
    const auto value = iniValue(file, QString::fromLatin1(role.group), QString::fromLatin1(role.key));
    if (!value) {
        return -1;
    }
    const QStringList fields = value->split(QLatin1Char(','));
    bool ok = false;
    const double size = fields.value(1).toDouble(&ok);
    return ok ? size : -1;
}

// Recebe os sinais D-Bus que os aplicativos escutam.
class Listener : public QObject
{
    Q_OBJECT
public:
    int refreshFonts = 0;
    QStringList configChanged; // caminho de cada ConfigChanged
public Q_SLOTS:
    void onRefreshFonts() { ++refreshFonts; }
    void onConfigChanged(const QDBusMessage &message) { configChanged << message.path(); }
};
} // namespace

class TstTextScale : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    // Contrato de pagina com backend (catalogo, fabrica, Shell).
    void catalogDeclaresTheTextSizePageWithItsBackend();
    void catalogRejectsBadBackends_data();
    void catalogRejectsBadBackends();
    void everyKnownBackendHasAFactory();
    void shellCreatesAndDestroysTheBackendWithThePage();

    // Backend.
    void valuesAreTheOwnersDecision();
    void withoutSettingsTheScaleIs100();
    void readsTheScaleFromTheFile();
    void fontsSetOneByOneReadAsNoScale();
    void customSizesAreTheBaseAndComeBackExactly();
    void applyingTheSameScaleTwiceDoesNotCompound();
    void aFontChangedAfterTheScaleBecomesTheNewBase();
    void roundingIsToHalfPointsAndStable();
    void fontsInPixelsAreLeftAlone();
    void revertAlsoRestoresTheSavedBase();
    void apply125WritesEveryFontAndTheFileAgrees();
    void applyKeepsFamilyAndOtherFields();
    void taskbarFontIsScaledOnlyWhenPresent();
    void invalidPercentsAreRefusedWithoutWriting_data();
    void invalidPercentsAreRefusedWithoutWriting();
    void applyingTheCurrentScaleDoesNothing();
    void lockedFontsAreRefused();
    void keepConfirmsTheNewScale();
    void revertRestoresTheFileAsItWas();
    void noChoiceRevertsAfterTheCountdown();
    void closingWithoutChoiceReverts();
    void secondApplyRestartsTheCountdownAndKeepsTheOriginalPoint();
    void applicationsAreNotified();

    // Pagina QML na janela real (offscreen).
    void pageShowsSliderPreviewAndApply();
    void applyOpensKeepRevertAndKeepStaysWritten();
    void revertButtonRestoresTheScale();
    void leavingThePageOrClosingTheWindowReverts();
    void customSizesShowTheNoticeAndPreviewTheUserFont();
    void searchFocusesTheSlider();
    void ctrlFFromTheSliderFocusesTheSearchBox();
    void ctrlFLeavesTheKeepRevertDialogAlone();
    void keyboardMovesTheSliderAndNamesAreSet();
    void dialogIsTheSameAsTheAppearanceOne();
    void savesScreenshots();

private:
    QString kdeglobals() const { return m_dir->filePath(QStringLiteral("config/kdeglobals")); }
    // Onde o backend guarda a base de cada fonte (o que torna a escala reversivel sem perda).
    QString stateFile() const { return m_dir->filePath(QStringLiteral("config/danos-settings-textscalerc")); }
    void writeGlobals(const QString &text);
    QQuickWindow *loadWindow();
    QObject *page() const { return m_win ? m_win->property("qmlPage").value<QObject *>() : nullptr; }
    TextScaleBackend *backend() const { return m_shell ? qobject_cast<TextScaleBackend *>(m_shell->backend()) : nullptr; }

    std::unique_ptr<QTemporaryDir> m_dir;
    Catalog m_catalog;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<Shell> m_shell;
    QQuickWindow *m_win = nullptr;
};

void TstTextScale::initTestCase()
{
    // O KConfig guarda o caminho do kdeglobals global na primeira vez que o usa: o ambiente vale para o processo todo.
    m_dir = std::make_unique<QTemporaryDir>();
    QVERIFY(m_dir->isValid());
    QVERIFY(QDir().mkpath(m_dir->filePath(QStringLiteral("config"))));
    QVERIFY(QDir().mkpath(m_dir->filePath(QStringLiteral("etc"))));
    qputenv("XDG_CONFIG_HOME", m_dir->filePath(QStringLiteral("config")).toLocal8Bit());
    qputenv("XDG_CONFIG_DIRS", m_dir->filePath(QStringLiteral("etc")).toLocal8Bit());
}

void TstTextScale::init()
{
    QFile::remove(kdeglobals());
    QFile::remove(stateFile());
}

void TstTextScale::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_win = nullptr;
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
}

void TstTextScale::writeGlobals(const QString &text)
{
    QFile f(kdeglobals());
    QVERIFY(f.open(QIODevice::WriteOnly | QIODevice::Truncate));
    f.write(text.toUtf8());
}

// ---- contrato de pagina com backend ----

void TstTextScale::catalogDeclaresTheTextSizePageWithItsBackend()
{
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    const CatalogPage *page = c.page(QStringLiteral("text-size"));
    QVERIFY(page);
    QCOMPARE(page->groupId, QStringLiteral("personal"));
    QCOMPARE(page->source.type, PageSource::Qml);
    QCOMPARE(page->source.backend, QStringLiteral("text-scale"));
    QVERIFY(page->source.value.startsWith(QLatin1String("qrc:/")));
    QVERIFY(Catalog::knownBackends().contains(page->source.backend));
    // As ancoras da busca existem na pagina (objectName), e nenhuma opcao esta "a confirmar".
    const QString qml = readText(QStringLiteral(UI_DIR "/TextSizePage.qml"));
    QVERIFY(!qml.isEmpty());
    QVERIFY(!page->options.isEmpty());
    for (const CatalogOption &o : page->options) {
        QVERIFY2(!o.anchor.isEmpty() && !o.toConfirm, qPrintable(o.id));
        QVERIFY2(qml.contains(QStringLiteral("objectName: \"%1\"").arg(o.anchor)), qPrintable(o.anchor));
    }
    // O arquivo da pagina esta na lista de QML do modulo (o qrc do catalogo aponta para ele).
    QVERIFY(readText(QStringLiteral(UI_DIR "/../CMakeLists.txt")).contains(QStringLiteral("ui/TextSizePage.qml")));
    // Fora a pagina de Atualizacoes (CF35, backend "updates", testado em tst_updates) e a de Privacidade (CF18, backend
    // "privacy", testado em tst_privacy), nenhuma outra pagina do catalogo de producao tem backend.
    for (const CatalogPage &p : c.pages()) {
        if (p.id != page->id && p.id != QLatin1String("updates") && p.id != QLatin1String("privacy")) {
            QVERIFY2(p.source.backend.isEmpty(), qPrintable(p.id));
        }
    }
}

void TstTextScale::catalogRejectsBadBackends_data()
{
    QTest::addColumn<QByteArray>("source");
    QTest::newRow("unknown name") << QByteArray(R"({"type": "qml", "url": "qrc:/x.qml", "backend": "nope"})");
    QTest::newRow("not text") << QByteArray(R"({"type": "qml", "url": "qrc:/x.qml", "backend": 3})");
    QTest::newRow("wrong case") << QByteArray(R"({"type": "qml", "url": "qrc:/x.qml", "backend": "Text-Scale"})");
    QTest::newRow("on a kcm page") << QByteArray(R"({"type": "kcm", "id": "kcm_x", "backend": "text-scale"})");
}

void TstTextScale::catalogRejectsBadBackends()
{
    QFETCH(QByteArray, source);
    const QByteArray json = R"({"version": 1, "groups": [{"id": "g", "title": "G", "pages": [{"id": "p", "title": "P", "icon": "i", "source": )" + source
        + R"(}]}]})";
    QString error;
    const Catalog c = Catalog::fromJson(json, &error);
    QVERIFY(!error.isEmpty());
    QVERIFY2(error.contains(QStringLiteral("backend")), qPrintable(error));
    QVERIFY(c.groups().isEmpty());
}

void TstTextScale::everyKnownBackendHasAFactory()
{
    QVERIFY(!Catalog::knownBackends().isEmpty());
    for (const QString &name : Catalog::knownBackends()) {
        std::unique_ptr<QObject> object(PageBackends::create(name, nullptr));
        QVERIFY2(object, qPrintable(name));
    }
    QVERIFY(!PageBackends::create(QStringLiteral("nope"), nullptr));
}

// Mesmo ciclo de vida do modulo do ModuleHost: nasce ao abrir a pagina, morre ao trocar de pagina e no shutdown.
void TstTextScale::shellCreatesAndDestroysTheBackendWithThePage()
{
    QQmlEngine engine;
    QString error;
    const Catalog c = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    Shell shell(c, error, &engine, QDir::temp().filePath(QStringLiteral("danos-textscale-recentes.json")));
    QVERIFY(!shell.backend());
    QVERIFY(shell.openPage(QStringLiteral("text-size")));
    QPointer<QObject> first = shell.backend();
    QVERIFY(first);
    QVERIFY(qobject_cast<TextScaleBackend *>(first));
    QCOMPARE(shell.pageKind(), QStringLiteral("qml"));
    // Reabrir a mesma pagina cria um backend novo e destroi o antigo.
    QVERIFY(shell.openPage(QStringLiteral("text-size")));
    QVERIFY(shell.backend());
    QVERIFY(first.isNull());
    // Trocar de pagina destroi o backend (pagina sem backend nao tem nenhum).
    QPointer<QObject> second = shell.backend();
    QVERIFY(shell.openPage(QStringLiteral("appearance")));
    QVERIFY(!shell.backend());
    QVERIFY(second.isNull());
    QVERIFY(shell.openPage(QStringLiteral("text-size")));
    QPointer<QObject> third = shell.backend();
    QVERIFY(third);
    shell.shutdown();
    QVERIFY(!shell.backend());
    QVERIFY(third.isNull());
}

// ---- backend ----

void TstTextScale::valuesAreTheOwnersDecision()
{
    TextScaleBackend b;
    QCOMPARE(b.minPercent(), 100);
    QCOMPARE(b.maxPercent(), 225);
    QCOMPARE(b.stepPercent(), 25);
    QCOMPARE(TextScaleBackend::kKeepSeconds, 10);
    for (int percent : {100, 125, 150, 175, 200, 225}) {
        QVERIFY2(TextScaleBackend::isValidPercent(percent), qPrintable(QString::number(percent)));
    }
}

void TstTextScale::withoutSettingsTheScaleIs100()
{
    TextScaleBackend b;
    QCOMPARE(b.percent(), 100);
    QVERIFY(!b.keepActive());
    QVERIFY(b.errorText().isEmpty());
}

void TstTextScale::readsTheScaleFromTheFile()
{
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,12.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\nfixed=Hack,12.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"
                                "smallestReadableFont=Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\ntoolBarFont=Noto Sans,12.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"
                                "menuFont=Noto Sans,12.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n\n[WM]\nactiveFont=Noto Sans,12.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    TextScaleBackend b;
    QCOMPARE(b.percent(), 125);
}

void TstTextScale::fontsSetOneByOneReadAsNoScale()
{
    // A fonte geral em 11 pt, as outras no padrao: nao e uma escala unica sobre os padroes.
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    TextScaleBackend b;
    QCOMPARE(b.percent(), 0);
    QCOMPARE(b.basePointSize(), 11.0); // a previa parte da fonte do usuario
    // O tamanho que o usuario escolheu e o 100%: 150% de 11 pt e 16,5 pt; as outras fontes, que estavam no padrao,
    // seguem o padrao delas (nada do que o usuario ajustou e trocado pelo padrao do Plasma).
    QVERIFY(b.apply(150));
    QCOMPARE(b.percent(), 150);
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 16.5);
    for (int i = 1; i < int(sizeof(kRoles) / sizeof(kRoles[0])); ++i) {
        QCOMPARE(fileSize(kdeglobals(), kRoles[i]), kRoles[i].base * 1.5);
    }
}

// Fontes que o usuario ajustou no systemsettings sao a base: voltar a 100% devolve cada uma ao tamanho dele, e as que
// ele nunca mexeu ao padrao, e o que nao e fonte fica como estava.
void TstTextScale::customSizesAreTheBaseAndComeBackExactly()
{
    writeGlobals(QStringLiteral("[General]\nfont=Fira Sans,11,-1,5,700,1,0,0,0,0,0,0,0,0,0,1\nmenuFont=Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"
                                "smallestReadableFont=Noto Sans,9.5,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\nunrelated=keep me\n"));
    {
        TextScaleBackend b;
        QCOMPARE(b.percent(), 0);
        QVERIFY(b.apply(200));
        b.keep();
        QCOMPARE(b.percent(), 200);
        QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), QStringLiteral("Fira Sans,22,-1,5,700,1,0,0,0,0,0,0,0,0,0,1"));
        QCOMPARE(fileSize(kdeglobals(), kRoles[2]), 19.0);
        QCOMPARE(fileSize(kdeglobals(), kRoles[4]), 18.0);
        QCOMPARE(fileSize(kdeglobals(), kRoles[3]), 20.0); // toolBarFont, que estava no padrao
    }
    // O app aberto de novo (outro backend) ainda sabe a escala e a base.
    TextScaleBackend again;
    QCOMPARE(again.percent(), 200);
    QCOMPARE(again.basePointSize(), 11.0);
    QVERIFY(again.apply(100));
    again.keep();
    QCOMPARE(again.percent(), 100);
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), QStringLiteral("Fira Sans,11,-1,5,700,1,0,0,0,0,0,0,0,0,0,1"));
    QCOMPARE(fileSize(kdeglobals(), kRoles[2]), 9.5);
    QCOMPARE(fileSize(kdeglobals(), kRoles[4]), 9.0);
    QCOMPARE(fileSize(kdeglobals(), kRoles[3]), 10.0);
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("unrelated")).value(), QStringLiteral("keep me"));
}

// 125% duas vezes, ou 125% e depois 150%, partem sempre da base: nunca 156% nem 187,5%.
void TstTextScale::applyingTheSameScaleTwiceDoesNotCompound()
{
    TextScaleBackend b;
    QVERIFY(b.apply(125));
    b.keep();
    QVERIFY(b.apply(125)); // ja esta assim: nada a fazer
    QVERIFY(!b.keepActive());
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 12.5);
    TextScaleBackend other; // outra sessao do app
    QVERIFY(other.apply(125));
    QVERIFY(!other.keepActive());
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 12.5);
    QVERIFY(other.apply(150));
    other.keep();
    for (const FontRole &role : kRoles) {
        QCOMPARE(fileSize(kdeglobals(), role), role.base * 1.5);
    }
    QVERIFY(other.apply(100));
    other.keep();
    for (const FontRole &role : kRoles) {
        QCOMPARE(fileSize(kdeglobals(), role), role.base);
    }
    QCOMPARE(other.percent(), 100);
}

// Se o usuario muda uma fonte fora da pagina (systemsettings) depois de escalar, o que esta na tela passa a ser o 100%.
void TstTextScale::aFontChangedAfterTheScaleBecomesTheNewBase()
{
    {
        TextScaleBackend b;
        QVERIFY(b.apply(150));
        b.keep();
    }
    // O systemsettings grava a fonte geral em 14 pt; as outras ficam como a pagina deixou (15 pt).
    writeGlobals(readText(kdeglobals()).replace(QStringLiteral("font=Noto Sans,15,"), QStringLiteral("font=Noto Sans,14,")));
    TextScaleBackend b;
    QCOMPARE(b.percent(), 0);
    QCOMPARE(b.basePointSize(), 14.0);
    QVERIFY(b.apply(100)); // adota os tamanhos de agora como 100%: nada muda na tela, nao ha o que manter
    QVERIFY(!b.keepActive());
    QCOMPARE(b.percent(), 100);
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 14.0);
    QCOMPARE(fileSize(kdeglobals(), kRoles[1]), 15.0);
    QVERIFY(b.apply(200));
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 28.0);
    QCOMPARE(fileSize(kdeglobals(), kRoles[1]), 30.0);
}

// Sempre ao meio ponto (para cima no empate), calculado da base: o mesmo valor em qualquer ordem de escalas.
void TstTextScale::roundingIsToHalfPointsAndStable()
{
    QCOMPARE(TextScaleBackend::scaledSize(9, 100), 9.0);
    QCOMPARE(TextScaleBackend::scaledSize(9, 125), 11.5); // 11,25
    QCOMPARE(TextScaleBackend::scaledSize(9, 175), 16.0); // 15,75
    QCOMPARE(TextScaleBackend::scaledSize(9.3, 100), 9.3); // 100% e a base exata
    QCOMPARE(TextScaleBackend::scaledSize(10, 225), 22.5);
    QCOMPARE(TextScaleBackend::scaledSize(8, 125), 10.0);
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    TextScaleBackend b;
    QCOMPARE(b.previewPointSize(125), 11.5); // a previa e o Aplicar fazem a mesma conta
    QVERIFY(b.apply(125));
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 11.5);
    QVERIFY(b.apply(175));
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 16.0);
    QVERIFY(b.apply(125));
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 11.5); // de volta, o mesmo valor de antes
    QVERIFY(b.apply(100));
    b.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 9.0);
}

// Fonte definida em pixels nao tem tamanho em pontos para escalar: fica como o usuario a deixou.
void TstTextScale::fontsInPixelsAreLeftAlone()
{
    const QString pixels = QStringLiteral("Noto Sans,-1,16,5,400,0,0,0,0,0,0,0,0,0,0,1");
    writeGlobals(QStringLiteral("[General]\nmenuFont=") + pixels + QStringLiteral("\n"));
    TextScaleBackend b;
    QVERIFY(b.apply(150));
    b.keep();
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("menuFont")).value(), pixels);
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    QVERIFY(b.apply(100));
    b.keep();
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("menuFont")).value(), pixels);
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 10.0);
}

// Reverter volta tambem a base guardada: depois dele, a escala parte do que o usuario tinha antes.
void TstTextScale::revertAlsoRestoresTheSavedBase()
{
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,12,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    const QString original = iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value();
    {
        TextScaleBackend b;
        QVERIFY(b.apply(150));
        QVERIFY(b.keepActive());
        QVERIFY(iniValue(stateFile(), QStringLiteral("State"), QStringLiteral("percent")).has_value());
        b.revert();
        QCOMPARE(b.percent(), 0);
        QVERIFY(!iniValue(stateFile(), QStringLiteral("State"), QStringLiteral("percent")).has_value());
    }
    // O arquivo ficou como era (a fonte do usuario igual, as que nao existiam sem a chave), e uma nova escala parte dos
    // 12 pt do usuario, nao de 18.
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), original);
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("fixed")).has_value());
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("WM"), QStringLiteral("activeFont")).has_value());
    TextScaleBackend again;
    QCOMPARE(again.basePointSize(), 12.0);
    QVERIFY(again.apply(125));
    again.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    // Reverter no meio de uma sequencia (125 e depois 175) volta ao ponto de antes da primeira.
    QVERIFY(again.apply(175));
    QVERIFY(again.apply(200));
    again.revert();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    QCOMPARE(again.percent(), 125);
    QVERIFY(again.apply(100));
    again.keep();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 12.0);
}

// Criterio RF26-28: 125% grava a escala em todas as fontes, e a leitura independente do arquivo mostra o mesmo valor.
void TstTextScale::apply125WritesEveryFontAndTheFileAgrees()
{
    TextScaleBackend b;
    QVERIFY(b.apply(125));
    QVERIFY(b.errorText().isEmpty());
    QCOMPARE(b.percent(), 125);
    QVERIFY(b.keepActive());
    // Leitura independente: o arquivo do usuario, linha a linha, sem KConfig nem o backend.
    for (const FontRole &role : kRoles) {
        QCOMPARE(fileSize(kdeglobals(), role), role.base * 1.25);
    }
    // E a porcentagem que esses tamanhos dao, calculada aqui, e a mesma para todas as fontes.
    for (const FontRole &role : kRoles) {
        QCOMPARE(int(qRound(fileSize(kdeglobals(), role) / role.base * 100)), 125);
    }
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value().split(QLatin1Char(',')).value(0), QStringLiteral("Noto Sans"));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("fixed")).value().split(QLatin1Char(',')).value(0), QStringLiteral("Hack"));
    // Um backend novo (como o app aberto de novo) le o mesmo valor.
    b.keep();
    TextScaleBackend again;
    QCOMPARE(again.percent(), 125);
}

void TstTextScale::applyKeepsFamilyAndOtherFields()
{
    writeGlobals(QStringLiteral("[General]\nfont=Fira Sans,10,-1,5,700,1,0,0,0,0,0,0,0,0,0,1\nunrelated=keep me\n\n[Other]\nx=1\n"));
    TextScaleBackend b;
    QVERIFY(b.apply(150));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), QStringLiteral("Fira Sans,15,-1,5,700,1,0,0,0,0,0,0,0,0,0,1"));
    // O que nao e fonte fica como estava.
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("unrelated")).value(), QStringLiteral("keep me"));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("Other"), QStringLiteral("x")).value(), QStringLiteral("1"));
}

// `taskbarFont` so e escalada se o tema a define; sem ela, nao e criada (e some de novo ao reverter).
void TstTextScale::taskbarFontIsScaledOnlyWhenPresent()
{
    {
        TextScaleBackend b;
        QVERIFY(b.apply(150));
        QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("taskbarFont")).has_value());
        b.revert();
    }
    writeGlobals(QStringLiteral("[General]\ntaskbarFont=Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    TextScaleBackend b;
    QCOMPARE(b.percent(), 100);
    QVERIFY(b.apply(200));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("taskbarFont")).value(), QStringLiteral("Noto Sans,20,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"));
}

void TstTextScale::invalidPercentsAreRefusedWithoutWriting_data()
{
    QTest::addColumn<int>("percent");
    for (int p : {-25, 0, 99, 110, 126, 224, 226, 250, 300}) {
        QTest::newRow(qPrintable(QString::number(p))) << p;
    }
}

void TstTextScale::invalidPercentsAreRefusedWithoutWriting()
{
    QFETCH(int, percent);
    TextScaleBackend b;
    QVERIFY(!b.apply(percent));
    QVERIFY(!b.errorText().isEmpty());
    QVERIFY(!b.keepActive());
    QCOMPARE(b.percent(), 100);
    QVERIFY(!QFile::exists(kdeglobals()));
}

void TstTextScale::applyingTheCurrentScaleDoesNothing()
{
    TextScaleBackend b;
    QVERIFY(b.apply(100));
    QVERIFY(!b.keepActive());
    QVERIFY(!QFile::exists(kdeglobals()));
}

// Fonte travada pelo administrador (`chave[$i]`): o app nao grava nada e diz por que.
void TstTextScale::lockedFontsAreRefused()
{
    const QString original = QStringLiteral("[General]\nfont[$i]=Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n");
    writeGlobals(original);
    TextScaleBackend b;
    QVERIFY(!b.apply(150));
    QVERIFY(!b.errorText().isEmpty());
    QVERIFY(!b.keepActive());
    QCOMPARE(readText(kdeglobals()), original);
}

void TstTextScale::keepConfirmsTheNewScale()
{
    TextScaleBackend b;
    QVERIFY(b.apply(150));
    QVERIFY(b.keepActive());
    QCOMPARE(b.secondsLeft(), 10);
    b.keep();
    QVERIFY(!b.keepActive());
    QCOMPARE(b.percent(), 150);
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    // Reverter depois de Manter nao faz nada: a escolha foi feita.
    b.revert();
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
}

// Reverter devolve o arquivo ao que ele tinha: fontes que existiam voltam ao valor, as que nao existiam somem.
void TstTextScale::revertRestoresTheFileAsItWas()
{
    const QString original = QStringLiteral("[General]\nfont=Fira Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\nmenuFont=Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"
                                            "other=1\n");
    writeGlobals(original);
    TextScaleBackend b;
    QCOMPARE(b.percent(), 0);
    QVERIFY(b.apply(200));
    QCOMPARE(fileSize(kdeglobals(), kRoles[1]), 20.0); // fixed, que nao existia, foi criada
    QVERIFY(b.keepActive());
    b.revert();
    QVERIFY(!b.keepActive());
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), QStringLiteral("Fira Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("menuFont")).value(), QStringLiteral("Noto Sans,9,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"));
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("other")).value(), QStringLiteral("1"));
    for (const char *key : {"fixed", "smallestReadableFont", "toolBarFont"}) {
        QVERIFY2(!iniValue(kdeglobals(), QStringLiteral("General"), QString::fromLatin1(key)).has_value(), key);
    }
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("WM"), QStringLiteral("activeFont")).has_value());
    QCOMPARE(b.percent(), 0);
}

// Sem escolha ate o fim da contagem, reverte sozinho (decisao do dono: 10 s; aqui 2 s para o teste ser rapido).
void TstTextScale::noChoiceRevertsAfterTheCountdown()
{
    TextScaleBackend b;
    b.setKeepSeconds(2);
    QVERIFY(b.apply(175));
    QVERIFY(b.keepActive());
    QCOMPARE(b.secondsLeft(), 2);
    QCOMPARE(b.percent(), 175);
    QTRY_COMPARE_WITH_TIMEOUT(b.secondsLeft(), 1, 3000);
    QTRY_VERIFY_WITH_TIMEOUT(!b.keepActive(), 5000);
    QCOMPARE(b.percent(), 100);
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).has_value());
}

// Fechar a pagina (destruir o backend) sem Manter nem Reverter tambem reverte.
void TstTextScale::closingWithoutChoiceReverts()
{
    {
        TextScaleBackend b;
        QVERIFY(b.apply(150));
        QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    }
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).has_value());
    // Depois de Manter, destruir o backend nao desfaz nada.
    {
        TextScaleBackend b;
        QVERIFY(b.apply(125));
        b.keep();
    }
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 12.5);
}

void TstTextScale::secondApplyRestartsTheCountdownAndKeepsTheOriginalPoint()
{
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    TextScaleBackend b;
    b.setKeepSeconds(3);
    QVERIFY(b.apply(125));
    QTRY_COMPARE_WITH_TIMEOUT(b.secondsLeft(), 2, 3000);
    QVERIFY(b.apply(150));
    QCOMPARE(b.secondsLeft(), 3); // a contagem recomecou
    QVERIFY(b.keepActive());
    b.revert();
    // Volta ao estado de antes da PRIMEIRA mudanca: so a fonte geral existia, em 10 pt.
    QCOMPARE(iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).value(), QStringLiteral("Noto Sans,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"));
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("fixed")).has_value());
}

// Os aplicativos sao avisados: o sinal refreshFonts do plasma-integration (o mesmo do kcm_fonts) e o ConfigChanged do
// kdeglobals (KConfig::Notify). Precisa do barramento de sessao (o CI roda dentro do dbus-run-session).
void TstTextScale::applicationsAreNotified()
{
    if (!QDBusConnection::sessionBus().isConnected()) {
        QSKIP("sem barramento de sessao");
    }
    QDBusConnection listenerBus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, QStringLiteral("textscale-listener"));
    QVERIFY(listenerBus.isConnected());
    Listener listener;
    QVERIFY(listenerBus.connect(QString(), QStringLiteral("/KDEPlatformTheme"), QStringLiteral("org.kde.KDEPlatformTheme"), QStringLiteral("refreshFonts"),
                                &listener, SLOT(onRefreshFonts())));
    QVERIFY(listenerBus.connect(QString(), QStringLiteral("/kdeglobals"), QStringLiteral("org.kde.kconfig.notify"), QStringLiteral("ConfigChanged"),
                                &listener, SLOT(onConfigChanged(QDBusMessage))));
    {
        TextScaleBackend b;
        QVERIFY(b.apply(150));
        QTRY_VERIFY_WITH_TIMEOUT(listener.refreshFonts >= 1, 5000);
        QTRY_VERIFY_WITH_TIMEOUT(!listener.configChanged.isEmpty(), 5000);
        QCOMPARE(listener.configChanged.first(), QStringLiteral("/kdeglobals"));
        // Reverter avisa de novo (os programas voltam ao tamanho anterior).
        const int before = listener.refreshFonts;
        b.revert();
        QTRY_VERIFY_WITH_TIMEOUT(listener.refreshFonts > before, 5000);
    }
    QDBusConnection::disconnectFromBus(QStringLiteral("textscale-listener"));
}

// ---- pagina na janela ----

QQuickWindow *TstTextScale::loadWindow()
{
    // O catalogo de producao, com a URL qrc da pagina trocada pelo arquivo da arvore de fontes (o teste nao embute o
    // modulo QML do app).
    QByteArray json = readText(QStringLiteral(CATALOG_FILE)).toUtf8();
    const QString prefix = QUrl::fromLocalFile(QDir::cleanPath(QStringLiteral(UI_DIR)) + QLatin1Char('/')).toString();
    json.replace("qrc:/qt/qml/Danos/Settings/ui/", prefix.toUtf8());
    QString error;
    m_catalog = Catalog::fromJson(json, &error);
    if (!error.isEmpty()) {
        qWarning() << error;
        return nullptr;
    }
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setInitialPageId(QStringLiteral("text-size"));
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    if (m_engine->rootObjects().isEmpty()) {
        return nullptr;
    }
    m_win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    if (m_win && !QTest::qWaitForWindowExposed(m_win)) {
        return nullptr;
    }
    return m_win;
}

void TstTextScale::pageShowsSliderPreviewAndApply()
{
    QVERIFY(loadWindow());
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(m_win->property("shownKind").toString(), QStringLiteral("qml"));
    QVERIFY(backend());
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    auto *label = p->findChild<QQuickItem *>(QStringLiteral("percentLabel"));
    auto *preview = p->findChild<QQuickItem *>(QStringLiteral("previewText"));
    auto *apply = p->findChild<QQuickItem *>(QStringLiteral("applyButton"));
    QVERIFY(slider && label && preview && apply);
    // Barra: 100 a 225 em passos de 25 (decisao do dono), aberta no valor gravado (100, sem arquivo).
    QCOMPARE(slider->property("from").toInt(), 100);
    QCOMPARE(slider->property("to").toInt(), 225);
    QCOMPARE(slider->property("stepSize").toInt(), 25);
    QCOMPARE(slider->property("value").toInt(), 100);
    QCOMPARE(label->property("text").toString(), QStringLiteral("100%"));
    QVERIFY(!apply->isEnabled()); // nada mudou
    QVERIFY(!p->property("mixedSizes").toBool());
    // Mover a barra muda o numero e a previa, mas nao grava nada nem liga o Aplicar sem diferenca.
    QVERIFY(slider->setProperty("value", 125));
    QTRY_COMPARE(label->property("text").toString(), QStringLiteral("125%"));
    QTRY_VERIFY(qAbs(preview->property("font").value<QFont>().pointSizeF() - 12.5) < 0.01);
    QTRY_VERIFY(apply->isEnabled());
    QVERIFY(!QFile::exists(kdeglobals()));
    QVERIFY(!backend()->keepActive());
    QVERIFY(slider->setProperty("value", 225));
    QTRY_VERIFY(qAbs(preview->property("font").value<QFont>().pointSizeF() - 22.5) < 0.01);
    QVERIFY(slider->setProperty("value", 100));
    QTRY_VERIFY(!apply->isEnabled());
}

void TstTextScale::applyOpensKeepRevertAndKeepStaysWritten()
{
    QVERIFY(loadWindow());
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    auto *apply = p->findChild<QQuickItem *>(QStringLiteral("applyButton"));
    QObject *dialog = p->findChild<QObject *>(QStringLiteral("keepRevertDialog"));
    QVERIFY(slider && apply && dialog);
    QVERIFY(!dialog->property("visible").toBool());
    QVERIFY(slider->setProperty("value", 125));
    QTRY_VERIFY(apply->isEnabled());
    QVERIFY(QMetaObject::invokeMethod(apply, "click"));
    QCOMPARE(backend()->percent(), 125);
    QVERIFY(backend()->keepActive());
    QTRY_VERIFY(dialog->property("visible").toBool());
    QVERIFY2(dialog->property("countdownText").toString().contains(QStringLiteral("10")), qPrintable(dialog->property("countdownText").toString()));
    for (const FontRole &role : kRoles) {
        QCOMPARE(fileSize(kdeglobals(), role), role.base * 1.25);
    }
    // Manter: o dialogo fecha e o valor fica.
    auto *keepButton = dialog->findChild<QQuickItem *>(QStringLiteral("keepButton"));
    QVERIFY(keepButton);
    QVERIFY(QMetaObject::invokeMethod(keepButton, "click"));
    QTRY_VERIFY(!backend()->keepActive());
    QTRY_VERIFY(!dialog->property("visible").toBool());
    QCOMPARE(backend()->percent(), 125);
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 12.5);
    QVERIFY(!apply->isEnabled()); // a barra e o valor gravado coincidem
}

void TstTextScale::revertButtonRestoresTheScale()
{
    QVERIFY(loadWindow());
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    auto *apply = p->findChild<QQuickItem *>(QStringLiteral("applyButton"));
    QObject *dialog = p->findChild<QObject *>(QStringLiteral("keepRevertDialog"));
    QVERIFY(slider && apply && dialog);
    QVERIFY(slider->setProperty("value", 175));
    QTRY_VERIFY(apply->isEnabled());
    QVERIFY(QMetaObject::invokeMethod(apply, "click"));
    QTRY_VERIFY(dialog->property("visible").toBool());
    auto *revertButton = dialog->findChild<QQuickItem *>(QStringLiteral("revertButton"));
    QVERIFY(revertButton);
    QVERIFY(QMetaObject::invokeMethod(revertButton, "click"));
    QTRY_VERIFY(!backend()->keepActive());
    QTRY_VERIFY(!dialog->property("visible").toBool());
    QCOMPARE(backend()->percent(), 100);
    // A barra volta ao valor gravado e o arquivo tambem.
    QTRY_COMPARE(slider->property("value").toInt(), 100);
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).has_value());
}

// Trocar de pagina e fechar a janela, com a contagem aberta, revertem (decisao do dono).
void TstTextScale::leavingThePageOrClosingTheWindowReverts()
{
    QVERIFY(loadWindow());
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QObject *dialog = p->findChild<QObject *>(QStringLiteral("keepRevertDialog"));
    QVERIFY(slider && dialog);
    QVERIFY(slider->setProperty("value", 150));
    QVERIFY(QMetaObject::invokeMethod(p->findChild<QQuickItem *>(QStringLiteral("applyButton")), "click"));
    QTRY_VERIFY(dialog->property("visible").toBool());
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 15.0);
    QPointer<QObject> old = backend();
    QVERIFY(m_shell->openPage(QStringLiteral("appearance")));
    QVERIFY(old.isNull());
    QVERIFY(!backend());
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).has_value());

    // Volta a pagina, aplica e fecha a janela (shutdown, como o main() ao sair).
    QVERIFY(m_shell->openPage(QStringLiteral("text-size")));
    QTRY_VERIFY(page());
    QVERIFY(backend()->apply(200));
    QCOMPARE(fileSize(kdeglobals(), kRoles[0]), 20.0);
    m_shell->shutdown();
    QVERIFY(!iniValue(kdeglobals(), QStringLiteral("General"), QStringLiteral("font")).has_value());
}

// Fontes ajustadas uma a uma fora da pagina: aviso visivel, barra em 100%, previa na fonte do usuario (11 pt) e o
// primeiro Aplicar a 100% so adota esses tamanhos (nao grava fonte nenhuma nem abre Manter/Reverter).
void TstTextScale::customSizesShowTheNoticeAndPreviewTheUserFont()
{
    writeGlobals(QStringLiteral("[General]\nfont=Noto Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n"));
    const QString before = readText(kdeglobals());
    QVERIFY(loadWindow());
    QObject *p = page();
    QVERIFY(p);
    auto *notice = p->findChild<QQuickItem *>(QStringLiteral("mixedSizesMessage"));
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    auto *preview = p->findChild<QQuickItem *>(QStringLiteral("previewText"));
    auto *apply = p->findChild<QQuickItem *>(QStringLiteral("applyButton"));
    QVERIFY(notice && slider && preview && apply);
    QVERIFY(p->property("mixedSizes").toBool());
    QVERIFY(notice->isVisible());
    QCOMPARE(slider->property("value").toInt(), 100);
    QTRY_VERIFY(qAbs(preview->property("font").value<QFont>().pointSizeF() - 11.0) < 0.01);
    QVERIFY(slider->setProperty("value", 150));
    QTRY_VERIFY(qAbs(preview->property("font").value<QFont>().pointSizeF() - 16.5) < 0.01);
    QVERIFY(slider->setProperty("value", 100));
    QTRY_VERIFY(apply->isEnabled()); // 0 (tamanhos soltos) e diferente de 100
    QVERIFY(QMetaObject::invokeMethod(apply, "click"));
    QTRY_VERIFY(!notice->isVisible());
    QVERIFY(!backend()->keepActive());
    QCOMPARE(backend()->percent(), 100);
    QCOMPARE(readText(kdeglobals()), before); // nada foi regravado
}

void TstTextScale::searchFocusesTheSlider()
{
    QVERIFY(loadWindow());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QVERIFY(m_shell->openPage(QStringLiteral("appearance")));
    QVERIFY(m_shell->openEntry(QStringLiteral("text-size/text-scale")));
    QCOMPARE(m_shell->currentPageId(), QStringLiteral("text-size"));
    QTRY_COMPARE(m_win->property("focusedAnchor").toString(), QStringLiteral("textScaleSlider"));
    auto *slider = page()->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QVERIFY(slider);
    QTRY_VERIFY(slider->hasActiveFocus());
}

// Ctrl+F (filtro C++ do app, D4 do #191) com o foco na barra da pagina propria: leva o foco a caixa de busca.
void TstTextScale::ctrlFFromTheSliderFocusesTheSearchBox()
{
    QVERIFY(loadWindow());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    auto *slider = page()->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QVERIFY(slider);
    slider->forceActiveFocus();
    QTRY_VERIFY(slider->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_F, Qt::ControlModifier);
    auto *field = m_win->findChild<QQuickItem *>(QStringLiteral("searchField"));
    QVERIFY(field);
    QTRY_VERIFY(field->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_A);
    QCOMPARE(field->property("text").toString(), QStringLiteral("a"));
}

// Com o Manter/Reverter aberto e com o foco, Ctrl+F nao o tira dele (o filtro devolve o atalho ao popup), a contagem
// segue, e Esc reverte.
void TstTextScale::ctrlFLeavesTheKeepRevertDialogAlone()
{
    QVERIFY(loadWindow());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QObject *p = page();
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QObject *dialog = p->findChild<QObject *>(QStringLiteral("keepRevertDialog"));
    QVERIFY(slider && dialog);
    QVERIFY(slider->setProperty("value", 150));
    QVERIFY(QMetaObject::invokeMethod(p->findChild<QQuickItem *>(QStringLiteral("applyButton")), "click"));
    QTRY_VERIFY(dialog->property("visible").toBool());
    auto *revertButton = dialog->findChild<QQuickItem *>(QStringLiteral("revertButton"));
    QVERIFY(revertButton);
    revertButton->forceActiveFocus();
    QTRY_VERIFY(revertButton->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_F, Qt::ControlModifier);
    QTest::qWait(150);
    auto *field = m_win->findChild<QQuickItem *>(QStringLiteral("searchField"));
    QVERIFY(field && !field->hasActiveFocus());
    QVERIFY(backend()->keepActive());
    QVERIFY(dialog->property("visible").toBool());
    QTest::keyClick(m_win, Qt::Key_Escape);
    QTRY_VERIFY(!backend()->keepActive());
    QCOMPARE(backend()->percent(), 100);
}

// Teclado: as setas movem a barra de passo em passo, e a barra e o botao tem nome acessivel (auditoria da heuristica).
void TstTextScale::keyboardMovesTheSliderAndNamesAreSet()
{
    QVERIFY(loadWindow());
    QVERIFY(QTest::qWaitForWindowActive(m_win));
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QVERIFY(slider);
    QVERIFY(slider->activeFocusOnTab());
    slider->forceActiveFocus();
    QTRY_VERIFY(slider->hasActiveFocus());
    QTest::keyClick(m_win, Qt::Key_Right);
    QTRY_COMPARE(slider->property("value").toInt(), 125);
    QTest::keyClick(m_win, Qt::Key_Right);
    QTRY_COMPARE(slider->property("value").toInt(), 150);
    QTest::keyClick(m_win, Qt::Key_Left);
    QTRY_COMPARE(slider->property("value").toInt(), 125);

    QQmlComponent component(m_engine.get(), QUrl::fromLocalFile(QStringLiteral(UI_DIR "/../tests/fixtures/AccessibleAudit.qml")));
    QVERIFY2(component.status() == QQmlComponent::Ready, qPrintable(component.errorString()));
    std::unique_ptr<QObject> audit(component.create());
    QVERIFY(audit);
    QVariant result;
    QVERIFY(QMetaObject::invokeMethod(audit.get(), "audit", Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, QVariant::fromValue(p))));
    if (result.metaType().id() == qMetaTypeId<QJSValue>()) {
        result = result.value<QJSValue>().toVariant();
    }
    const QVariantMap report = result.toMap();
    QVERIFY2(report.value(QStringLiteral("controls")).toInt() >= 1, "a pagina tem ao menos um controle alcancavel pelo Tab");
    // Esta pagina e do app: nenhum controle alcancavel pelo Tab fica sem nome (ao contrario dos modulos do KDE).
    QVERIFY2(report.value(QStringLiteral("unnamed")).toStringList().isEmpty(), qPrintable(report.value(QStringLiteral("unnamed")).toStringList().join(QLatin1Char(','))));
}

// O dialogo da pagina e copia do da Aparencia (ADR 0005: um componente so); os dois nao podem divergir.
void TstTextScale::dialogIsTheSameAsTheAppearanceOne()
{
    const QString ours = readText(QStringLiteral(UI_DIR "/KeepRevertDialog.qml"));
    QVERIFY(!ours.isEmpty());
    const QString theirs = readText(QStringLiteral(APPEARANCE_DIALOG));
    if (theirs.isEmpty()) {
        QSKIP("KeepRevertDialog.qml da Aparencia fora da arvore de fontes (so o CI com a pagina montada confere)");
    }
    QCOMPARE(ours, theirs);
}

// Evidencia visual (offscreen, sem Plasma): so grava se DANOS_SETTINGS_SHOT_DIR existe (o CI define).
void TstTextScale::savesScreenshots()
{
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    QVERIFY(loadWindow());
    QObject *p = page();
    QVERIFY(p);
    auto *slider = p->findChild<QQuickItem *>(QStringLiteral("textScaleSlider"));
    QObject *dialog = p->findChild<QObject *>(QStringLiteral("keepRevertDialog"));
    QVERIFY(slider && dialog);
    const auto shot = [&](const char *name) {
        QTest::qWait(400); // so para o quadro final ser desenhado antes da captura; nenhuma afirmacao depende disto
        const QImage image = m_win->grabWindow();
        QVERIFY2(!image.isNull(), name);
        if (!dir.isEmpty()) {
            QVERIFY2(image.save(dir + QLatin1Char('/') + QLatin1String(name) + QStringLiteral(".png")), name);
        }
    };
    shot("tamanho-do-texto-100");
    QVERIFY(slider->setProperty("value", 150));
    shot("tamanho-do-texto-150-previa");
    QVERIFY(slider->setProperty("value", 225));
    shot("tamanho-do-texto-225-previa");
    QVERIFY(QMetaObject::invokeMethod(p->findChild<QQuickItem *>(QStringLiteral("applyButton")), "click"));
    QTRY_VERIFY(dialog->property("visible").toBool());
    shot("tamanho-do-texto-manter-reverter");
    backend()->revert();
}

QTEST_MAIN(TstTextScale)
#include "tst_textscale.moc"
