// SPDX-License-Identifier: MIT
// Testes do auxiliar privilegiado do "Desligar tudo" (CF18, #142) e da acao polkit dele. O auxiliar e uma fronteira de
// privilegio, entao os testes tratam a entrada como hostil: so formatos fechados de comando, falha fechada, nenhum argumento,
// ambiente limpo. Nada aqui roda como root nem toca no sistema: o executor e um falso (stub) e as pastas sao temporarias.
// O executor de verdade (fork e execve) e testado com scripts proprios. Sem rede.
#include "privacybackend.h"
#include "privacyhelper.h"

#include <QDir>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QProcess>
#include <QTemporaryDir>
#include <QTest>
#include <QXmlStreamReader>
#include <cstdio>
#include <memory>
#include <unistd.h>

using namespace PrivacyHelper;

namespace
{
bool writeFile(const QString &path, const QByteArray &data, bool executable = false)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return false;
    }
    f.write(data);
    f.close();
    QFile::setPermissions(path, executable ? (QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner) : (QFile::ReadOwner | QFile::WriteOwner));
    return true;
}

QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

QString entry(const QString &id, bool admin, const QString &package, const QString &read, const QString &disableArgv)
{
    return QStringLiteral(R"({"id": "%1", "package": "%2", "needsAdmin": %3, "read": %4, "disable": {"argv": %5}})")
        .arg(id, package, admin ? QStringLiteral("true") : QStringLiteral("false"), read, disableArgv);
}

QString document(const QStringList &entries)
{
    return QStringLiteral(R"({"version": 1, "collectors": [%1]})").arg(entries.join(QLatin1Char(',')));
}

QString slurp(std::FILE *f)
{
    std::fflush(f);
    std::rewind(f);
    QByteArray out;
    char buf[256];
    while (std::fgets(buf, sizeof buf, f)) {
        out += buf;
    }
    return QString::fromUtf8(out);
}
} // namespace

class TstPrivacyHelper : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void init();

    void theRealListYieldsOnlyAdministratorCollectorsWithAllowedCommands();
    void allowedCommands_data();
    void allowedCommands();
    void refusedCommands_data();
    void refusedCommands();
    void listsOutsideTheSchemaAreRefused_data();
    void listsOutsideTheSchemaAreRefused();
    void collectorsWithoutAdministratorAreNeverRun();
    void aListThatTheUserCouldChangeIsRefused();
    void appliesEachCommandWithTheResolvedProgram();
    void absentPackagesAreSkippedUnlessTheyLeftAFile();
    void sedOnlyTouchesRegularFiles();
    void aCommandThatBecomesInvalidIsNotRun();
    void runRefusesAnyArgument();
    void runPrintsOneLinePerCollectorAndTheExitCode();
    void runRefusesAnInvalidListAndRunsNothing();
    void systemRunnerPassesArgumentsLiterallyWithACleanEnvironment();
    void systemRunnerReturnsTheExitCodeAndStopsHangingPrograms();
    void theBinaryRefusesArguments();
    void thePolicyIsAnAdministratorActionWithKeep();

private:
    QString dir() const { return m_dir->path(); }
    Options options() const
    {
        Options o;
        o.collectorsFile = dir() + QStringLiteral("/coletores.json");
        o.dpkgStatus = dir() + QStringLiteral("/dpkg-status");
        o.programDirs = {dir() + QStringLiteral("/bin")};
        o.sedDir = dir() + QStringLiteral("/etc/");
        o.requireRootOwned = false;
        o.timeoutMs = 2000;
        return o;
    }
    QString unitEntry(const QString &id, const QString &package, const QString &unit) const
    {
        return entry(id, true, package, QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "%1"], "on": ["enabled"], "off": ["disabled"]})").arg(unit),
                     QStringLiteral(R"(["systemctl", "mask", "%1"])").arg(unit));
    }
    Runner recorder(QList<QStringList> *calls, int code = 0) const
    {
        return [calls, code](const QString &program, const QStringList &args, int) {
            calls->append(QStringList{program} + args);
            return code;
        };
    }

    std::unique_ptr<QTemporaryDir> m_dir;
};

void TstPrivacyHelper::init()
{
    m_dir = std::make_unique<QTemporaryDir>();
    QVERIFY(m_dir->isValid());
    QVERIFY(QDir().mkpath(dir() + QStringLiteral("/bin")));
    QVERIFY(QDir().mkpath(dir() + QStringLiteral("/etc")));
    for (const char *name : {"systemctl", "sed", "pro"}) {
        QVERIFY(writeFile(dir() + QStringLiteral("/bin/") + QLatin1String(name), "", true));
    }
    QVERIFY(writeFile(dir() + QStringLiteral("/dpkg-status"), "Package: fakepkg\nStatus: install ok installed\n\nPackage: gone\nStatus: deinstall ok config-files\n\n"));
}

void TstPrivacyHelper::theRealListYieldsOnlyAdministratorCollectorsWithAllowedCommands()
{
    Options o = options();
    o.collectorsFile = QStringLiteral(COLLECTORS_FILE);
    o.sedDir = QStringLiteral("/etc/");
    QList<Action> actions;
    QString error;
    QVERIFY2(loadActions(o, &actions, &error), qPrintable(error));
    QStringList ids;
    for (const Action &a : actions) {
        ids << a.id;
        QVERIFY2(argvProblem(a.argv).isEmpty(), qPrintable(a.id));
    }
    QCOMPARE(ids, (QStringList{QStringLiteral("apport"), QStringLiteral("whoopsie"), QStringLiteral("popularity-contest"), QStringLiteral("motd-news"),
                               QStringLiteral("apt-news"), QStringLiteral("release-check")}));
}

void TstPrivacyHelper::allowedCommands_data()
{
    QTest::addColumn<QStringList>("argv");
    QTest::newRow("sed key") << QStringList{"sed", "-i", "-e", "s/^enabled=.*/enabled=0/", "/etc/default/apport"};
    QTest::newRow("sed quoted value") << QStringList{"sed", "-i", "-e", "s/^PARTICIPATE=.*/PARTICIPATE=\"no\"/", "/etc/popularity-contest.conf"};
    QTest::newRow("mask two units") << QStringList{"systemctl", "mask", "whoopsie.path", "whoopsie.service"};
    QTest::newRow("mask a timer") << QStringList{"systemctl", "mask", "update-notifier-motd.timer"};
    QTest::newRow("pro") << QStringList{"pro", "config", "set", "apt_news=false"};
}

void TstPrivacyHelper::allowedCommands()
{
    QFETCH(QStringList, argv);
    QCOMPARE(argvProblem(argv), QString());
}

void TstPrivacyHelper::refusedCommands_data()
{
    QTest::addColumn<QStringList>("argv");
    QTest::newRow("empty") << QStringList{};
    QTest::newRow("shell") << QStringList{"sh", "-c", "id"};
    QTest::newRow("program with a path") << QStringList{"/usr/bin/systemctl", "mask", "a.timer"};
    QTest::newRow("launcher") << QStringList{"env", "systemctl", "mask", "a.timer"};
    QTest::newRow("sed with another flag") << QStringList{"sed", "-n", "-e", "s/^a=.*/a=0/", "/etc/x"};
    QTest::newRow("sed with a second flag") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=0/", "-e", "w /etc/shadow", "/etc/x"};
    QTest::newRow("sed with the e flag") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=0/e", "/etc/x"};
    QTest::newRow("sed that runs a command") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=$(id)/", "/etc/x"};
    QTest::newRow("sed with another key") << QStringList{"sed", "-i", "-e", "s/^a=.*/b=0/", "/etc/x"};
    QTest::newRow("sed free pattern") << QStringList{"sed", "-i", "-e", "s/.*//", "/etc/x"};
    QTest::newRow("sed outside etc") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=0/", "/home/user/x"};
    QTest::newRow("sed with dots") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=0/", "/etc/../root/x"};
    QTest::newRow("sed relative") << QStringList{"sed", "-i", "-e", "s/^a=.*/a=0/", "etc/x"};
    QTest::newRow("systemctl start") << QStringList{"systemctl", "start", "a.service"};
    QTest::newRow("systemctl mask --now") << QStringList{"systemctl", "mask", "--now", "a.service"};
    QTest::newRow("systemctl no unit") << QStringList{"systemctl", "mask"};
    QTest::newRow("unit with a path") << QStringList{"systemctl", "mask", "../a.service"};
    QTest::newRow("unit of another type") << QStringList{"systemctl", "mask", "a.socket"};
    QTest::newRow("unit with a space") << QStringList{"systemctl", "mask", "a b.service"};
    QTest::newRow("too many units") << QStringList{"systemctl", "mask", "a.service", "b.service", "c.service", "d.service", "e.service"};
    QTest::newRow("pro another setting") << QStringList{"pro", "config", "set", "http_proxy=x"};
    QTest::newRow("pro enable") << QStringList{"pro", "config", "set", "apt_news=true"};
    QTest::newRow("pro attach") << QStringList{"pro", "attach", "token"};
    QTest::newRow("pro extra argument") << QStringList{"pro", "config", "set", "apt_news=false", "x"};
    QTest::newRow("newline in an argument") << QStringList{"systemctl", "mask", "a.service\nb.service"};
    QTest::newRow("empty argument") << QStringList{"systemctl", "mask", ""};
    QTest::newRow("kwriteconfig6") << QStringList{"kwriteconfig6", "--key", "x", "0"};
}

void TstPrivacyHelper::refusedCommands()
{
    QFETCH(QStringList, argv);
    QVERIFY(!argvProblem(argv).isEmpty());
}

void TstPrivacyHelper::listsOutsideTheSchemaAreRefused_data()
{
    QTest::addColumn<QString>("json");
    const QString read = QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "a.timer"], "on": ["enabled"], "off": ["disabled"]})");
    QTest::newRow("not json") << QStringLiteral("nope");
    QTest::newRow("wrong version") << QStringLiteral(R"({"version": 2, "collectors": []})");
    QTest::newRow("no administrator collector") << document({entry(QStringLiteral("a"), false, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["sh", "-c", "x"])"))});
    QTest::newRow("a refused command stops everything") << document({unitEntry(QStringLiteral("good"), QStringLiteral("fakepkg"), QStringLiteral("a.timer")),
                                                                    entry(QStringLiteral("bad"), true, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["sh", "-c", "x"])"))});
    QTest::newRow("id with a trailing newline") << document({entry(QStringLiteral("a\n"), true, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["systemctl", "mask", "a.timer"])"))});
    QTest::newRow("package with a trailing newline") << document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg\n"), QStringLiteral("a.timer"))});
    QTest::newRow("id with a path") << document({entry(QStringLiteral("../x"), true, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["systemctl", "mask", "a.timer"])"))});
    QTest::newRow("repeated id") << document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer")), unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("b.timer"))});
    QTest::newRow("package with a flag") << document({unitEntry(QStringLiteral("a"), QStringLiteral("-x"), QStringLiteral("a.timer"))});
    QTest::newRow("needsAdmin as text") << QStringLiteral(R"({"version": 1, "collectors": [{"id": "a", "package": "p", "needsAdmin": "true"}]})");
    QTest::newRow("command as text") << document({entry(QStringLiteral("a"), true, QStringLiteral("fakepkg"), read, QStringLiteral(R"("systemctl mask a.timer")"))});
    QTest::newRow("argument that is not text") << document({entry(QStringLiteral("a"), true, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["systemctl", "mask", 3])"))});
    QTest::newRow("read file with dots") << document({entry(QStringLiteral("a"), true, QStringLiteral("fakepkg"), QStringLiteral(R"({"file": "/etc/../x", "key": "k"})"), QStringLiteral(R"(["systemctl", "mask", "a.timer"])"))});
}

void TstPrivacyHelper::listsOutsideTheSchemaAreRefused()
{
    QFETCH(QString, json);
    QVERIFY(writeFile(options().collectorsFile, json.toUtf8()));
    QList<Action> actions;
    QString error;
    QVERIFY(!loadActions(options(), &actions, &error));
    QVERIFY(!error.isEmpty());
    QVERIFY(actions.isEmpty());
}

void TstPrivacyHelper::collectorsWithoutAdministratorAreNeverRun()
{
    const QString read = QStringLiteral(R"({"argv": ["kreadconfig6", "--key", "k"], "on": ["1"], "off": ["0"]})");
    QVERIFY(writeFile(options().collectorsFile,
                      document({entry(QStringLiteral("user"), false, QStringLiteral("fakepkg"), read, QStringLiteral(R"(["kwriteconfig6", "--key", "k", "0"])")),
                                unitEntry(QStringLiteral("admin"), QStringLiteral("fakepkg"), QStringLiteral("a.timer"))})
                          .toUtf8()));
    QList<Action> actions;
    QString error;
    QVERIFY2(loadActions(options(), &actions, &error), qPrintable(error));
    QCOMPARE(actions.size(), 1);
    QCOMPARE(actions.first().id, QStringLiteral("admin"));
}

// Em producao o auxiliar so le uma lista que o usuario nao pode ter mudado: arquivo gravavel por outros, link simbolico ou
// pasta gravavel por outros sao recusados (a conferencia do dono root vale na producao; aqui o que se testa e o que vale sempre).
void TstPrivacyHelper::aListThatTheUserCouldChangeIsRefused()
{
    Options o = options();
    o.requireRootOwned = true;
    const QString good = document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer"))});
    QList<Action> actions;
    QString error;

    QVERIFY(writeFile(o.collectorsFile, good.toUtf8()));
    QFile::setPermissions(o.collectorsFile, QFile::ReadOwner | QFile::WriteOwner | QFile::ReadOther | QFile::WriteOther);
    QVERIFY(!loadActions(o, &actions, &error));
    QVERIFY(error.contains(QStringLiteral("root")));

    const QString real = dir() + QStringLiteral("/real.json");
    QVERIFY(writeFile(real, good.toUtf8()));
    QVERIFY(QFile::remove(o.collectorsFile));
    QVERIFY(QFile::link(real, o.collectorsFile));
    QVERIFY(!loadActions(o, &actions, &error));
    QVERIFY(actions.isEmpty());
}

void TstPrivacyHelper::appliesEachCommandWithTheResolvedProgram()
{
    QVERIFY(writeFile(options().collectorsFile,
                      document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer")),
                                unitEntry(QStringLiteral("b"), QStringLiteral("fakepkg"), QStringLiteral("b.timer"))})
                          .toUtf8()));
    QList<Action> actions;
    QString error;
    QVERIFY2(loadActions(options(), &actions, &error), qPrintable(error));

    QList<QStringList> calls;
    QList<Outcome> out = apply(actions, options(), recorder(&calls));
    QCOMPARE(out.size(), 2);
    QCOMPARE(out.at(0).status, QStringLiteral("ok"));
    // O programa vem da pasta fixa de programas, nunca do PATH, e os argumentos sao exatamente os da lista.
    QCOMPARE(calls.at(0), (QStringList{dir() + QStringLiteral("/bin/systemctl"), QStringLiteral("mask"), QStringLiteral("a.timer")}));
    QCOMPARE(calls.at(1), (QStringList{dir() + QStringLiteral("/bin/systemctl"), QStringLiteral("mask"), QStringLiteral("b.timer")}));

    calls.clear();
    out = apply(actions, options(), recorder(&calls, 1));
    QCOMPARE(out.at(0).status, QStringLiteral("failed"));

    // Programa que nao esta nas pastas do sistema: falha, sem executar nada.
    calls.clear();
    Options noPrograms = options();
    noPrograms.programDirs = {dir() + QStringLiteral("/vazio")};
    out = apply(actions, noPrograms, recorder(&calls));
    QCOMPARE(out.at(0).status, QStringLiteral("failed"));
    QVERIFY(calls.isEmpty());
}

void TstPrivacyHelper::absentPackagesAreSkippedUnlessTheyLeftAFile()
{
    const QString file = dir() + QStringLiteral("/leftover");
    QVERIFY(writeFile(file, "x"));
    const QString readFile = QStringLiteral(R"({"file": "%1", "key": "k", "on": ["1"], "off": ["0"]})").arg(file);
    QVERIFY(writeFile(options().collectorsFile,
                      document({unitEntry(QStringLiteral("gone"), QStringLiteral("gone"), QStringLiteral("a.timer")),
                                entry(QStringLiteral("leftover"), true, QStringLiteral("gone"), readFile, QStringLiteral(R"(["systemctl", "mask", "b.timer"])"))})
                          .toUtf8()));
    QList<Action> actions;
    QString error;
    QVERIFY2(loadActions(options(), &actions, &error), qPrintable(error));
    QList<QStringList> calls;
    const QList<Outcome> out = apply(actions, options(), recorder(&calls));
    QCOMPARE(out.at(0).status, QStringLiteral("absent"));
    QCOMPARE(out.at(1).status, QStringLiteral("ok"));
    QCOMPARE(calls.size(), 1);
}

void TstPrivacyHelper::sedOnlyTouchesRegularFiles()
{
    const QString etc = dir() + QStringLiteral("/etc/");
    const QString regular = etc + QStringLiteral("regular");
    const QString linked = etc + QStringLiteral("linked");
    QVERIFY(writeFile(regular, "enabled=1\n"));
    QVERIFY(QFile::link(regular, linked));
    auto action = [&](const QString &id, const QString &target) {
        return Action{id, QStringLiteral("fakepkg"), {QStringLiteral("sed"), QStringLiteral("-i"), QStringLiteral("-e"), QStringLiteral("s/^enabled=.*/enabled=0/"), target}, {}};
    };
    QList<QStringList> calls;
    const QList<Outcome> out = apply({action(QStringLiteral("regular"), regular), action(QStringLiteral("linked"), linked), action(QStringLiteral("missing"), etc + QStringLiteral("nada"))},
                                     options(), recorder(&calls));
    QCOMPARE(out.at(0).status, QStringLiteral("ok"));
    QCOMPARE(out.at(1).status, QStringLiteral("failed"));
    QCOMPARE(out.at(2).status, QStringLiteral("failed"));
    QCOMPARE(calls.size(), 1);
}

void TstPrivacyHelper::aCommandThatBecomesInvalidIsNotRun()
{
    QList<QStringList> calls;
    const QList<Outcome> out = apply({Action{QStringLiteral("x"), QStringLiteral("fakepkg"), {QStringLiteral("systemctl"), QStringLiteral("start"), QStringLiteral("a.service")}, {}}},
                                     options(), recorder(&calls));
    QCOMPARE(out.first().status, QStringLiteral("failed"));
    QVERIFY(calls.isEmpty());
}

void TstPrivacyHelper::runRefusesAnyArgument()
{
    QVERIFY(writeFile(options().collectorsFile, document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer"))}).toUtf8()));
    QList<QStringList> calls;
    std::FILE *out = std::tmpfile();
    std::FILE *err = std::tmpfile();
    QCOMPARE(run(2, options(), recorder(&calls), out, err), 2);
    QCOMPARE(run(7, options(), recorder(&calls), out, err), 2);
    QVERIFY(calls.isEmpty());
    QVERIFY(slurp(out).isEmpty());
    QVERIFY(!slurp(err).isEmpty());
    std::fclose(out);
    std::fclose(err);
}

void TstPrivacyHelper::runPrintsOneLinePerCollectorAndTheExitCode()
{
    QVERIFY(writeFile(options().collectorsFile,
                      document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer")),
                                unitEntry(QStringLiteral("gone"), QStringLiteral("gone"), QStringLiteral("g.timer")),
                                unitEntry(QStringLiteral("b"), QStringLiteral("fakepkg"), QStringLiteral("b.timer"))})
                          .toUtf8()));
    std::FILE *out = std::tmpfile();
    std::FILE *err = std::tmpfile();
    QList<QStringList> calls;
    QCOMPARE(run(1, options(), recorder(&calls), out, err), 0);
    QCOMPARE(slurp(out), QStringLiteral("a=ok\ngone=absent\nb=ok\n"));
    std::fclose(out);

    out = std::tmpfile();
    QCOMPARE(run(1, options(), recorder(&calls, 1), out, err), 1);
    QCOMPARE(slurp(out), QStringLiteral("a=failed\ngone=absent\nb=failed\n"));
    std::fclose(out);
    std::fclose(err);
}

void TstPrivacyHelper::runRefusesAnInvalidListAndRunsNothing()
{
    QVERIFY(writeFile(options().collectorsFile,
                      document({unitEntry(QStringLiteral("a"), QStringLiteral("fakepkg"), QStringLiteral("a.timer")),
                                entry(QStringLiteral("evil"), true, QStringLiteral("fakepkg"),
                                      QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "b.timer"], "on": ["enabled"], "off": ["disabled"]})"),
                                      QStringLiteral(R"(["sh", "-c", "id"])"))})
                          .toUtf8()));
    std::FILE *out = std::tmpfile();
    std::FILE *err = std::tmpfile();
    QList<QStringList> calls;
    QCOMPARE(run(1, options(), recorder(&calls), out, err), 2);
    QVERIFY(calls.isEmpty());
    QVERIFY(slurp(out).isEmpty());
    QVERIFY(slurp(err).contains(QStringLiteral("recusada")));
    std::fclose(out);
    std::fclose(err);
}

void TstPrivacyHelper::systemRunnerPassesArgumentsLiterallyWithACleanEnvironment()
{
    const QString script = dir() + QStringLiteral("/dump");
    QVERIFY(writeFile(script, "#!/bin/sh\nprintf '%s\\n' \"$@\" > \"${0%/*}/args.txt\"\nenv > \"${0%/*}/env.txt\"\n", true));
    qputenv("DANOS_TEST_SECRET", "segredo");
    qputenv("LD_PRELOAD", "/tmp/x.so");
    const int rc = systemRunner()(script, {QStringLiteral("a b"), QStringLiteral("$(touch %1/PWNED)").arg(dir()), QStringLiteral(";|&")}, 5000);
    qunsetenv("DANOS_TEST_SECRET");
    qunsetenv("LD_PRELOAD");
    QCOMPARE(rc, 0);
    QCOMPARE(QString::fromUtf8(readAll(dir() + QStringLiteral("/args.txt"))), QStringLiteral("a b\n$(touch %1/PWNED)\n;|&\n").arg(dir()));
    QVERIFY(!QFileInfo::exists(dir() + QStringLiteral("/PWNED")));
    const QString env = QString::fromUtf8(readAll(dir() + QStringLiteral("/env.txt")));
    QVERIFY(!env.contains(QStringLiteral("DANOS_TEST_SECRET")));
    QVERIFY(!env.contains(QStringLiteral("LD_PRELOAD")));
    QVERIFY(env.contains(QStringLiteral("PATH=/usr/sbin:/usr/bin:/sbin:/bin")));
    QVERIFY(env.contains(QStringLiteral("LC_ALL=C")));
}

void TstPrivacyHelper::systemRunnerReturnsTheExitCodeAndStopsHangingPrograms()
{
    const QString three = dir() + QStringLiteral("/three");
    QVERIFY(writeFile(three, "#!/bin/sh\nexit 3\n", true));
    QCOMPARE(systemRunner()(three, {}, 5000), 3);
    QVERIFY(systemRunner()(dir() + QStringLiteral("/nao-existe"), {}, 5000) != 0);
    const QString hang = dir() + QStringLiteral("/hang");
    QVERIFY(writeFile(hang, "#!/bin/sh\nexec /bin/sleep 20\n", true));
    QElapsedTimer timer;
    timer.start();
    QCOMPARE(systemRunner()(hang, {}, 300), -1);
    QVERIFY2(timer.elapsed() < 5000, "o programa travado nao foi morto");
}

// O executavel de verdade (sem Qt Application): recusa argumento antes de qualquer coisa. Sem argumento e como administrador ele
// agiria no sistema, por isso so se testa esse caso quando nao se e root.
void TstPrivacyHelper::theBinaryRefusesArguments()
{
    QProcess p;
    p.start(QStringLiteral(HELPER_EXE), {QStringLiteral("--qualquer-coisa")});
    QVERIFY(p.waitForFinished(10000));
    QCOMPARE(p.exitCode(), 2);
    QVERIFY(p.readAllStandardOutput().isEmpty());
    if (::geteuid() != 0) {
        QProcess q;
        q.start(QStringLiteral(HELPER_EXE), {});
        QVERIFY(q.waitForFinished(10000));
        QCOMPARE(q.exitCode(), 2);
        QVERIFY(q.readAllStandardOutput().isEmpty());
        QVERIFY(QString::fromUtf8(q.readAllStandardError()).contains(QStringLiteral("administrador")));
    }
}

// A acao polkit: administrador com senha (auth_admin_keep) em todos os contextos, o caminho do auxiliar e o mesmo que o backend
// usa, e nenhuma resposta "yes" que dispense a senha.
void TstPrivacyHelper::thePolicyIsAnAdministratorActionWithKeep()
{
    const QByteArray xml = readAll(QStringLiteral(POLICY_FILE));
    QVERIFY(!xml.isEmpty());
    QVERIFY(!xml.contains("@DANOS"));
    QVERIFY(!xml.contains(">yes<"));
    QVERIFY(!xml.contains(">auth_self"));
    QXmlStreamReader reader(xml);
    QStringList actions;
    QHash<QString, QString> defaults;
    QHash<QString, QString> annotations;
    QStringList languages;
    while (!reader.atEnd()) {
        reader.readNext();
        if (!reader.isStartElement()) {
            continue;
        }
        const QString name = reader.name().toString();
        if (name == QLatin1String("action")) {
            actions << reader.attributes().value(QStringLiteral("id")).toString();
        } else if (name == QLatin1String("annotate")) {
            const QString key = reader.attributes().value(QStringLiteral("key")).toString();
            annotations.insert(key, reader.readElementText());
        } else if (name == QLatin1String("allow_any") || name == QLatin1String("allow_inactive") || name == QLatin1String("allow_active")) {
            defaults.insert(name, reader.readElementText());
        } else if (name == QLatin1String("message") || name == QLatin1String("description")) {
            languages << reader.attributes().value(QStringLiteral("xml:lang")).toString() + QLatin1Char('/') + name;
        }
    }
    QVERIFY2(!reader.hasError(), qPrintable(reader.errorString()));
    QCOMPARE(actions, (QStringList{QStringLiteral("org.danos.settings.privacy.disable-collectors")}));
    QCOMPARE(defaults.size(), 3);
    // Administrador com senha so na sessao ativa e local; sessao remota ou inativa nao pode.
    QCOMPARE(defaults.value(QStringLiteral("allow_active")), QStringLiteral("auth_admin_keep"));
    QCOMPARE(defaults.value(QStringLiteral("allow_any")), QStringLiteral("no"));
    QCOMPARE(defaults.value(QStringLiteral("allow_inactive")), QStringLiteral("no"));
    // So o auxiliar, e o mesmo caminho que o backend passa ao pkexec.
    QCOMPARE(annotations.value(QStringLiteral("org.freedesktop.policykit.exec.path")), QStringLiteral(HELPER_PATH));
    QCOMPARE(PrivacyBackend::defaultConfig().helper, QStringLiteral(HELPER_PATH));
    // Texto em ingles e em pt-BR.
    for (const char *key : {"/message", "/description", "pt_BR/message", "pt_BR/description"}) {
        QVERIFY2(languages.contains(QLatin1String(key)), key);
    }
}

QTEST_MAIN(TstPrivacyHelper)
#include "tst_privacyhelper.moc"
