// SPDX-License-Identifier: MIT
#include "privacyhelper.h"

#include "dpkgstatus.h"

#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSet>
#include <cerrno>
#include <signal.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <vector>

namespace PrivacyHelper
{
namespace
{
bool matches(const QString &pattern, const QString &text)
{
    return QRegularExpression(pattern).match(text).hasMatch();
}

bool safeAbsolutePath(const QString &path)
{
    return matches(QStringLiteral("\\A/[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*\\z"), path) && !path.contains(QLatin1String(".."));
}

// De root e sem escrita de grupo ou de outros. `follow` false = nao segue link simbolico (o arquivo nao pode ser um).
bool rootOnly(const QString &path, bool follow, bool wantFile)
{
    struct stat st;
    const QByteArray p = path.toLocal8Bit();
    if ((follow ? ::stat(p.constData(), &st) : ::lstat(p.constData(), &st)) != 0) {
        return false;
    }
    if (wantFile ? !S_ISREG(st.st_mode) : !S_ISDIR(st.st_mode)) {
        return false;
    }
    return st.st_uid == 0 && (st.st_mode & (S_IWGRP | S_IWOTH)) == 0;
}

QString resolveProgram(const QStringList &dirs, const QString &name)
{
    for (const QString &dir : dirs) {
        const QFileInfo info(dir + QLatin1Char('/') + name);
        if (info.isFile() && info.isExecutable()) {
            return info.absoluteFilePath();
        }
    }
    return {};
}
} // namespace

QString argvProblem(const QStringList &argv, const QString &sedDir)
{
    if (argv.isEmpty()) {
        return QStringLiteral("comando vazio");
    }
    for (const QString &arg : argv) {
        if (arg.isEmpty() || arg.contains(QLatin1Char('\n')) || arg.contains(QLatin1Char('\r')) || arg.contains(QChar(0))) {
            return QStringLiteral("argumento vazio ou com quebra de linha");
        }
    }
    const QString &program = argv.first();
    if (program == QLatin1String("sed")) {
        // sed -i -e s/^CHAVE=.*/CHAVE=valor/ <arquivo em /etc>: so troca o valor de uma chave, sem flag que execute ou grave fora.
        static const QRegularExpression expr(QStringLiteral("\\As/\\^([A-Za-z_][A-Za-z0-9_]*)=\\.\\*/([A-Za-z_][A-Za-z0-9_]*)=(\"?)[A-Za-z0-9]*\\3/\\z"));
        if (argv.size() != 5 || argv.at(1) != QLatin1String("-i") || argv.at(2) != QLatin1String("-e")) {
            return QStringLiteral("sed fora do formato -i -e <expressao> <arquivo>");
        }
        const QRegularExpressionMatch m = expr.match(argv.at(3));
        if (!m.hasMatch() || m.captured(1) != m.captured(2)) {
            return QStringLiteral("expressao do sed fora do formato s/^CHAVE=.*/CHAVE=valor/");
        }
        if (!safeAbsolutePath(argv.at(4)) || !argv.at(4).startsWith(sedDir)) {
            return QStringLiteral("o sed so pode mexer em arquivo de /etc");
        }
        return {};
    }
    if (program == QLatin1String("systemctl")) {
        if (argv.size() < 3 || argv.size() > 6 || argv.at(1) != QLatin1String("mask")) {
            return QStringLiteral("systemctl so pode mascarar unidades");
        }
        for (int i = 2; i < argv.size(); ++i) {
            if (!matches(QStringLiteral("\\A[A-Za-z0-9_][A-Za-z0-9_.@-]*\\.(path|service|timer)\\z"), argv.at(i))) {
                return QStringLiteral("nome de unidade recusado: ") + argv.at(i);
            }
        }
        return {};
    }
    if (program == QLatin1String("pro")) {
        if (argv != QStringList{QStringLiteral("pro"), QStringLiteral("config"), QStringLiteral("set"), QStringLiteral("apt_news=false")}) {
            return QStringLiteral("pro so pode executar config set apt_news=false");
        }
        return {};
    }
    return QStringLiteral("programa fora da lista permitida: ") + program;
}

static bool parseActions(const Options &options, QList<Action> *actions, QString *error);

bool loadActions(const Options &options, QList<Action> *actions, QString *error)
{
    if (!parseActions(options, actions, error)) {
        actions->clear(); // falha fechada: nada parcial sai daqui
        return false;
    }
    return true;
}

static bool parseActions(const Options &options, QList<Action> *actions, QString *error)
{
    actions->clear();
    const QFileInfo info(options.collectorsFile);
    if (options.requireRootOwned && (!rootOnly(options.collectorsFile, false, true) || !rootOnly(info.absolutePath(), true, false))) {
        *error = QStringLiteral("o arquivo da lista ou a pasta dele nao e so de root");
        return false;
    }
    QFile f(options.collectorsFile);
    if (!f.open(QIODevice::ReadOnly)) {
        *error = QStringLiteral("nao consegui ler a lista");
        return false;
    }
    QJsonParseError parseError;
    const QJsonObject root = QJsonDocument::fromJson(f.readAll(), &parseError).object();
    if (parseError.error != QJsonParseError::NoError || root.value(QLatin1String("version")).toInt() != 1 || !root.value(QLatin1String("collectors")).isArray()) {
        *error = QStringLiteral("lista fora do esquema");
        return false;
    }
    QSet<QString> seen;
    for (const QJsonValue &entry : root.value(QLatin1String("collectors")).toArray()) {
        const QJsonObject obj = entry.toObject();
        const QString id = obj.value(QLatin1String("id")).toString();
        if (!matches(QStringLiteral("\\A[a-z0-9]+(-[a-z0-9]+)*\\z"), id) || seen.contains(id) || !obj.value(QLatin1String("needsAdmin")).isBool()) {
            *error = QStringLiteral("coletor com id ou needsAdmin invalido");
            return false;
        }
        seen.insert(id);
        if (!obj.value(QLatin1String("needsAdmin")).toBool()) {
            continue; // o usuario desliga estes com a conta dele
        }
        Action a;
        a.id = id;
        a.package = obj.value(QLatin1String("package")).toString();
        if (!matches(QStringLiteral("\\A[a-z0-9][a-z0-9+.-]+\\z"), a.package)) {
            *error = id + QStringLiteral(": pacote invalido");
            return false;
        }
        const QJsonValue disable = obj.value(QLatin1String("disable")).toObject().value(QLatin1String("argv"));
        if (!disable.isArray()) {
            *error = id + QStringLiteral(": sem comando");
            return false;
        }
        for (const QJsonValue &v : disable.toArray()) {
            if (!v.isString()) {
                *error = id + QStringLiteral(": argumento que nao e texto");
                return false;
            }
            a.argv << v.toString();
        }
        const QString problem = argvProblem(a.argv, options.sedDir);
        if (!problem.isEmpty()) {
            *error = id + QStringLiteral(": ") + problem;
            return false;
        }
        const QJsonObject read = obj.value(QLatin1String("read")).toObject();
        for (const char *key : {"file", "fallbackFile"}) {
            if (read.contains(QLatin1String(key))) {
                const QString path = read.value(QLatin1String(key)).toString();
                if (!safeAbsolutePath(path)) {
                    *error = id + QStringLiteral(": caminho de leitura invalido");
                    return false;
                }
                a.readFiles << path;
            }
        }
        actions->append(a);
    }
    if (actions->isEmpty()) {
        *error = QStringLiteral("a lista nao tem coletor de administrador");
        return false;
    }
    return true;
}

QList<Outcome> apply(const QList<Action> &actions, const Options &options, const Runner &runner)
{
    QList<Outcome> out;
    for (const Action &a : actions) {
        Outcome o{a.id, QStringLiteral("failed")};
        // Defesa em profundidade: a lista ja foi validada, mas o comando e conferido de novo logo antes de rodar.
        if (!argvProblem(a.argv, options.sedDir).isEmpty()) {
            out << o;
            continue;
        }
        bool fileThere = false;
        for (const QString &path : a.readFiles) {
            fileThere = fileThere || QFileInfo::exists(path);
        }
        // Pacote que nao esta instalado e sem arquivo de configuracao: nada a desligar (e nada a mascarar sem necessidade).
        if (DpkgStatus::query(options.dpkgStatus, a.package) == DpkgStatus::Package::NotInstalled && !fileThere) {
            o.status = QStringLiteral("absent");
            out << o;
            continue;
        }
        const QString program = resolveProgram(options.programDirs, a.argv.first());
        bool allowed = !program.isEmpty();
        if (allowed && a.argv.first() == QLatin1String("sed")) {
            // sed -i troca o arquivo por outro: so em arquivo comum (nunca link simbolico) e, em producao, de root.
            const QFileInfo target(a.argv.last());
            allowed = target.isFile() && !target.isSymLink() && (!options.requireRootOwned || target.ownerId() == 0);
        }
        if (allowed && runner(program, a.argv.mid(1), options.timeoutMs) == 0) {
            o.status = QStringLiteral("ok");
        }
        out << o;
    }
    return out;
}

int run(int argc, const Options &options, const Runner &runner, std::FILE *out, std::FILE *err)
{
    if (argc != 1) {
        std::fputs("danos-privacy-disable: nao aceita argumentos\n", err);
        return 2;
    }
    QList<Action> actions;
    QString error;
    if (!loadActions(options, &actions, &error)) {
        std::fprintf(err, "danos-privacy-disable: lista recusada: %s\n", qPrintable(error));
        return 2;
    }
    bool failed = false;
    for (const Outcome &o : apply(actions, options, runner)) {
        std::fprintf(out, "%s=%s\n", qPrintable(o.id), qPrintable(o.status));
        failed = failed || o.status == QLatin1String("failed");
    }
    std::fflush(out);
    return failed ? 1 : 0;
}

Runner systemRunner()
{
    return [](const QString &program, const QStringList &args, int timeoutMs) -> int {
        std::vector<QByteArray> storage;
        storage.push_back(program.toLocal8Bit());
        for (const QString &arg : args) {
            storage.push_back(arg.toLocal8Bit());
        }
        std::vector<char *> argv;
        for (QByteArray &s : storage) {
            argv.push_back(s.data());
        }
        argv.push_back(nullptr);
        // Ambiente proprio: nada do que o processo que chamou deixou na heranca chega ao comando.
        static char path[] = "PATH=/usr/sbin:/usr/bin:/sbin:/bin";
        static char locale[] = "LC_ALL=C";
        static char home[] = "HOME=/root";
        char *const envp[] = {path, locale, home, nullptr};

        const pid_t pid = ::fork();
        if (pid < 0) {
            return -1;
        }
        if (pid == 0) {
            const int fd = ::open("/dev/null", O_RDWR);
            if (fd >= 0) {
                ::dup2(fd, 0);
                ::dup2(fd, 1);
                ::dup2(fd, 2);
                if (fd > 2) {
                    ::close(fd);
                }
            }
            ::execve(argv.front(), argv.data(), envp);
            ::_exit(127);
        }
        QElapsedTimer timer;
        timer.start();
        for (;;) {
            int status = 0;
            const pid_t r = ::waitpid(pid, &status, WNOHANG);
            if (r == pid) {
                return WIFEXITED(status) ? WEXITSTATUS(status) : -1;
            }
            if (r < 0 && errno != EINTR) {
                return -1;
            }
            if (timer.elapsed() > timeoutMs) {
                ::kill(pid, SIGKILL);
                ::waitpid(pid, &status, 0);
                return -1;
            }
            ::usleep(20000);
        }
    };
}
} // namespace PrivacyHelper
