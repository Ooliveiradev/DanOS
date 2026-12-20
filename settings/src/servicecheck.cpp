// SPDX-License-Identifier: MIT
#include "servicecheck.h"

#include <QByteArray>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDir>
#include <QElapsedTimer>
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

// `name` tem dono no barramento de SESSAO? So pergunta ao daemon do barramento (NameHasOwner nao inicia ninguem),
// com limite de 1 s: se o barramento travar, a pagina abre como indisponivel em vez de congelar a janela pelos
// 25 s padrao do Qt.
bool sessionBusNameHasOwner(const QString &name)
{
    const QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return false;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                       QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameHasOwner"));
    call << name;
    const QDBusReply<bool> reply = bus.call(call, QDBus::Block, 1000);
    return reply.isValid() && reply.value();
}
// Nome `service` no barramento do SISTEMA: ja com dono ou ativavel por D-Bus (o BlueZ e o UPower sobem sob demanda).
bool systemBusNameAvailable(const QString &service)
{
    // Conexao propria e passageira ao barramento do sistema (nao a singleton do Qt): o endereco pode mudar
    // entre chamadas e nada fica aberto. NameHasOwner e ListActivatableNames nao iniciam ninguem. Limite de 1 s
    // para a sonda inteira (como o compositor): a segunda chamada so ganha o que sobrou. BlueZ costuma ser
    // ativado so quando ha adaptador, e o UPower so quando alguem o chama.
    // Soquete do barramento ausente (sem D-Bus do sistema): nem tenta conectar.
    const QString address = systemBusAddress();
    if (address.startsWith(QLatin1String("unix:path="))) {
        const QString socket = address.mid(int(sizeof("unix:path=") - 1)).section(QLatin1Char(','), 0, 0);
        struct stat st;
        if (::stat(QFile::encodeName(socket).constData(), &st) != 0) {
            return false;
        }
    }
    const QString connection = QStringLiteral("danos-settings-system-bus-probe");
    constexpr int kBudgetMs = 1000;
    QElapsedTimer clock;
    clock.start();
    bool found = false;
    {
        const QDBusConnection bus = QDBusConnection::connectToBus(address, connection);
        if (bus.isConnected()) {
            QDBusMessage owner = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                                QStringLiteral("org.freedesktop.DBus"), QStringLiteral("NameHasOwner"));
            owner << service;
            const QDBusReply<bool> ownerReply = bus.call(owner, QDBus::Block, kBudgetMs);
            found = ownerReply.isValid() && ownerReply.value();
            const int left = kBudgetMs - int(clock.elapsed());
            if (!found && left > 0) {
                const QDBusMessage list = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.DBus"), QStringLiteral("/org/freedesktop/DBus"),
                                                                         QStringLiteral("org.freedesktop.DBus"), QStringLiteral("ListActivatableNames"));
                const QDBusReply<QStringList> listReply = bus.call(list, QDBus::Block, left);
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
        return sessionBusNameHasOwner(QStringLiteral("org.kde.KWin"));
    }
    if (name == QLatin1String("bluez")) {
        return systemBusNameAvailable(QStringLiteral("org.bluez"));
    }
    if (name == QLatin1String("upower")) {
        return systemBusNameAvailable(QStringLiteral("org.freedesktop.UPower"));
    }
    if (name == QLatin1String("accountsservice")) {
        // Motor da pagina Usuarios (kcm_users): org.freedesktop.Accounts no barramento do SISTEMA, ja com dono ou ativavel
        // por D-Bus (o accounts-daemon sobe sob demanda). Sem ele o modulo abre sem usuario nenhum.
        return systemBusNameAvailable(QStringLiteral("org.freedesktop.Accounts"));
    }
    if (name == QLatin1String("packagekit")) {
        // O PackageKit e ativado por D-Bus sob demanda (org.freedesktop.PackageKit.service): dono ou ativavel basta.
        return systemBusNameAvailable(QStringLiteral("org.freedesktop.PackageKit"));
    }
    if (name == QLatin1String("powerdevil")) {
        // O powerdevil sobe com a sessao do Plasma (plasma-powerdevil.service); sem ele, o que a pagina grava nao tem efeito.
        return sessionBusNameHasOwner(QStringLiteral("org.kde.Solid.PowerManagement"));
    }
    if (name == QLatin1String("cups")) {
        // CUPS_SERVER de rede: o servidor e remoto e nao se confere aqui; a pagina abre e o modulo mostra o erro.
        const QString server = qEnvironmentVariable("CUPS_SERVER");
        return (!server.isEmpty() && !QDir::isAbsolutePath(server)) || cupsRunning();
    }
    return false;
}
}
