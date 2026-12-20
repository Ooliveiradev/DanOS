// SPDX-License-Identifier: MIT
// Paginas de Contas (CF31, #158), em `offscreen`: o catalogo de producao e os plugins REAIS kcm_users e kcm_kaccounts
// (kaccounts-integration) e kcm_sddm (kde-config-sddm), com o AccountsService, o polkit e o helper do KAuth reais rodando
// no barramento do SISTEMA do conteiner do CI (scripts/build-settings.sh). Os testes que mexem no sistema rodam so
// quando DANOS_SETTINGS_ACCOUNTS_REAL=1 e o processo NAO e administrador (UID diferente de 0): o conteiner os executa
// como o usuario comum `alice`, com uma regra do polkit so para o kcm_sddm. Fora disso (a execucao geral do ctest, como
// root, ou a maquina de quem desenvolve) eles sao pulados e nada em /etc e tocado.
#include "catalog.h"
#include "modulehost.h"
#include "shell.h"

#include <KLocalizedContext>
#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QAbstractItemModel>
#include <QFile>
#include <QMetaMethod>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlEngine>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <memory>
#include <unistd.h>

namespace
{
QStringList g_messages;
QtMessageHandler g_previous = nullptr;

void collect(QtMsgType type, const QMessageLogContext &context, const QString &message)
{
    if (type != QtDebugMsg && type != QtInfoMsg) {
        g_messages << message;
    }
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
    void usersObjectProbe();
    void onlineAccountsOpensWithoutPendingChange();
    void automaticLoginIsWrittenAndRemovedAndReadBackIndependently();

private:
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

// SONDA PROVISORIA: o que o objeto de usuario do kcm_users expoe (para o teste da senha).
void TstAccountsHost::usersObjectProbe()
{
    requireRealSystem();
    QQmlEngine engine;
    ModuleHost host(&engine);
    QVERIFY(host.open(QStringLiteral("kcm_users")));
    auto *model = host.module()->property("userModel").value<QAbstractItemModel *>();
    QVERIFY(model);
    QObject *const objects[] = {host.module(), model};
    for (QObject *o : objects) {
        const QMetaObject *mo = o->metaObject();
        QStringList m;
        for (int i = mo->methodOffset(); i < mo->methodCount(); ++i) {
            m << QString::fromLatin1(mo->method(i).methodSignature());
        }
        fprintf(stderr, "PROBE object %s methods %s\n", mo->className(), qPrintable(m.join(QLatin1Char(';'))));
    }
    QStringList roles;
    const auto names = model->roleNames();
    for (auto it = names.cbegin(); it != names.cend(); ++it) {
        roles << QString::number(it.key()) + QLatin1Char('=') + QString::fromLatin1(it.value());
    }
    fprintf(stderr, "PROBE roles %s\n", qPrintable(roles.join(QLatin1Char(','))));
    for (int row = 0; row < model->rowCount(); ++row) {
        for (auto it = names.cbegin(); it != names.cend(); ++it) {
            const QVariant v = model->index(row, 0).data(it.key());
            QObject *o = v.value<QObject *>();
            fprintf(stderr, "PROBE row %d role %s -> %s class=%s\n", row, it.value().constData(), qPrintable(v.toString()), o ? o->metaObject()->className() : "-");
            if (o) {
                const QMetaObject *mo = o->metaObject();
                QStringList m;
                for (int i = mo->methodOffset(); i < mo->methodCount(); ++i) {
                    m << QString::fromLatin1(mo->method(i).methodSignature());
                }
                QStringList p;
                for (int i = mo->propertyOffset(); i < mo->propertyCount(); ++i) {
                    p << QString::fromLatin1(mo->property(i).name());
                }
                fprintf(stderr, "PROBE   methods %s\nPROBE   props %s\n", qPrintable(m.join(QLatin1Char(';'))), qPrintable(p.join(QLatin1Char(','))));
            }
        }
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

QTEST_MAIN(TstAccountsHost)
#include "tst_accountshost.moc"
