// SPDX-License-Identifier: MIT
// SONDA PROVISORIA (CF31, #158): registra no log do CI o que os modulos kcm_users, kcm_kaccounts e kcm_sddm fazem no
// conteiner com o AccountsService real rodando. Sera trocada pelos testes definitivos.
#include "modulehost.h"

#include <KPluginMetaData>
#include <KQuickConfigModule>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QFile>
#include <QMetaObject>
#include <QMetaProperty>
#include <QQmlEngine>
#include <QTest>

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
        for (const char *k : {"kcm_users", "kcm_kaccounts", "kcm_sddm", "kcm_screenlocker"}) {
            QTest::newRow(k) << QString::fromLatin1(k);
        }
    }
    void probe()
    {
        QFETCH(QString, kcm);
        const KPluginMetaData meta = ModuleHost::findMetaData(kcm);
        fprintf(stderr, "PROBE %s valid=%d file=%s icon=%s name=%s\n", qPrintable(kcm), meta.isValid(), qPrintable(meta.fileName()),
                qPrintable(meta.iconName()), qPrintable(meta.name()));
        QQmlEngine engine;
        g_messages = 0;
        g_prev = qInstallMessageHandler(counter);
        ModuleHost host(&engine);
        const bool ok = host.open(kcm);
        qInstallMessageHandler(g_prev);
        fprintf(stderr, "PROBE %s open=%d notQml=%d error=[%s] mainUi=%d needsSave=%d showApply=%d showDefaults=%d messages=%d\n", qPrintable(kcm), ok,
                host.notQml(), qPrintable(host.error()), host.mainUi() != nullptr, host.needsSave(), host.showApply(), host.showDefaults(), g_messages);
        if (host.module()) {
            const QMetaObject *mo = host.module()->metaObject();
            QStringList props;
            for (int i = 0; i < mo->propertyCount(); ++i) {
                props << QString::fromLatin1(mo->property(i).name());
            }
            fprintf(stderr, "PROBE %s class=%s props=%s\n", qPrintable(kcm), mo->className(), qPrintable(props.join(QLatin1Char(','))));
        }
    }
    void accountsService()
    {
        QDBusMessage m = QDBusMessage::createMethodCall(QStringLiteral("org.freedesktop.Accounts"), QStringLiteral("/org/freedesktop/Accounts"),
                                                        QStringLiteral("org.freedesktop.Accounts"), QStringLiteral("ListCachedUsers"));
        const QDBusMessage r = QDBusConnection::systemBus().call(m, QDBus::Block, 3000);
        fprintf(stderr, "PROBE accounts reply type=%d error=[%s] args=%s\n", int(r.type()), qPrintable(r.errorMessage()), qPrintable(r.arguments().value(0).toString()));
        for (const char *p : {"/usr/lib/x86_64-linux-gnu/libexec/kauth/kcmsddm_authhelper", "/usr/share/polkit-1/actions/org.kde.kcontrol.kcmsddm.policy",
                              "/etc/sddm.conf.d", "/etc/sddm.conf"}) {
            fprintf(stderr, "PROBE file %s exists=%d\n", p, QFile::exists(QString::fromLatin1(p)));
        }
    }
};

QTEST_MAIN(TstAccountsHost)
#include "tst_accountshost.moc"
