// SPDX-License-Identifier: MIT
// PROBE (temporario): lista, para cada KCM de dispositivos, onde o plugin esta e se o ModuleHost o carrega.
#include "modulehost.h"

#include <KPluginMetaData>

#include <QGuiApplication>
#include <QIcon>
#include <QQmlEngine>
#include <QTest>

class TstDeviceHost : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void probe()
    {
        QIcon::setThemeName("breeze");
        qInfo() << "DEVICETHEME" << QIcon::themeName() << QIcon::themeSearchPaths();
        for (const char *n : {"preferences-system-bluetooth", "bluetooth", "printer", "input-mouse", "input-touchpad", "input-keyboard", "preferences-desktop-keyboard-shortcuts", "preferences-desktop-keyboard-shortcut", "input-tablet", "input-touchscreen", "input-gamepad", "preferences-desktop-device-actions", "drive-removable-media-usb", "drive-removable-media", "preferences-system-bluetooth-symbolic"}) {
            qInfo() << "DEVICEICON" << n << QIcon::hasThemeIcon(QString::fromLatin1(n));
        }
        QQmlEngine engine;
        const QStringList ids{"kcm_bluetooth", "kcm_printer_manager", "kcm_mouse", "kcm_touchpad", "kcm_keyboard", "kcm_keys",
                              "kcm_tablet", "kcm_touchscreen", "kcm_gamecontroller", "kcm_solid_actions", "kcm_device_automounter",
                              "kcm_camera", "kcm_kded", "kcm_virtualkeyboard"};
        for (const QString &id : ids) {
            const KPluginMetaData meta = ModuleHost::findMetaData(id);
            ModuleHost host(&engine);
            const bool ok = meta.isValid() && host.open(id);
            qInfo().noquote() << "DEVICEMETA" << id << "icon=" << meta.iconName() << "name=" << meta.name() << "kw=" << meta.value("X-KDE-Keywords") << "kwpt=" << meta.value("X-KDE-Keywords[pt_BR]");
            qInfo().noquote() << "DEVICEKCM" << id << "meta=" << meta.isValid() << meta.fileName() << "open=" << ok << "error=" << host.error();
        }
    }
};

QTEST_MAIN(TstDeviceHost)
#include "tst_devicehost.moc"
