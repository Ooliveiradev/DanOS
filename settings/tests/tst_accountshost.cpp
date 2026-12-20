// SPDX-License-Identifier: MIT
// Paginas de Contas (CF31, #158), em `offscreen`: o catalogo de producao e os plugins REAIS kcm_users e kcm_kaccounts
// (kaccounts-integration) e kcm_sddm (kde-config-sddm), com o AccountsService, o polkit e o helper do KAuth reais rodando
// no barramento do SISTEMA do conteiner do CI (scripts/build-settings.sh). Os testes que mexem no sistema rodam so
// quando DANOS_SETTINGS_ACCOUNTS_REAL=1 e o processo NAO e administrador (UID diferente de 0): o conteiner os executa
// como o usuario comum `alice`, com uma regra do polkit so para ele e so para as acoes do kcm_sddm e do AccountsService. Fora disso (a execucao geral do ctest, como
// root, ou a maquina de quem desenvolve) eles sao pulados e nada em /etc e tocado.
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QAbstractItemModel>
#include <QFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <memory>
#include <unistd.h>

namespace
{
QStringList g_messages;
QtMessageHandler g_previous = nullptr;

// Guarda TODAS as mensagens (inclusive as de depuracao): a busca pela senha precisa ver tudo o que o Qt e o KDE registram.
void collect(QtMsgType type, const QMessageLogContext &context, const QString &message)
{
    g_messages << message;
    if (g_previous) {
        g_previous(type, context, message);
    }
}

// Le a configuracao do SDDM por um caminho independente do KDE (texto puro, sem KConfig nem KAuth).
const QString kSddmFile = QStringLiteral("/etc/sddm.conf.d/kde_settings.conf");

QString autologinUser()
{
    QFile file(kSddmFile);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return QStringLiteral("<sem arquivo>");
    }
    bool inSection = false;
    const QList<QByteArray> lines = file.readAll().split('\n');
    for (const QByteArray &raw : lines) {
        const QByteArray line = raw.trimmed();
        if (line.startsWith('[')) {
            inSection = line == "[Autologin]";
        } else if (inSection && line.startsWith("User=")) {
            return QString::fromUtf8(line.mid(5));
        }
    }
    return QString();
}
} // namespace

class TstAccountsHost : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void initTestCase();
    void init();
    void cleanup();

    void catalogRegistersTheAccountPagesAfterAppearance();
    void pagesHaveTextsKeywordsAndModuleIcons();
    void processIsNotAnAdministrator();
    void usersModuleLoadsWithoutErrorsAndListsTheUsers();
    void usersPageOpensInTheShellWithoutPendingChange();
    void passwordChangeGoesToTheServiceAndNeverToTheLogs();
    void creatingAUserListsItAndRemovingItTakesItOut();
    void onlineAccountsOpensWithoutPendingChange();
    void automaticLoginIsWrittenAndRemovedAndReadBackIndependently();
    void subPagesOfTheModulesAreShownInTheWindow();
    void capturesThePagesWhenAskedTo();

private:
    QQuickWindow *openWindow(const QString &pageId);
    void requireRealSystem();
    void startApp(const QString &pageId);

    Catalog m_catalog;
    std::unique_ptr<Shell> m_shell;
    std::unique_ptr<QQmlApplicationEngine> m_engine;
    std::unique_ptr<QTemporaryDir> m_state;
};

void TstAccountsHost::initTestCase()
{
    // Os modulos do KDE gravam config do usuario (HOME): o teste so lida com o HOME que o ambiente dele deu.
    QVERIFY(!qEnvironmentVariableIsEmpty("HOME"));
}

void TstAccountsHost::init()
{
    QString error;
    m_catalog = Catalog::fromFile(QStringLiteral(CATALOG_FILE), &error);
    QVERIFY2(error.isEmpty(), qPrintable(error));
    g_messages.clear();
}

void TstAccountsHost::cleanup()
{
    if (m_shell) {
        m_shell->shutdown();
    }
    m_engine.reset();
    m_shell.reset();
    m_state.reset();
}

void TstAccountsHost::requireRealSystem()
{
    if (qEnvironmentVariable("DANOS_SETTINGS_ACCOUNTS_REAL") != QLatin1String("1")) {
        QSKIP("sistema real nao pedido (DANOS_SETTINGS_ACCOUNTS_REAL=1 no conteiner do CI)");
    }
    if (geteuid() == 0) {
        QSKIP("a pagina nao roda como administrador: este teste so vale como usuario comum");
    }
}

void TstAccountsHost::startApp(const QString &pageId)
{
    m_engine = std::make_unique<QQmlApplicationEngine>();
    auto *i18nContext = new KLocalizedContext(m_engine.get());
    i18nContext->setTranslationDomain(QStringLiteral("danos_settings"));
    m_engine->rootContext()->setContextObject(i18nContext);
    m_state = std::make_unique<QTemporaryDir>();
    QVERIFY(m_state->isValid());
    m_shell = std::make_unique<Shell>(m_catalog, QString(), m_engine.get(), m_state->filePath(QStringLiteral("recentes.json")));
    m_shell->setInitialPageId(pageId);
}

void TstAccountsHost::catalogRegistersTheAccountPagesAfterAppearance()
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
    QCOMPARE(ids.mid(0, 4), (QStringList{"appearance", "users", "login-screen", "online-accounts"}));

    const struct {
        const char *id;
        const char *kcm;
        QStringList needs;
    } expected[] = {
        {"users", "kcm_users", {"accountsservice"}},
        {"login-screen", "kcm_sddm", {}},
        {"online-accounts", "kcm_kaccounts", {}},
    };
    for (const auto &e : expected) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(e.id));
        QVERIFY2(page, e.id);
        QCOMPARE(page->source.type, PageSource::Kcm);
        QCOMPARE(page->source.value, QString::fromLatin1(e.kcm));
        QCOMPARE(page->needs, e.needs);
    }
    QCOMPARE(m_catalog.defaultPageId(), QStringLiteral("appearance"));
}

void TstAccountsHost::pagesHaveTextsKeywordsAndModuleIcons()
{
    for (const char *id : {"users", "login-screen", "online-accounts"}) {
        const CatalogPage *page = m_catalog.page(QString::fromLatin1(id));
        QVERIFY2(page, id);
        QVERIFY2(!page->title.isEmpty() && !page->description.isEmpty() && !page->icon.isEmpty(), id);
        QVERIFY2(page->keywords.size() >= 8, id);
        QVERIFY2(!page->options.isEmpty(), id);
        for (const CatalogOption &o : page->options) {
            QVERIFY2(o.toConfirm && o.anchor.isEmpty(), qPrintable(QLatin1String(id) + QLatin1Char('/') + o.id));
        }
        // O icone do catalogo e o que o proprio modulo declara (nome de tema Breeze): nada de icone inventado.
        const KPluginMetaData meta = ModuleHost::findMetaData(page->source.value);
        QVERIFY2(meta.isValid(), id);
        QCOMPARE(page->icon, meta.iconName());
    }
}

// A pagina nao executa como administrador: o processo do app (aqui, o do teste, que hospeda os modulos no mesmo
// processo) tem UID diferente de 0. Quem muda o sistema e o helper do KAuth, depois do polkit.
void TstAccountsHost::processIsNotAnAdministrator()
{
    requireRealSystem();
    QVERIFY(geteuid() != 0);
    QVERIFY(getuid() != 0);
}

// Com o AccountsService real e o usuario atual na lista dele, o kcm_users carrega sem os TypeError que o spike (ADR 0006)
// viu: eles vinham de o usuario do processo (root) nao constar da lista do AccountsService.
void TstAccountsHost::usersModuleLoadsWithoutErrorsAndListsTheUsers()
{
    requireRealSystem();
    g_previous = qInstallMessageHandler(collect);
    QQmlEngine engine;
    ModuleHost host(&engine);
    const bool ok = host.open(QStringLiteral("kcm_users"));
    qInstallMessageHandler(g_previous);
    QVERIFY2(ok, qPrintable(host.error()));
    QVERIFY(host.mainUi());
    QVERIFY(!host.notQml());
    QVERIFY(!host.needsSave());
    QStringList errors;
    for (const QString &m : g_messages) {
        if (m.contains(QLatin1String("TypeError")) || m.contains(QLatin1String("ReferenceError")) || m.contains(QLatin1String("Not connected"))) {
            errors << m;
        }
    }
    QVERIFY2(errors.isEmpty(), qPrintable(errors.join(QLatin1Char('\n'))));
    auto *model = host.module()->property("userModel").value<QAbstractItemModel *>();
    QVERIFY2(model, "o modulo nao expoe `userModel`");
    // O AccountsService do conteiner lista pelo menos o usuario da imagem e o `alice`.
    QVERIFY2(model->rowCount() >= 2, qPrintable(QString::number(model->rowCount())));
}

void TstAccountsHost::usersPageOpensInTheShellWithoutPendingChange()
{
    requireRealSystem();
    startApp(QStringLiteral("users"));
    QVERIFY(m_shell->openPage(QStringLiteral("users")));
    QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
    QVERIFY(m_shell->host()->mainUi());
    QVERIFY(!m_shell->host()->needsSave());
    for (int i = 0; i < 5; ++i) {
        QCoreApplication::processEvents();
        QVERIFY(!m_shell->host()->needsSave());
    }
    QVERIFY(m_shell->pageMessage().isEmpty());
}

// RF26-23: trocar a senha chama o AccountsService (a resposta dele, `passwordSuccessfullyChanged`, e o que prova a chamada) e a
// senha nao aparece em registro nenhum. Aqui: nas mensagens do Qt e do KDE durante a chamada; o script do CI procura o mesmo
// texto nos registros do accounts-daemon e do proprio teste. O texto vem da variavel de ambiente, nunca do codigo.
void TstAccountsHost::passwordChangeGoesToTheServiceAndNeverToTheLogs()
{
    requireRealSystem();
    const QString password = qEnvironmentVariable("DANOS_TEST_PASSWORD");
    QVERIFY2(password.size() >= 12, "defina DANOS_TEST_PASSWORD (o script do CI faz isso)");
    g_previous = qInstallMessageHandler(collect);
    QQmlEngine engine;
    ModuleHost host(&engine);
    const bool ok = host.open(QStringLiteral("kcm_users"));
    QVERIFY2(ok, qPrintable(host.error()));
    auto *model = host.module()->property("userModel").value<QAbstractItemModel *>();
    QVERIFY(model);
    const QHash<int, QByteArray> roles = model->roleNames();
    int nameRole = -1;
    int objectRole = -1;
    for (auto it = roles.cbegin(); it != roles.cend(); ++it) {
        if (it.value() == "name") {
            nameRole = it.key();
        } else if (it.value() == "userObject") {
            objectRole = it.key();
        }
    }
    QVERIFY(nameRole >= 0 && objectRole >= 0);
    QObject *user = nullptr;
    for (int row = 0; row < model->rowCount(); ++row) {
        if (model->index(row, 0).data(nameRole).toString() == QLatin1String("alice")) {
            user = model->index(row, 0).data(objectRole).value<QObject *>();
        }
    }
    QVERIFY2(user, "o AccountsService nao listou o usuario `alice`");
    QSignalSpy changed(user, SIGNAL(passwordSuccessfullyChanged()));
    QSignalSpy failed(user, SIGNAL(applyError(QString)));
    QVERIFY(changed.isValid() && failed.isValid());
    QVERIFY(QMetaObject::invokeMethod(user, "setPassword", Q_ARG(QString, password)));
    QTRY_VERIFY_WITH_TIMEOUT(!changed.isEmpty() || !failed.isEmpty(), 20000);
    qInstallMessageHandler(g_previous);
    QVERIFY2(failed.isEmpty(), qPrintable(failed.value(0).value(0).toString()));
    QCOMPARE(changed.count(), 1);
    // Nenhuma mensagem do periodo traz a senha (nem em pedaco: o texto inteiro).
    for (const QString &m : g_messages) {
        QVERIFY2(!m.contains(password), "a senha apareceu em uma mensagem");
    }
}

// RF26-23: criar um usuario de teste pela pagina (KCMUser::createUser, que o dialogo "Adicionar usuario" do modulo chama) faz
// o AccountsService lista-lo; remove-lo (deleteUser) o tira da lista. A senha do usuario novo tambem nao vai a registro.
// Usuario atual: o modelo o marca (isCurrentUser), que e o que o modulo usa para esconder "Excluir" da propria conta.
void TstAccountsHost::creatingAUserListsItAndRemovingItTakesItOut()
{
    requireRealSystem();
    const QString password = qEnvironmentVariable("DANOS_TEST_PASSWORD");
    QVERIFY2(password.size() >= 12, "defina DANOS_TEST_PASSWORD (o script do CI faz isso)");
    const QString login = QStringLiteral("danosteste");
    g_previous = qInstallMessageHandler(collect);
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_users")), qPrintable(host.error()));
    auto *model = host.module()->property("userModel").value<QAbstractItemModel *>();
    QVERIFY(model);
    const QHash<int, QByteArray> roles = model->roleNames();
    const int nameRole = roles.key("name", -1);
    const int objectRole = roles.key("userObject", -1);
    const int currentRole = roles.key("isCurrentUser", -1);
    QVERIFY(nameRole >= 0 && objectRole >= 0 && currentRole >= 0);
    const auto rowOf = [&](const QString &name) {
        for (int row = 0; row < model->rowCount(); ++row) {
            if (model->index(row, 0).data(nameRole).toString() == name) {
                return row;
            }
        }
        return -1;
    };
    // So o usuario do processo e o atual.
    for (int row = 0; row < model->rowCount(); ++row) {
        const bool current = model->index(row, 0).data(currentRole).toBool();
        QCOMPARE(current, model->index(row, 0).data(nameRole).toString() == QLatin1String("alice"));
    }
    QCOMPARE(rowOf(login), -1);

    QVERIFY(QMetaObject::invokeMethod(host.module(), "createUser", Q_ARG(QString, login), Q_ARG(QString, QStringLiteral("Usuario de Teste")),
                                      Q_ARG(QString, password), Q_ARG(bool, false)));
    QTRY_VERIFY_WITH_TIMEOUT(rowOf(login) >= 0, 20000);
    // O uid vem do objeto de usuario (o papel `uid` do modelo chega vazio), preenchido quando o AccountsService responde.
    const auto uidOf = [&]() -> qlonglong {
        const int row = rowOf(login);
        QObject *user = row >= 0 ? model->index(row, 0).data(objectRole).value<QObject *>() : nullptr;
        return user ? user->property("uid").toLongLong() : -1;
    };
    QTRY_VERIFY_WITH_TIMEOUT(uidOf() >= 1000, 20000);
    const qlonglong uid = uidOf();

    QVERIFY(QMetaObject::invokeMethod(host.module(), "deleteUser", Q_ARG(qlonglong, uid), Q_ARG(bool, true)));
    QTRY_COMPARE_WITH_TIMEOUT(rowOf(login), -1, 20000);
    qInstallMessageHandler(g_previous);
    for (const QString &m : g_messages) {
        QVERIFY2(!m.contains(password), "a senha apareceu em uma mensagem");
    }
}

// Contas online: abrir so mostra a lista (vazia, sem nenhuma conta) e nao grava nem conecta a nada. Uma conta so passa a
// existir quando o usuario a adiciona (RNF06: nenhum servico que envie dados sobe por conta propria).
void TstAccountsHost::onlineAccountsOpensWithoutPendingChange()
{
    requireRealSystem();
    startApp(QStringLiteral("online-accounts"));
    QVERIFY(m_shell->openPage(QStringLiteral("online-accounts")));
    QVERIFY2(m_shell->pageState() == QLatin1String("ready"), qPrintable(m_shell->pageMessage()));
    QVERIFY(m_shell->host()->mainUi());
    QVERIFY(!m_shell->host()->needsSave());
    QVERIFY(!m_shell->host()->showApply()); // o modulo grava na hora, sem botao Aplicar
    QCoreApplication::processEvents();
    QVERIFY(!m_shell->host()->needsSave());
}

// RF26-24: ligar o login automatico grava o usuario e a sessao no arquivo do SDDM, e desligar tira o usuario. A gravacao
// passa pelo helper do KAuth (como root, depois do polkit; no conteiner uma regra libera so o `alice` e so o kcm_sddm); a
// leitura que confere e texto puro do arquivo, sem KConfig nem KAuth.
void TstAccountsHost::automaticLoginIsWrittenAndRemovedAndReadBackIndependently()
{
    requireRealSystem();
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY2(host.open(QStringLiteral("kcm_sddm")), qPrintable(host.error()));
    QVERIFY(!host.needsSave()); // abrir nao deixa mudanca pendente
    QObject *settings = host.module()->property("sddmSettings").value<QObject *>();
    QVERIFY2(settings, "o modulo nao expoe `sddmSettings`");
    QVERIFY(autologinUser() != QLatin1String("alice"));

    // Liga: usuario `alice` e a sessao do Plasma.
    QVERIFY(settings->setProperty("user", QStringLiteral("alice")));
    QVERIFY(settings->setProperty("session", QStringLiteral("plasma.desktop")));
    QTRY_VERIFY2(host.needsSave(), "o modulo nao marcou 'precisa salvar'");
    host.apply();
    QTRY_COMPARE_WITH_TIMEOUT(autologinUser(), QStringLiteral("alice"), 20000);
    QTRY_VERIFY_WITH_TIMEOUT(!host.needsSave(), 20000);
    host.close();

    // Uma pagina nova (como abrir as Configuracoes de novo) ja mostra o login automatico ligado, lido do arquivo.
    ModuleHost again(&engine);
    QVERIFY2(again.open(QStringLiteral("kcm_sddm")), qPrintable(again.error()));
    QVERIFY(!again.needsSave());
    QObject *reloaded = again.module()->property("sddmSettings").value<QObject *>();
    QVERIFY(reloaded);
    QCOMPARE(reloaded->property("user").toString(), QStringLiteral("alice"));

    // Desliga: o usuario sai do arquivo.
    QVERIFY(reloaded->setProperty("user", QStringLiteral("")));
    QTRY_VERIFY2(again.needsSave(), qPrintable(QStringLiteral("o modulo nao marcou precisa salvar ao desligar; user=[%1]").arg(reloaded->property("user").toString())));
    again.apply();
    QTRY_COMPARE_WITH_TIMEOUT(autologinUser(), QString(), 20000);
}

QQuickWindow *TstAccountsHost::openWindow(const QString &pageId)
{
    startApp(pageId);
    m_engine->setInitialProperties({{QStringLiteral("shell"), QVariant::fromValue(m_shell.get())}});
    m_engine->load(QUrl::fromLocalFile(QStringLiteral(UI_DIR "/Main.qml")));
    if (m_engine->rootObjects().isEmpty()) {
        return nullptr;
    }
    auto *win = qobject_cast<QQuickWindow *>(m_engine->rootObjects().first());
    return win && QTest::qWaitForWindowExposed(win) ? win : nullptr;
}

// As tarefas das Contas ficam em SUBPAGINAS dos modulos (kcm.push): os detalhes do usuario (nome, foto, senha, tipo de
// conta) no kcm_users e o "Comportamento" (login automatico) no kcm_sddm. A janela as mostra na pilha, depois da
// principal, e as tira quando o modulo faz kcm.pop(); sem isso a troca de senha e o login automatico nao teriam tela.
void TstAccountsHost::subPagesOfTheModulesAreShownInTheWindow()
{
    requireRealSystem();
    QQuickWindow *win = openWindow(QStringLiteral("users"));
    QVERIFY(win);
    QTRY_COMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    // O kcm_users ja abre os detalhes do usuario atual ao carregar.
    QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
    QCOMPARE(m_shell->host()->depth(), 2);
    QObject *details = m_shell->host()->subPage(0);
    QVERIFY(details);
    QObject *user = details->property("user").value<QObject *>();
    QVERIFY2(user, "a pagina de detalhes abriu sem usuario");
    QCOMPARE(user->property("name").toString(), QStringLiteral("alice"));
    QVERIFY(!m_shell->host()->needsSave());

    // kcm_sddm: o botao "Comportamento" chama kcm.push("Advanced.qml"); kcm.pop() volta.
    QVERIFY(m_shell->openPage(QStringLiteral("login-screen")));
    QTRY_COMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
    QCOMPARE(win->property("pageDepth").toInt(), 1);
    QObject *module = m_shell->host()->module();
    QVERIFY(QMetaObject::invokeMethod(module, "push", Q_ARG(QString, QStringLiteral("Advanced.qml")), Q_ARG(QVariantMap, {})));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
    QVERIFY(QMetaObject::invokeMethod(module, "pop"));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 1);
    QVERIFY(!m_shell->host()->needsSave());

    // Voltar pela JANELA (botao Voltar, Backspace): o modulo precisa ficar sabendo, ou o depth dele e o proximo kcm.pop() saem do
    // compasso com a pilha. Depois de voltar, uma nova subpagina entra e sai normalmente.
    QVERIFY(QMetaObject::invokeMethod(module, "push", Q_ARG(QString, QStringLiteral("Advanced.qml")), Q_ARG(QVariantMap, {})));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
    QCOMPARE(m_shell->host()->depth(), 2);
    QObject *stack = win->property("pageStack").value<QObject *>();
    QVERIFY(stack);
    QVERIFY(QMetaObject::invokeMethod(stack, "pop", Q_ARG(QVariant, QVariant())));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 1);
    QTRY_COMPARE(m_shell->host()->depth(), 1);
    QVERIFY(QMetaObject::invokeMethod(module, "push", Q_ARG(QString, QStringLiteral("Advanced.qml")), Q_ARG(QVariantMap, {})));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
    QCOMPARE(m_shell->host()->depth(), 2);
    QVERIFY(QMetaObject::invokeMethod(module, "pop"));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 1);
    QCOMPARE(m_shell->host()->depth(), 1);
    QVERIFY(!m_shell->host()->needsSave());

    // Ctrl+F com o foco dentro de uma subpagina leva o foco a caixa de busca do app, como numa pagina principal.
    QVERIFY(QMetaObject::invokeMethod(module, "push", Q_ARG(QString, QStringLiteral("Advanced.qml")), Q_ARG(QVariantMap, {})));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
    QVERIFY(QTest::qWaitForWindowActive(win));
    QQuickItem *sub = m_shell->host()->subPage(0);
    QVERIFY(sub);
    sub->forceActiveFocus();
    QTRY_VERIFY(win->activeFocusItem() && (win->activeFocusItem() == sub || sub->isAncestorOf(win->activeFocusItem())));
    QTest::keyClick(win, Qt::Key_F, Qt::ControlModifier);
    QObject *search = win->property("searchBox").value<QObject *>();
    QVERIFY(search);
    QTRY_VERIFY(search->property("hasFocus").toBool());
    QCOMPARE(m_shell->host()->depth(), 2);
    QVERIFY(QMetaObject::invokeMethod(module, "pop"));
    QTRY_COMPARE(win->property("pageDepth").toInt(), 1);
}

// So quando pedido: com DANOS_SETTINGS_SHOT_ACCESS=1 (a opcao "capturas" do workflow settings) e DANOS_SETTINGS_SHOT_DIR,
// grava uma captura offscreen da janela com cada pagina de Contas aberta (evidencia visual do PR, nao e a VM com 3D).
void TstAccountsHost::capturesThePagesWhenAskedTo()
{
    const QString dir = qEnvironmentVariable("DANOS_SETTINGS_SHOT_DIR");
    if (dir.isEmpty() || qEnvironmentVariable("DANOS_SETTINGS_SHOT_ACCESS") != QLatin1String("1")) {
        QSKIP("capturas nao pedidas (DANOS_SETTINGS_SHOT_ACCESS=1 e DANOS_SETTINGS_SHOT_DIR)");
    }
    requireRealSystem();
    QQuickWindow *win = openWindow(QStringLiteral("users"));
    QVERIFY(win);
    win->resize(1280, 720); // largura para a pagina principal e a subpagina lado a lado, como no systemsettings
    const auto save = [&](const QString &name) {
        QTest::qWait(500); // as imagens (fotos dos usuarios, tema do SDDM) carregam de forma assincrona
        const QImage shot = win->grabWindow();
        QVERIFY(!shot.isNull());
        QVERIFY2(shot.save(dir + QStringLiteral("/contas-") + name + QStringLiteral(".png")), qPrintable(name));
    };
    for (const char *page : {"users", "login-screen", "online-accounts"}) {
        QVERIFY2(m_shell->openPage(QString::fromLatin1(page)), page);
        QTRY_COMPARE(win->property("shownKind").toString(), QStringLiteral("kcm"));
        save(QString::fromLatin1(page));
        if (QByteArray(page) == "login-screen") {
            QVERIFY(QMetaObject::invokeMethod(m_shell->host()->module(), "push", Q_ARG(QString, QStringLiteral("Advanced.qml")), Q_ARG(QVariantMap, {})));
            QTRY_COMPARE(win->property("pageDepth").toInt(), 2);
            save(QStringLiteral("login-screen-comportamento"));
        }
    }
}

QTEST_MAIN(TstAccountsHost)
#include "tst_accountshost.moc"
