// SPDX-License-Identifier: MIT
#include "servicecheck.h"

#include <QByteArray>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDir>
#include <QFile>

#include <sys/stat.h>

namespace ServiceCheck
{
QString pipewireSocketPath()
{
    // Mesma ordem da libpipewire: PIPEWIRE_REMOTE (nome ou caminho) e, para o nome, a pasta de
    // PIPEWIRE_RUNTIME_DIR ou de XDG_RUNTIME_DIR.
    const QString remote = qEnvironmentVariable("PIPEWIRE_REMOTE");
    const QString name = remote.isEmpty() ? QStringLiteral("pipewire-0") : remote;
    if (QDir::isAbsolutePath(name)) {
        return name;
    }
    QString dir = qEnvironmentVariable("PIPEWIRE_RUNTIME_DIR");
    if (dir.isEmpty()) {
        dir = qEnvironmentVariable("XDG_RUNTIME_DIR");
    }
    return dir.isEmpty() ? QString() : QDir(dir).filePath(name);
}

namespace
{
bool pipewireRunning()
{
    const QString path = pipewireSocketPath();
    struct stat st;
    return !path.isEmpty() && ::stat(QFile::encodeName(path).constData(), &st) == 0 && S_ISSOCK(st.st_mode);
}

bool compositorRunning()
{
    // Conversa so com o daemon do barramento (NameHasOwner nao inicia ninguem), com limite de 1 s: se o
    // barramento travar, a pagina abre como indisponivel em vez de congelar a janela pelos 25 s padrao do Qt.
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return false;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                       QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameHasOwner"));
    call << QStringLiteral("org.kde.KWin");
    const QDBusReply<bool> reply = bus.call(call, QDBus::Block, 1000);
    return reply.isValid() && reply.value();
}
} // namespace

bool isRunning(const QString &name)
{
    if (name == QLatin1String("pipewire")) {
        return pipewireRunning();
    }
    if (name == QLatin1String("compositor")) {
        return compositorRunning();
    }
    return false;
}
}
