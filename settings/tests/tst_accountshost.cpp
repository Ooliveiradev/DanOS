// SPDX-License-Identifier: MIT
// SONDA PROVISORIA (CF31, #158): registra no log do CI o que os modulos kcm_users, kcm_kaccounts e kcm_sddm fazem no
// conteiner com o AccountsService real rodando. Sera trocada pelos testes definitivos.
#include "modulehost.h"

#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDir>
#include <QFile>
#include <QMetaObject>
#include <QMetaProperty>
#include <QQmlEngine>
#include <QSignalSpy>
#include <QTest>
#include <unistd.h>

namespace
{
int g_messages = 0;
QtMessageHandler g_prev = nullptr;
void counter(QtMsgType type, const QMessageLogContext &ctx, const QString &msg)
{
    if (type != QtDebugMsg) {
        ++g_messages;
        fprintf(stderr, "PROBE-MSG[%d] %s\n", int(type), qPrintable(msg));
    }
    Q_UNUSED(ctx)
}
} // namespace

class TstAccountsHost : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void probe_data()
    {
        QTest::addColumn<QString>("kcm");
        for (const char *k : {"kcm_users", "kcm_kaccounts", "kcm_sddm"}) {
            QTest::newRow(k) << QString::fromLatin1(k);
        }
    }
    void probe()
    {
        QFETCH(QString, kcm);
        fprintf(stderr, "PROBE euid=%d\n", int(geteuid()));
        QQmlEngine engine;
        g_messages = 0;
        g_prev = qInstallMessageHandler(counter);
        ModuleHost host(&engine);
        const bool ok = host.open(kcm);
        qInstallMessageHandler(g_prev);
        fprintf(stderr, "PROBE %s open=%d error=[%s] mainUi=%d needsSave=%d messages=%d\n", qPrintable(kcm), ok, qPrintable(host.error()),
                host.mainUi() != nullptr, host.needsSave(), g_messages);
    }
    void sddmSave()
    {
        QQmlEngine engine;
        ModuleHost host(&engine);
        QVERIFY(host.open(QStringLiteral("kcm_sddm")));
        QObject *s = host.module()->property("sddmSettings").value<QObject *>();
        QVERIFY(s);
        fprintf(stderr, "PROBE sddm user=[%s] session=[%s] relogin=%d\n", qPrintable(s->property("user").toString()),
                qPrintable(s->property("session").toString()), s->property("relogin").toBool());
        fprintf(stderr, "PROBE sddm before: exists=%d\n", int(QFile::exists(QStringLiteral("/etc/sddm.conf.d/kde_settings.conf"))));
        QSignalSpy errors(host.module(), SIGNAL(errorOccured(QString)));
        s->setProperty("user", QStringLiteral("alice"));
        s->setProperty("session", QStringLiteral("plasma.desktop"));
        fprintf(stderr, "PROBE sddm needsSave after set=%d\n", host.needsSave());
        QTest::qWait(300);
        fprintf(stderr, "PROBE sddm needsSave after wait=%d\n", host.needsSave());
        host.apply();
        QTest::qWait(6000);
        for (const auto &e : errors) {
            fprintf(stderr, "PROBE sddm error: %s\n", qPrintable(e.value(0).toString()));
        }
        const QStringList files = QDir(QStringLiteral("/etc/sddm.conf.d")).entryList(QDir::Files);
        fprintf(stderr, "PROBE sddm files=%s needsSave=%d\n", qPrintable(files.join(QLatin1Char(','))), host.needsSave());
        for (const QString &n : files) {
            QFile f(QStringLiteral("/etc/sddm.conf.d/") + n);
            if (f.open(QIODevice::ReadOnly)) {
                fprintf(stderr, "PROBE sddm %s:\n%s\n", qPrintable(n), f.readAll().constData());
            }
        }
    }
    void accountsService()
    {
        QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Accounts"), QStringLiteral("/org/freedesktop/Accounts"),
                                                        QStringLiteral("org.freedesktop.Accounts"), QStringLiteral("ListCachedUsers"));
        const QDBusMessage r = QDBusConnection::systemBus().call(m, QDBus::Block, 3000);
        const QList<QDBusObjectPath> paths = qdbus_cast<QList<QDBusObjectPath>>(r.arguments().value(0));
        QStringList names;
        for (const auto &p : paths) {
            names << p.path();
        }
        fprintf(stderr, "PROBE accounts type=%d error=[%s] users=%s\n", int(r.type()), qPrintable(r.errorMessage()), qPrintable(names.join(QLatin1Char(','))));
        for (const char *p : {"/usr/share/dbus-1/system-services/org.kde.kcontrol.kcmsddm.service", "/etc/sddm.conf.d", "/etc/sddm.conf"}) {
            fprintf(stderr, "PROBE file %s exists=%d\n", p, QFile::exists(QString::fromLatin1(p)));
        }
    }
};

QTEST_MAIN(TstAccountsHost)
#include "tst_accountshost.moc"
