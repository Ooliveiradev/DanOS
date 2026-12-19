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
bool bluezRunning()
{
    // Conexao propria e passageira ao barramento do sistema (nao a singleton do Qt): o endereco pode mudar
    // entre chamadas e nada fica aberto. NameHasOwner e ListActivatableNames nao iniciam ninguem; com limite
    // de 1 s cada, como o compositor. BlueZ costuma ser ativado so quando ha adaptador.
    const QString connection = QStringLiteral("danos-settings-system-bus-probe");
    bool found = false;
    {
        const QDBusConnection bus = QDBusConnection::connectToBus(systemBusAddress(), connection);
        if (bus.isConnected()) {
            const QString service = QStringLiteral("org.bluez");
            QDBusMessage owner = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                                QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameHasOwner"));
            owner << service;
            const QDBusReply<bool> ownerReply = bus.call(owner, QDBus::Block, 1000);
            found = ownerReply.isValid() && ownerReply.value();
            if (!found) {
                const QDBusMessage list = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                                         QStringLiteral("org.freedesktop.DBus"), QStringLiteral("ListActivatableNames"));
                const QDBusReply<QStringList> listReply = bus.call(list, QDBus::Block, 1000);
                found = listReply.isValid() && listReply.value().contains(service);
            }
        }
    }
    QDBusConnection::disconnectFromBus(connection);
    return found;
}

bool cupsRunning()
{
    const QString path = cupsSocketPath();
    struct stat st;
    return !path.isEmpty() && ::stat(QFile::encodeName(path).constData(), &st) == 0 && S_ISSOCK(st.st_mode);
}
} // namespace

QString systemBusAddress()
{
    const QString address = qEnvironmentVariable("DBUS_SYSTEM_BUS_ADDRESS");
    return address.isEmpty() ? QStringLiteral("unix:path=/var/run/dbus/system_bus_socket") : address;
}

QString cupsSocketPath()
{
    const QString server = qEnvironmentVariable("CUPS_SERVER");
    if (server.isEmpty()) {
        return QStringLiteral("/run/cups/cups.sock");
    }
    return QDir::isAbsolutePath(server) ? server : QString();
}

bool isRunning(const QString &name)
{
    if (name == QLatin1String("pipewire")) {
        return pipewireRunning();
    }
    if (name == QLatin1String("compositor")) {
        return compositorRunning();
    }
    if (name == QLatin1String("bluez")) {
        return bluezRunning();
    }
    if (name == QLatin1String("cups")) {
        // CUPS_SERVER de rede: o servidor e remoto e nao se confere aqui; a pagina abre e o modulo mostra o erro.
        const QString server = qEnvironmentVariable("CUPS_SERVER");
        return (!server.isEmpty() && !QDir::isAbsolutePath(server)) || cupsRunning();
    }
    return false;
}
}
