// SPDX-License-Identifier: MIT
// Tamanho do texto (RF26-28, CF33, #160): barra deslizante de porcentagem, previa do texto, Aplicar e o dialogo
// Manter/Reverter (o mesmo da Aparencia). Pagina QML propria com backend C++ (TextScaleBackend): o shell o entrega
// na propriedade `backend` (ADR 0006, adendo CF33). Passos decididos pelo dono (100 a 225%, de 25 em 25); a previa (aparencia e texto) segue PROVISORIA.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page

    // TextScaleBackend, criado pelo Shell. Nulo enquanto a pagina e solta (troca de pagina).
    property var backend: null

    // Porcentagem que a barra mostra ao abrir: a atual, se for um passo valido; senao o minimo.
    readonly property bool stepIsValid: backend !== null && backend.percent >= backend.minPercent && backend.percent <= backend.maxPercent
                                        && (backend.percent - backend.minPercent) % backend.stepPercent === 0
    readonly property int chosen: Math.round(slider.value)
    // Verdadeiro quando as fontes foram ajustadas uma a uma fora desta pagina: o tamanho de cada uma agora vale 100%.
    readonly property bool mixedSizes: backend !== null && !stepIsValid
    // Tamanho da previa: o mesmo calculo do Aplicar (base de cada fonte e arredondamento ao meio ponto).
    readonly property real previewSize: backend !== null && backend.basePointSize > 0 ? Math.max(1, backend.previewPointSize(chosen)) : Math.max(1, 10 * chosen / 100)

    title: i18n("Text size")

    function resetSlider() {
        slider.value = stepIsValid ? backend.percent : (backend !== null ? backend.minPercent : 100)
    }

    Component.onCompleted: resetSlider()

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Connections {
            target: page.backend
            // Reverter (ou o fim da contagem) devolve a barra ao valor que ficou gravado.
            function onPercentChanged() { page.resetSlider() }
        }

        Kirigami.InlineMessage {
            objectName: "mixedSizesMessage"
            Layout.fillWidth: true
            visible: page.mixedSizes
            text: i18n("The text sizes were set one by one in System Settings. They count as 100% here, and the other sizes make each one bigger or smaller.")
        }

        Kirigami.InlineMessage {
            objectName: "errorMessage"
            Layout.fillWidth: true
            type: Kirigami.MessageType.Error
            visible: page.backend !== null && page.backend.errorText.length > 0
            text: page.backend !== null ? page.backend.errorText : ""
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18n("Make the text on the screen bigger or smaller. Some programs may only change when they are opened again.")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            QQC2.Slider {
                id: slider
                objectName: "textScaleSlider"
                Layout.fillWidth: true
                from: page.backend !== null ? page.backend.minPercent : 100
                to: page.backend !== null ? page.backend.maxPercent : 225
                stepSize: page.backend !== null ? page.backend.stepPercent : 25
                snapMode: QQC2.Slider.SnapAlways
                Accessible.name: i18n("Text size")
                Accessible.description: page.chosen + "%"
            }

            QQC2.Label {
                objectName: "percentLabel"
                Layout.minimumWidth: Kirigami.Units.gridUnit * 3
                horizontalAlignment: Text.AlignRight
                text: page.chosen + "%"
            }
        }

        // Previa: a fonte geral a 100% (basePointSize, a do usuario) na porcentagem da barra.
        QQC2.Frame {
            objectName: "previewCard"
            Layout.fillWidth: true
            contentItem: QQC2.Label {
                objectName: "previewText"
                wrapMode: Text.Wrap
                font.pointSize: page.previewSize
                text: i18n("The quick brown fox jumps over the lazy dog.")
                Accessible.name: i18n("Preview of the text size")
                Accessible.description: text
            }
        }

        RowLayout {
            Layout.fillWidth: true

            Item {
                Layout.fillWidth: true
            }

            QQC2.Button {
                objectName: "applyButton"
                text: i18n("Apply")
                Accessible.name: text
                enabled: page.backend !== null && page.chosen !== page.backend.percent
                onClicked: page.backend.apply(page.chosen)
            }
        }

        // Aceitar = Manter; rejeitar = Reverter (ou o fim da contagem sem escolha). Mesmo componente da Aparencia.
        KeepRevertDialog {
            objectName: "keepRevertDialog"
            active: page.backend !== null && page.backend.keepActive
            secondsLeft: page.backend !== null ? page.backend.secondsLeft : 0
            heading: i18n("Keep this text size?")
            keepText: i18n("Keep")
            revertText: i18n("Revert")
            countdownText: i18np("The previous text size returns in %1 second if you do not choose.",
                                 "The previous text size returns in %1 seconds if you do not choose.",
                                 secondsLeft)
            onKept: if (page.backend !== null) page.backend.keep()
            onReverted: if (page.backend !== null) page.backend.revert()
        }
    }
}
