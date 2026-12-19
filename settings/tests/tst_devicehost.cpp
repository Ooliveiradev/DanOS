// SPDX-License-Identifier: MIT
// PROBE (temporario): lista, para cada KCM de dispositivos, onde o plugin esta e se o ModuleHost o carrega.
#include "modulehost.h"

#include <KPluginMetaData>

#include <QQmlEngine>
#include <QTest>

class TstDeviceHost : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void probe()
    {
        QQmlEngine engine;
        const QStringList ids{"kcm_bluetooth", "kcm_printer_manager", "kcm_mouse", "kcm_touchpad", "kcm_keyboard", "kcm_keys",
                              "kcm_tablet", "kcm_touchscreen", "kcm_gamecontroller", "kcm_solid_actions", "kcm_device_automounter",
                              "kcm_camera", "kcm_kded", "kcm_virtualkeyboard"};
        for (const QString &id : ids) {
            const KPluginMetaData meta = ModuleHost::findMetaData(id);
            ModuleHost host(&engine);
            const bool ok = meta.isValid() && host.open(id);
            qInfo().noquote() << "DEVICEKCM" << id << "meta=" << meta.isValid() << meta.fileName() << "open=" << ok << "error=" << host.error();
        }
    }
};

QTEST_MAIN(TstDeviceHost)
#include "tst_devicehost.moc"
