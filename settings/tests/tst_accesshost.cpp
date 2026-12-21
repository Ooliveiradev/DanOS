// SPDX-License-Identifier: MIT
// Paginas de Acessibilidade hospedadas (CF33, #160), em `offscreen`: o catalogo de producao e os plugins REAIS
// dos pacotes plasma-desktop (kcm_access), plasma-workspace (kcm_cursortheme, kcm_colors) e
// kwin-common (kcm_animations, kcm_virtualkeyboard), instalados no conteiner do CI. Sem Orca, KWin nem tela:
// o teste prova que cada pagina carrega, que o Orca simulado (um `orca` falso no PATH) e chamado pelo
// modulo e que as teclas de aderencia persistem em disco. O efeito em Plasma real e a leitura de tela com
// Orca de verdade ficam no roteiro do dono (docs/roteiro-acessibilidade.md).
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QDir>
#include <QJSValue>
#include <QFile>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QTest>
#include <memory>

namespace
{
struct AccessPage {
    const char *page;
    const char *kcm;
    bool needsKwin;
};

// Resultado esperado no conteiner ubuntu:26.04: os cinco modulos sao KCM QML. O Tamanho do texto (`text-size`) nao e KCM:
// e pagina propria com backend (RF26-28), testada no tst_textscale.
const AccessPage kPages[] = {
    {"accessibility", "kcm_access", false},
    {"cursor-size", "kcm_cursortheme", false},
    {"contrast", "kcm_colors", false},
    {"reduce-motion", "kcm_animations", true},
    {"on-screen-keyboard", "kcm_virtualkeyboard", true},
};

// Escreve um executavel de mentira que anota os argumentos em `log`.
bool writeFake(const QString &path, const QString &log)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }
    f.write(QStringLiteral("#!/bin/sh\necho \"$(basename \"$0\") $*\" >> '%1'\nexit 0\n").arg(log).toUtf8());
    f.close();
    return QFile::setPermissions(path,
                                 QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner | QFileDevice::ReadGroup | QFileDevice::ExeGroup);
}

QString readText(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}
} // namespace

class TstAccessHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();
    void cleanup();

    void catalogRegistersTheAccessibilityPagesInPersonal();
    void everyPageHasTextsAndKeywords();
    void iconsAreTheOnesTheModulesDeclare();
    void qmlModulesLoadThroughTheModuleHost_data();
    void qmlModulesLoadThroughTheModuleHost();
    void everyPageOpensInTheShell();
    void kwinPagesAreUnavailableWithoutKwin();
    void withoutOrcaTheModuleSaysItIsNotInstalled();
    void withOrcaTheModuleCallsTheLauncher();
    void stickyKeysPersistAfterReopening();
    void windowIsReachableByKeyboardAndNamed();
    void hostedControlsWithoutAccessibleNamesAreReported();
    void capturesEveryPageWhenAskedTo();

private:
    void startApp(const QString &pageId);
    QQuickWindow *loadWindow(const QString &pageId);

    Catalog m_catalog;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
    std::unique_ptr<QTemporaryDir> m_home;
    QByteArray m_savedPath;
};

void TstAccessHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    // A configuracao do usuario (kaccessrc) vai para uma pasta de teste: nada toca no sistema.
    m_home = std::make_unique<QTemporaryDir>();
    QVERIFY(m_home->isValid());
    qputenv("XDG_CONFIG_HOME", m_home->filePath(QStringLiteral("config")).toLocal8Bit());
    m_savedPath = qgetenv("PATH");
}

void TstAccessHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown(); // como no main(): a pagina sai antes do motor
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
    qputenv("PATH", m_savedPath);
    m_home.reset();
}

void TstAccessHost::startApp(const QString &pageId)
{
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    // O conteiner nao tem KWin: o compositor "rodando" e simulado aqui (o caso contrario esta mais abaixo).
    m_shell->setServiceProbe([](const QString &) { return true; });
    m_shell->setInitialPageId(pageId);
}

QQuickWindow *TstAccessHost::loadWindow(const QString &pageId)
{
    startApp(pageId);
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    if (m_engine->rootObjects().isEmpty()) {
        return nullptr;
    }
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    if (win && !QTest::qWaitForWindowExposed(win)) {
        return nullptr;
    }
    return win;
}

// As paginas estao no grupo Pessoal, depois da Aparencia, e cada uma aponta para o plugin certo.
void TstAccessHost::catalogRegistersTheAccessibilityPagesInPersonal()
{
    const CatalogGroup *personal = nullptr;
    for (const CatalogGroup &g : m_catalog.groups()) {
        if (g.id == QLatin1String("personal")) {
            personal = &g;
        }
    }
    QVERIFY(personal);
    QStringList ids;
    for (const CatalogPage &p : personal->pages) {
        ids << p.id;
    }
    QCOMPARE(ids.value(0), QStringLiteral("appearance"));
    for (const AccessPage &a : kPages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(a.page));
        QVERIFY2(page, a.page);
        QCOMPARE(page->groupId, QStringLiteral("personal"));
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(a.kcm));
        QCOMPARE(page->needs, a.needsKwin ? QStringList{"compositor"} : QStringList{});
        QVERIFY2(ids.contains(page->id), a.page);
    }
    // A pagina inicial continua sendo a Aparencia.
    QCOMPARE(m_catalog.defaultPageId(), QStringLiteral("appearance"));
}

void TstAccessHost::everyPageHasTextsAndKeywords()
{
    for (const AccessPage &a : kPages) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(a.page));
        QVERIFY2(page, a.page);
        QVERIFY2(!page->title.isEmpty() && !page->description.isEmpty() && !page->icon.isEmpty(), a.page);
        QVERIFY2(page->keywords.size() >= 8, a.page); // as consultas reais estao no tst_search
        QVERIFY2(!page->options.isEmpty(), a.page);
    }
}

// O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
void TstAccessHost::iconsAreTheOnesTheModulesDeclare()
{
    for (const AccessPage &a : kPages) {
        const KPluginMetaData meta = ModuleHost::findMetaData(QString::fromLatin1(a.kcm));
        QVERIFY2(meta.isValid(), a.kcm);
        QCOMPARE(m_catalog.page(QString::fromLatin1(a.page))->icon, meta.iconName());
    }
}

void TstAccessHost::qmlModulesLoadThroughTheModuleHost_data()
{
    QTest::addColumn<QString>("kcm");
    for (const AccessPage &a : kPages) {
        QTest::newRow(a.kcm) << QString::fromLatin1(a.kcm);
    }
}

void TstAccessHost::qmlModulesLoadThroughTheModuleHost()
{
    QFETCH(QString, kcm);
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(kcm), qPrintable(host.error()));
    QVERIFY(host.mainUi());
    QVERIFY(host.error().isEmpty());
    QVERIFY(!host.notQml());
}

void TstAccessHost::everyPageOpensInTheShell()
{
    startApp(QStringLiteral("accessibility"));
    for (const AccessPage &a : kPages) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(a.page)), a.page);
        QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(QLatin1String(a.page) + QLatin1Char(' ') + m_shell->pageMessage()));
        QVERIFY2(m_shell->host()->mainUi(), a.page);
        // Abrir so carrega (load() depois do mainUi()): nao marca 'precisa salvar'.
        QVERIFY2(!m_shell->host()->needsSave(), a.page);
        QVERIFY(m_shell->pageMessage().isEmpty());
    }
}

// Sem o KWin, Animacoes e Teclado de tela ficam indisponiveis com o motivo (o modulo nem e carregado); as demais
// nao perguntam por servico nenhum.
void TstAccessHost::kwinPagesAreUnavailableWithoutKwin()
{
    startApp(QStringLiteral("accessibility"));
    QStringList asked;
    m_shell->setServiceProbe([&asked](const QString &name) {
        asked << name;
        return false;
    });
    for (const AccessPage &a : kPages) {
        asked.clear();
        QVERIFY2(m_shell->openPage(QString::fromLatin1(a.page)), a.page);
        if (a.needsKwin) {
            QCOMPARE(m_shell->pageState(), QStringLiteral("unavailable"));
            QVERIFY2(m_shell->pageMessage().contains(QStringLiteral("KWin")), qPrintable(m_shell->pageMessage()));
            QVERIFY(!m_shell->host()->mainUi());
            QCOMPARE(asked, QStringList{"compositor"});
        } else {
            QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
            QVERIFY(asked.isEmpty());
        }
    }
}

// RF26-29, sem o Orca: o proprio modulo avisa que ele nao esta instalado (o botao e o interruptor da secao Leitor
// de tela ficam ocultos). `orcaInstalled()` e a mesma chamada que o QML da secao faz.
void TstAccessHost::withoutOrcaTheModuleSaysItIsNotInstalled()
{
    QDir().mkpath(m_home->filePath(QStringLiteral("vazio")));
    qputenv("PATH", m_home->filePath(QStringLiteral("vazio")).toLocal8Bit());
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_access")), qPrintable(host.error()));
    QObject *module = host.module();
    QVERIFY(module);
    QVERIFY(!module->property("screenReaderInstalled").toBool());
    bool installed = true;
    QVERIFY(QMetaObject::invokeMethod(module, "orcaInstalled", Q_RETURN_ARG(bool, installed)));
    QVERIFY(!installed);
}

// RF26-29, com o Orca simulado: `orca --version` responde, e o ativador do modulo liga o gsettings do leitor de
// tela e chama `orca --setup`. Os dois sao scripts de mentira que anotam a chamada.
void TstAccessHost::withOrcaTheModuleCallsTheLauncher()
{
    const QString bin = m_home->filePath(QStringLiteral("bin"));
    const QString log = m_home->filePath(QStringLiteral("chamadas.log"));
    QVERIFY(QDir().mkpath(bin));
    QVERIFY(writeFake(bin + QStringLiteral("/orca"), log));
    QVERIFY(writeFake(bin + QStringLiteral("/gsettings"), log));
    qputenv("PATH", (bin + QLatin1Char(':') + QString::fromLocal8Bit(m_savedPath)).toLocal8Bit());

    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_access")), qPrintable(host.error()));
    QObject *module = host.module();
    QVERIFY(module);
    QVERIFY(module->property("screenReaderInstalled").toBool());
    bool installed = false;
    QVERIFY(QMetaObject::invokeMethod(module, "orcaInstalled", Q_RETURN_ARG(bool, installed)));
    QVERIFY(installed);

    QVERIFY(QMetaObject::invokeMethod(module, "launchOrcaConfiguration"));
    // O `orca --setup` sai por startDetached: espera a anotacao.
    QTRY_VERIFY2(readText(log).contains(QStringLiteral("orca --setup")), qPrintable(readText(log)));
    QVERIFY2(readText(log).contains(QStringLiteral("gsettings set org.gnome.desktop.a11y.applications screen-reader-enabled true")),
             qPrintable(readText(log)));
    QVERIFY(module->property("orcaLaunchFeedback").toString().isEmpty());
}

// Teclas de aderencia ligadas e aplicadas gravam no kaccessrc do usuario e voltam ao reabrir o modulo.
void TstAccessHost::stickyKeysPersistAfterReopening()
{
    const QString rc = m_home->filePath(QStringLiteral("config/kaccessrc"));
    {
        QQmlEngine engine;
        ModuleHost host(&engine);
        QVERIFY2(host.open(QStringLiteral("kcm_access")), qPrintable(host.error()));
        auto *keyboard = host.module()->property("keyboardSettings").value<QObject *>();
        QVERIFY(keyboard);
        QVERIFY(!keyboard->property("stickyKeys").toBool());
        QVERIFY(keyboard->setProperty("stickyKeys", true));
        QTRY_VERIFY(host.needsSave());
        host.apply();
        QTRY_VERIFY(!host.needsSave());
    }
    // Leitura independente: o arquivo de configuracao, sem passar pelo modulo.
    const QString text = readText(rc);
    QVERIFY2(text.contains(QStringLiteral("[Keyboard]")) && text.contains(QStringLiteral("StickyKeys=true")), qPrintable(text));
    {
        QQmlEngine engine;
        ModuleHost host(&engine);
        QVERIFY2(host.open(QStringLiteral("kcm_access")), qPrintable(host.error()));
        auto *keyboard = host.module()->property("keyboardSettings").value<QObject *>();
        QVERIFY(keyboard);
        QVERIFY(keyboard->property("stickyKeys").toBool());
    }
}

// Criterio de acessibilidade da Fase 1 para o que o app desenha (a janela em volta da pagina hospedada): a barra
// lateral e os botoes tem nome acessivel, e o teclado sozinho vai da barra lateral ate dentro da pagina.
void TstAccessHost::windowIsReachableByKeyboardAndNamed()
{
    QQuickWindow *win = loadWindow(QStringLiteral("accessibility"));
    QVERIFY(win);
    QCOMPARE(m_shell->pageState(), QStringLiteral("ready"));
    QCOMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QVERIFY(QTest::qWaitForWindowActive(win));

    auto *sidebar = win->property("sidebarItem").value<QQuickItem *>();
    QVERIFY(sidebar);
    QVERIFY(sidebar->activeFocusOnTab());
    QVariant names;
    // So as paginas da barra lateral: as subpaginas (parent, R24-5 #152) ficam fora dela.
    const int pages = m_shell->sidebar()->rowCount();
    QTRY_VERIFY2(
        [&] {
            QMetaObject::invokeMethod(sidebar, "accessibleNames", Q_RETURN_ARG(QVariant, names));
            return names.toStringList().size() >= pages && !names.toStringList().contains(QString());
        }(),
        qPrintable(names.toStringList().join(QLatin1Char('|'))));
    QVERIFY(names.toStringList().contains(QStringLiteral("Accessibility")));

    // Botoes Aplicar, Restaurar e Padroes: o modulo pede os tres; cada um tem nome e entra na ordem do Tab.
    auto *bar = win->property("buttonBar").value<QQuickItem *>();
    QVERIFY(bar);
    QTRY_VERIFY(bar->isVisible());
    for (const char *name : {"btnDefaults", "btnReset", "btnApply"}) {
        auto *button = bar->findChild<QQuickItem *>(QString::fromLatin1(name));
        QVERIFY2(button, name);
        QVERIFY2(!button->property("text").toString().isEmpty(), name);
        QVERIFY2(button->activeFocusOnTab(), name);
    }

    // Teclado: Tab a partir da barra lateral chega a um controle dentro da pagina do modulo.
    sidebar->forceActiveFocus();
    QTRY_VERIFY(sidebar->hasActiveFocus());
    QQuickItem *mainUi = m_shell->host()->mainUi();
    QVERIFY(mainUi);
    const auto insidePage = [&] {
        for (QQuickItem *item = win->activeFocusItem(); item; item = item->parentItem()) {
            if (item == mainUi) {
                return true;
            }
        }
        return false;
    };
    // Sem espera fixa: primeiro espera a pagina ter um controle que o Tab alcanca; o Tab em si e sincrono.
    const auto pageHasTabStop = [&] {
        QList<QQuickItem *> pending{mainUi};
        while (!pending.isEmpty()) {
            QQuickItem *item = pending.takeLast();
            if (item->isVisible() && item->activeFocusOnTab()) {
                return true;
            }
            pending.append(item->childItems());
        }
        return false;
    };
    QTRY_VERIFY(pageHasTabStop());
    bool reached = false;
    for (int i = 0; i < 60 && !reached; ++i) {
        QTest::keyClick(win, Qt::Key_Tab);
        reached = insidePage();
    }
    QVERIFY2(reached, "o Tab nao levou o foco para dentro da pagina");
    // Esc devolve o foco a barra lateral.
    QTest::keyClick(win, Qt::Key_Escape);
    QTRY_VERIFY(sidebar->hasActiveFocus());
}

// Relatorio (nao reprovacao): CANDIDATOS, controles da pagina do KDE que o Tab alcanca e para os quais a heuristica nao achou
// nome (pode superestimar: so o leitor de tela real confirma). O app nao
// altera o modulo hospedado; os achados vao para o roteiro e, se for o caso, para o KDE.
void TstAccessHost::hostedControlsWithoutAccessibleNamesAreReported()
{
    startApp(QStringLiteral("accessibility"));
    QQmlComponent component(m_engine.get(), QUrl::fromLocalFile(QStringLiteral(FIXTURES_DIR "/AccessibleAudit.qml")));
    QVERIFY2(component.status() == QQmlComponent::Ready, qPrintable(component.errorString()));
    std::unique_ptr<QObject> audit(component.create());
    QVERIFY(audit);
    for (const AccessPage &a : kPages) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(a.page)), a.page);
        QQuickItem *mainUi = m_shell->host()->mainUi();
        QVERIFY2(mainUi, a.page);
        QVariant result;
        QVERIFY(QMetaObject::invokeMethod(audit.get(), "audit", Q_RETURN_ARG(QVariant, result), Q_ARG(QVariant, QVariant::fromValue(static_cast<QObject *>(mainUi)))));
        if (result.metaType().id() == qMetaTypeId<QJSValue>()) {
            result = result.value<QJSValue>().toVariant();
        }
        const QVariantMap report = result.toMap();
        const int controls = report.value(QStringLiteral("controls")).toInt();
        const QStringList unnamed = report.value(QStringLiteral("unnamed")).toStringList();
        qInfo().noquote() << "a11y" << a.page << a.kcm << "controles focaveis:" << controls << "candidatos sem nome:" << unnamed.size() << unnamed.join(QLatin1Char(','));
        // A auditoria nao e vazia: a pagina tem ao menos um controle que o Tab alcanca.
        QVERIFY2(controls > 0, a.page);
    }
}

// So quando pedido: com DANOS_SETTINGS_SHOT_ACCESS=1 e DANOS_SETTINGS_SHOT_DIR definidas (execucao manual do workflow
// settings com "capturas"), grava uma captura offscreen da janela com cada pagina aberta (evidencia visual do PR).
// No CI comum a variavel nao existe e o teste e pulado (as capturas custam ~4 s).
void TstAccessHost::capturesEveryPageWhenAskedTo()
{
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (dir.isEmpty() || qEnvironmentVariable("DANOS_SETTINGS_SHOT_ACCESS") != QLatin1String("1")) {
        QSKIP("capturas nao pedidas (DANOS_SETTINGS_SHOT_ACCESS=1 e DANOS_SETTINGS_SHOT_DIR)");
    }
    QQuickWindow *win = loadWindow(QStringLiteral("accessibility"));
    QVERIFY(win);
    for (const AccessPage &a : kPages) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(a.page)), a.page);
        QTest::qWait(500);
        QVERIFY2(win->grabWindow().save(dir + QLatin1Char('/') + QStringLiteral("acessibilidade-") + QString::fromLatin1(a.page) + QStringLiteral(".png")), a.page);
    }
}

QTEST_MAIN(TstAccessHost)
#include "tst_accesshost.moc"
