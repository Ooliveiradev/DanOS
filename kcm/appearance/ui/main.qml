// SPDX-License-Identifier: MIT
// Pagina do modulo de Aparencia. Usa so componentes padrao do Kirigami e do Qt
// Quick Controls (estilo Breeze). Cores, espacamentos e icones vem do tema do
// Plasma; nada de design proprio aqui (docs/05-design-visual.md, issue #37).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    readonly property var backend: kcm.backend
    readonly property string domain: "kcm_danos_appearance"

    function errorText() {
        switch (backend.error) {
        case "cli-missing":
            return i18nd(domain, "The danos-appearance command was not found (%1).", backend.errorDetail);
        case "cli-failed":
            return backend.errorDetail.length > 0
                ? i18nd(domain, "danos-appearance failed: %1", backend.errorDetail)
                : i18nd(domain, "danos-appearance failed.");
        case "bad-status":
            return i18nd(domain, "Could not read the current settings from danos-appearance.");
        default:
            return "";
        }
    }

    // Os controles seguem sempre o estado real do motor, mesmo se uma acao falhar.
    Connections {
        target: root.backend
        function onStateChanged() {
            lightRadio.checked = !root.backend.dark;
            darkRadio.checked = root.backend.dark;
            glassSwitch.checked = root.backend.glass;
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Error
            visible: root.backend.error.length > 0
            text: root.errorText()
            actions: [
                Kirigami.Action {
                    text: i18nd(root.domain, "Try again")
                    icon.name: "view-refresh"
                    onTriggered: {
                        root.backend.clearError();
                        root.backend.refresh();
                    }
                }
            ]
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            visible: root.backend.undoAvailable
            text: i18ndp(root.domain,
                         "Change applied. You can undo it for %1 second.",
                         "Change applied. You can undo it for %1 seconds.",
                         root.backend.undoSecondsLeft)
            actions: [
                Kirigami.Action {
                    text: i18nd(root.domain, "Undo")
                    icon.name: "edit-undo"
                    enabled: !root.backend.busy
                    onTriggered: root.backend.undo()
                }
            ]
        }

        Kirigami.FormLayout {
            Layout.fillWidth: true
            enabled: root.backend.loaded && !root.backend.busy

            QQC2.RadioButton {
                id: lightRadio
                Kirigami.FormData.label: i18nd(root.domain, "Theme:")
                text: i18nd(root.domain, "Light")
                checked: !root.backend.dark
                onToggled: if (checked) root.backend.setDark(false)
            }

            QQC2.RadioButton {
                id: darkRadio
                text: i18nd(root.domain, "Dark")
                checked: root.backend.dark
                onToggled: if (checked) root.backend.setDark(true)
            }

            QQC2.Switch {
                id: glassSwitch
                Kirigami.FormData.label: i18nd(root.domain, "Frosted glass:")
                text: i18nd(root.domain, "Blur and translucency")
                checked: root.backend.glass
                onToggled: root.backend.setGlass(checked)
            }
        }
    }
}
