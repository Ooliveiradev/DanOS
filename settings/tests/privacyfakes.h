// SPDX-License-Identifier: MIT
// Coletores FALSOS para os testes da pagina Privacidade (CF18, #142): programas de teste (scripts) numa pasta que vira o PATH,
// arquivos numa pasta temporaria, um dpkg/status de mentira e um pkexec de mentira. Nada toca no sistema nem na rede.
#pragma once

#include "privacybackend.h"

#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QStringList>
#include <QTemporaryDir>
#include <QtGlobal>

namespace PrivacyFakes
{
inline bool writeFile(const QString &path, const QByteArray &data, bool executable = false)
{
    QFile f(path);
    if (!f.open(QIODevice::WriteOnly)) {
        return false;
    }
    f.write(data);
    f.close();
    if (executable) {
        QFile::setPermissions(path, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    }
    return true;
}

inline QByteArray readAll(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
}

// Uma entrada do coletores.json de teste.
inline QString collector(const QString &id, bool admin, const QString &package, const QString &read, const QString &disable)
{
    return QStringLiteral(R"({"id": "%1", "name": {"pt-BR": "Nome %1", "en-US": "Name %1"}, "sends": {"pt-BR": "Envia %1", "en-US": "Sends %1"},
        "package": "%2", "isoDefault": "off", "needsAdmin": %3, "read": %4, "disable": {"argv": %5}})")
        .arg(id, package, admin ? QStringLiteral("true") : QStringLiteral("false"), read, disable);
}

inline QString document(const QStringList &entries)
{
    return QStringLiteral(R"({"version": 1, "collectors": [%1]})").arg(entries.join(QLatin1Char(',')));
}

// A pasta de teste com os programas falsos; o PATH e o FAKE_DIR valem enquanto o objeto existir.
class Environment
{
public:
    Environment()
    {
        if (!m_dir.isValid() || !QDir().mkpath(dir() + QStringLiteral("/bin"))) {
            qFatal("sem pasta temporaria");
        }
        m_savedPath = qgetenv("PATH");
        m_savedFakeDir = qgetenv("FAKE_DIR");
        const QString bin = dir() + QStringLiteral("/bin");
        // kreadconfig6, kwriteconfig6 e systemctl de teste: so builtins do sh (o PATH e so esta pasta). O que o kreadconfig6 imprime
        // e o conteudo de kc-<chave>; o systemctl, o de unit-<unidade> (e sai com 1 se nao for "enabled", como o de verdade).
        ok(writeFile(bin + QStringLiteral("/kreadconfig6"),
                     "#!/bin/sh\nprintf '%s\\n' \"$@\" > \"$FAKE_DIR/kc-args\"\n"
                     "if [ -e \"$FAKE_DIR/kc-hang\" ]; then exec /bin/sleep 20; fi\n"
                     "IFS= read -r line < \"$FAKE_DIR/kc-$2\" 2>/dev/null && printf '%s\\n' \"$line\"\nexit 0\n",
                     true));
        ok(writeFile(bin + QStringLiteral("/kwriteconfig6"), "#!/bin/sh\nprintf '%s\\n' \"$3\" > \"$FAKE_DIR/kc-$2\"\n", true));
        ok(writeFile(bin + QStringLiteral("/systemctl"),
                     "#!/bin/sh\nfor a in \"$@\"; do u=\"$a\"; done\n"
                     "if IFS= read -r line < \"$FAKE_DIR/unit-$u\" 2>/dev/null; then printf '%s\\n' \"$line\"; [ \"$line\" = enabled ]; exit $?; fi\nexit 1\n",
                     true));
        // O auxiliar (so precisa existir) e o pkexec de teste; o modo vem de pkexec-mode: ok, noeffect, partial ou deny.
        ok(writeFile(dir() + QStringLiteral("/helper"), "#!/bin/sh\nexit 0\n", true));
        ok(writeFile(dir() + QStringLiteral("/pkexec"),
                     "#!/bin/sh\nprintf '%s:%s\\n' \"$#\" \"$1\" > \"$FAKE_DIR/pkexec-args\"\n"
                     "IFS= read -r mode < \"$FAKE_DIR/pkexec-mode\"\n"
                     "case \"$mode\" in\n"
                     "  deny) exit 126;;\n"
                     "  noeffect) printf 'fake-file=ok\\nfake-unit=ok\\nfake-colon=ok\\n'; exit 0;;\n"
                     "  partial) printf 'fake-unit=failed\\nfake-file=ok\\nfake-colon=ok\\n'; printf 'enabled=0\\n' > \"$FAKE_DIR/etc-fake\";"
                     " printf 'ua_config:\\n  apt_news: false\\n' > \"$FAKE_DIR/uaclient.conf\"; exit 1;;\n"
                     "  ok) printf 'enabled=0\\n' > \"$FAKE_DIR/etc-fake\"; printf 'disabled\\n' > \"$FAKE_DIR/unit-fake.timer\";"
                     " printf 'ua_config:\\n  apt_news: false\\n' > \"$FAKE_DIR/uaclient.conf\";"
                     " printf 'fake-file=ok\\nfake-unit=ok\\nfake-absent=absent\\nfake-colon=ok\\n'; exit 0;;\nesac\nexit 127\n",
                     true));
        // "Package:" dentro da descricao de outro pacote (linha que comeca com espaco) nao conta.
        ok(writeFile(dir() + QStringLiteral("/dpkg-status"),
                     "Package: fakepkg\nStatus: install ok installed\nDescription: x\n Package: fakepkg-gone\n\n"
                     "Package: fakepkg-gone\nStatus: deinstall ok config-files\n\n"));
        qputenv("PATH", bin.toLocal8Bit());
        qputenv("FAKE_DIR", dir().toLocal8Bit());
    }
    ~Environment()
    {
        qputenv("PATH", m_savedPath);
        if (m_savedFakeDir.isEmpty()) {
            qunsetenv("FAKE_DIR");
        } else {
            qputenv("FAKE_DIR", m_savedFakeDir);
        }
    }
    Environment(const Environment &) = delete;
    Environment &operator=(const Environment &) = delete;

    QString dir() const { return m_dir.path(); }
    QString path(const QString &name) const { return dir() + QLatin1Char('/') + name; }
    // Define o que o coletor falso "le agora" (kc-<chave>, unit-<unidade>, etc-fake, pkexec-mode...).
    void state(const QString &name, const QByteArray &value) const { ok(writeFile(path(name), value + "\n")); }

    PrivacyBackend::Config config(const QStringList &entries, int probeTimeoutMs = 5000) const
    {
        PrivacyBackend::Config c;
        c.collectorsFile = path(QStringLiteral("coletores.json"));
        ok(writeFile(c.collectorsFile, document(entries).toUtf8()));
        c.dpkgStatus = path(QStringLiteral("dpkg-status"));
        c.pkexec = path(QStringLiteral("pkexec"));
        c.helper = path(QStringLiteral("helper"));
        c.probeTimeoutMs = probeTimeoutMs;
        c.disableTimeoutMs = 5000;
        c.helperTimeoutMs = 10000;
        return c;
    }

    // Seis coletores: um de usuario por comando, um por arquivo com `=`, um por unidade, um de pacote ausente, um por arquivo
    // com `:` (como o apt_news) e um de usuario cujo valor pode ser estranho.
    QStringList entries() const
    {
        const QString on = QStringLiteral(R"(["enabled", "static"])");
        const QString off = QStringLiteral(R"(["disabled", "masked"])");
        return {
            collector(QStringLiteral("fake-user"), false, QStringLiteral("fakepkg"),
                      QStringLiteral(R"({"argv": ["kreadconfig6", "--key", "UserKey"], "on": ["1", "2"], "off": ["0"]})"),
                      QStringLiteral(R"(["kwriteconfig6", "--key", "UserKey", "0"])")),
            collector(QStringLiteral("fake-file"), true, QStringLiteral("fakepkg"),
                      QStringLiteral(R"({"file": "%1", "key": "enabled", "on": ["1"], "off": ["0"], "missing": "on"})").arg(path(QStringLiteral("etc-fake"))),
                      QStringLiteral(R"(["sed", "-i", "-e", "s/^enabled=.*/enabled=0/", "/etc/fake"])")),
            collector(QStringLiteral("fake-unit"), true, QStringLiteral("fakepkg"),
                      QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "fake.timer"], "on": %1, "off": %2})").arg(on, off),
                      QStringLiteral(R"(["systemctl", "mask", "fake.timer"])")),
            collector(QStringLiteral("fake-absent"), true, QStringLiteral("fakepkg-gone"),
                      QStringLiteral(R"({"argv": ["systemctl", "is-enabled", "gone.path"], "on": %1, "off": %2})").arg(on, off),
                      QStringLiteral(R"(["systemctl", "mask", "gone.path"])")),
            collector(QStringLiteral("fake-colon"), true, QStringLiteral("fakepkg"),
                      QStringLiteral(R"({"file": "%1", "key": "apt_news", "separator": ":", "on": ["true"], "off": ["false"], "missing": "on"})")
                          .arg(path(QStringLiteral("uaclient.conf"))),
                      QStringLiteral(R"(["pro", "config", "set", "apt_news=false"])")),
            collector(QStringLiteral("fake-weird"), false, QStringLiteral("fakepkg"),
                      QStringLiteral(R"({"argv": ["kreadconfig6", "--key", "Weird"], "on": ["1"], "off": ["0"]})"),
                      QStringLiteral(R"(["kwriteconfig6", "--key", "Weird", "0"])")),
        };
    }

private:
    static void ok(bool value)
    {
        if (!value) {
            qFatal("falha ao preparar os coletores falsos");
        }
    }

    QTemporaryDir m_dir;
    QByteArray m_savedPath;
    QByteArray m_savedFakeDir;
};
} // namespace PrivacyFakes
