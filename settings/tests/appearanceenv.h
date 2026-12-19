// SPDX-License-Identifier: MIT
// Ambiente dos testes da Aparencia hospedada (CF24, #151): o duble do `danos-appearance` no PATH,
// o plugin real kcm_danos_appearance (o mesmo do .deb do KCM) numa pasta de plugins de teste e as
// pastas de configuracao do usuario trocadas por pastas temporarias. Nada toca no sistema real.
// O QML da pagina nao e copiado: o plugin traz o proprio ui/main.qml, de kcm/appearance.
//
// Exige as definicoes FAKE_CLI (duble do CLI), KCM_PLUGIN (arquivo .so do KCM) e TOKENS_JSON.
#pragma once

#include <QDir>
#include <QFile>
#include <QStringList>
#include <QTemporaryDir>
#include <QTextStream>

class AppearanceEnv
{
public:
    // Devolve uma mensagem de erro, ou vazio se tudo foi preparado.
    QString setUp()
    {
        if (!m_dir.isValid()) {
            return QStringLiteral("sem pasta temporaria");
        }
        const QString root = m_dir.path();
        for (const QString &sub : {QStringLiteral("bin"), QStringLiteral("fake"), QStringLiteral("xdg"), QStringLiteral("plugins/plasma/kcms/systemsettings")}) {
            if (!QDir().mkpath(root + QLatin1Char('/') + sub)) {
                return QStringLiteral("nao criou %1").arg(sub);
            }
        }
        // O motor chama "danos-appearance" pelo PATH, como no sistema real.
        const QString cli = root + QStringLiteral("/bin/danos-appearance");
        if (!QFile::copy(QStringLiteral(FAKE_CLI), cli)) {
            return QStringLiteral("nao copiou o duble do CLI: %1").arg(QStringLiteral(FAKE_CLI));
        }
        QFile::setPermissions(cli, QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner | QFileDevice::ReadGroup | QFileDevice::ExeGroup
                                       | QFileDevice::ReadOther | QFileDevice::ExeOther);
        if (!QFile::link(QStringLiteral(KCM_PLUGIN), pluginDir() + QStringLiteral("/plasma/kcms/systemsettings/kcm_danos_appearance.so"))) {
            return QStringLiteral("nao ligou o plugin do KCM: %1").arg(QStringLiteral(KCM_PLUGIN));
        }
        qputenv("PATH", (root + QStringLiteral("/bin:") + qEnvironmentVariable("PATH")).toLocal8Bit());
        qputenv("FAKE_DIR", fakeDir().toLocal8Bit());
        qputenv("XDG_CONFIG_HOME", configHome().toLocal8Bit());
        qputenv("DANOS_TOKENS", QByteArrayLiteral(TOKENS_JSON));
        qputenv("QT_PLUGIN_PATH", pluginDir().toLocal8Bit());
        return {};
    }

    QString pluginDir() const { return m_dir.path() + QStringLiteral("/plugins"); }
    QString fakeDir() const { return m_dir.path() + QStringLiteral("/fake"); }
    // XDG_CONFIG_HOME do teste: o appearance.conf REAL do CLI ficaria em danos/appearance.conf aqui.
    QString configHome() const { return m_dir.path() + QStringLiteral("/xdg"); }
    QString realConfPath() const { return configHome() + QStringLiteral("/danos/appearance.conf"); }

    // Estado do duble (mesmo formato do CLI) e historico de chamadas vazio.
    void reset(const QString &theme = QStringLiteral("dark"), const QString &blur = QStringLiteral("on"), const QString &accent = QStringLiteral("blue"),
               int strength = 8, bool auto3d = false) const
    {
        QFile::remove(fakeDir() + QStringLiteral("/calls"));
        QFile conf(fakeDir() + QStringLiteral("/appearance.conf"));
        if (conf.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
            QTextStream(&conf) << "THEME=" << theme << "\nBLUR=" << blur << "\nACCENT=" << accent << "\nBLUR_STRENGTH=" << strength << "\n"
                               << (auto3d ? "AUTO_BLUR_DISABLED=true\n" : "");
        }
    }

    // Valor de uma chave do estado do duble.
    QString value(const QString &key) const
    {
        QFile conf(fakeDir() + QStringLiteral("/appearance.conf"));
        if (!conf.open(QIODevice::ReadOnly)) {
            return {};
        }
        const QString prefix = key + QLatin1Char('=');
        for (const QString &line : QString::fromUtf8(conf.readAll()).split(QLatin1Char('\n'))) {
            if (line.startsWith(prefix)) {
                return line.mid(prefix.size());
            }
        }
        return {};
    }

    // Chamadas ao CLI, uma por linha ("status --json", "light", ...).
    QStringList calls() const
    {
        QFile f(fakeDir() + QStringLiteral("/calls"));
        if (!f.open(QIODevice::ReadOnly)) {
            return {};
        }
        return QString::fromUtf8(f.readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
    }

private:
    QTemporaryDir m_dir;
};
