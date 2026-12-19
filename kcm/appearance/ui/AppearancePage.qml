// SPDX-License-Identifier: MIT
// Pagina de Aparencia: cartoes de tema, vidro fosco, intensidade do blur, cor de
// destaque e dialogo Manter/Reverter. Usa so componentes do Kirigami e do Qt Quick
// Controls (Breeze); as cores de previa vem de design/tokens.json pelo motor
// (docs/05-design-visual.md, issue #136). Aparencia provisoria ate o design do dono.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: page

    // AppearanceBackend (motor); nao ha logica de tema aqui.
    property var backend
    readonly property string domain: "kcm_danos_appearance"
    // Niveis da barra deslizante, em ordem: indice 0 a 2 (Suave 4, Padrao 8, Intenso 12).
    readonly property var levelNames: [
        i18nd(domain, "Soft"),
        i18nd(domain, "Default"),
        i18nd(domain, "Intense")
    ]
    readonly property bool controlsEnabled: backend.loaded && !backend.busy

    spacing: Kirigami.Units.largeSpacing

    function errorText() {
        switch (backend.error) {
        case "cli-missing":
            return i18nd(domain, "The danos-appearance command was not found (%1).", backend.errorDetail);
        case "cli-failed":
            return backend.errorDetail.length > 0
                ? i18nd(domain, "danos-appearance failed: %1", backend.errorDetail)
                : i18nd(domain, "danos-appearance failed.");
        case "cli-timeout":
            return i18nd(domain, "danos-appearance did not respond in time.");
        case "bad-status":
            return i18nd(domain, "Could not read the current settings from danos-appearance.");
        default:
            return "";
        }
    }

    // Nomes das cores de destaque (ordem e cores vem de design/tokens.json).
    function accentLabel(name) {
        switch (name) {
        case "blue": return i18nd(domain, "Blue");
        case "violet": return i18nd(domain, "Violet");
        case "pink": return i18nd(domain, "Pink");
        case "green": return i18nd(domain, "Green");
        case "orange": return i18nd(domain, "Orange");
        default: return name;
        }
    }

    // Um gesto do usuario pode soltar a ligacao de `checked` e `value`; os controles
    // voltam sempre ao estado real do motor, mesmo se a acao falhar.
    Connections {
        target: page.backend
        function onStateChanged() {
            glassSwitch.checked = page.backend.glass;
            blurSlider.value = page.backend.blurLevel;
        }
    }

    Kirigami.InlineMessage {
        objectName: "errorMessage"
        Layout.fillWidth: true
        type: Kirigami.MessageType.Error
        visible: page.backend.error.length > 0
        text: page.errorText()
        actions: [
            Kirigami.Action {
                text: i18nd(page.domain, "Try again")
                icon.name: "view-refresh"
                onTriggered: {
                    page.backend.clearError();
                    page.backend.refresh();
                }
            }
        ]
    }

    // RF14: sem aceleracao 3D o sistema inicia com o vidro desligado.
    Kirigami.InlineMessage {
        objectName: "no3dMessage"
        Layout.fillWidth: true
        type: Kirigami.MessageType.Information
        visible: page.backend.glassBlocked
        text: i18nd(page.domain, "Frosted glass is off because this computer has no 3D acceleration.")
    }

    Kirigami.InlineMessage {
        objectName: "noTokensMessage"
        Layout.fillWidth: true
        type: Kirigami.MessageType.Warning
        visible: page.backend.loaded && page.backend.accents.length === 0
        text: i18nd(page.domain, "The color list (tokens.json) was not found, so the accent colors are unavailable.")
    }

    Kirigami.FormLayout {
        Layout.fillWidth: true
        enabled: page.controlsEnabled

        RowLayout {
            Kirigami.FormData.label: i18nd(page.domain, "Theme:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            spacing: Kirigami.Units.largeSpacing

            ThemeCard {
                objectName: "lightCard"
                backend: page.backend
                previewDark: false
                text: i18nd(page.domain, "Light")
                checked: !page.backend.dark
                onClicked: page.backend.setDark(false)
            }
            ThemeCard {
                objectName: "darkCard"
                backend: page.backend
                previewDark: true
                text: i18nd(page.domain, "Dark")
                checked: page.backend.dark
                onClicked: page.backend.setDark(true)
            }
        }

        RowLayout {
            Kirigami.FormData.label: i18nd(page.domain, "Accent color:")
            spacing: Kirigami.Units.largeSpacing

            Repeater {
                model: page.backend.accents
                AccentSwatch {
                    required property string modelData
                    objectName: "accent-" + modelData
                    label: page.accentLabel(modelData)
                    swatchColor: page.backend.accentColor(modelData, page.backend.dark)
                    checked: page.backend.accent === modelData
                    onClicked: page.backend.setAccent(modelData)
                }
            }
        }

        QQC2.Switch {
            id: glassSwitch
            objectName: "glassSwitch"
            Kirigami.FormData.label: i18nd(page.domain, "Frosted glass:")
            text: i18nd(page.domain, "Blur and translucency")
            checked: page.backend.glass
            enabled: !page.backend.glassBlocked
            onToggled: page.backend.setGlass(checked)
        }

        ColumnLayout {
            Kirigami.FormData.label: i18nd(page.domain, "Blur intensity:")
            Layout.fillWidth: true
            spacing: 0
            enabled: page.backend.glass && !page.backend.glassBlocked

            QQC2.Slider {
                id: blurSlider
                objectName: "blurSlider"
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                from: 0
                to: 2
                stepSize: 1
                snapMode: QQC2.Slider.SnapAlways
                value: page.backend.blurLevel
                Accessible.name: i18nd(page.domain, "Blur intensity")
                Accessible.description: page.levelNames[Math.round(value)]
                onMoved: page.backend.setBlurLevel(Math.round(value))
            }

            // As 3 marcas, sob o inicio, o meio e o fim da barra.
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                Repeater {
                    model: page.levelNames
                    QQC2.Label {
                        required property int index
                        required property string modelData
                        objectName: "blurMark" + index
                        Layout.fillWidth: true
                        horizontalAlignment: index === 0 ? Text.AlignLeft : (index === 2 ? Text.AlignRight : Text.AlignHCenter)
                        text: modelData
                        font.bold: index === page.backend.blurLevel
                    }
                }
            }
        }

        QQC2.Label {
            objectName: "no3dHint"
            Kirigami.FormData.label: ""
            visible: page.backend.glassBlocked
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18nd(page.domain, "Blur needs 3D acceleration. It stays off on this computer.")
            // Texto que explica o bloqueio: cor normal do tema (a de desativado nao tem contraste suficiente).
            color: Kirigami.Theme.textColor
        }
    }

    KeepRevertDialog {
        id: confirmDialog
        objectName: "keepRevertDialog"
        active: page.backend.undoAvailable
        busy: page.backend.busy
        secondsLeft: page.backend.undoSecondsLeft
        heading: i18nd(page.domain, "Keep these changes?")
        keepText: i18nd(page.domain, "Keep")
        revertText: i18nd(page.domain, "Revert")
        countdownText: i18ndp(page.domain,
                              "The previous settings return in %1 second if you do not choose.",
                              "The previous settings return in %1 seconds if you do not choose.",
                              secondsLeft)
        onKept: page.backend.keep()
        onReverted: page.backend.revert()
    }
}