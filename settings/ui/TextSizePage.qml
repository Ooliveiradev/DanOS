// SPDX-License-Identifier: MIT
// Tamanho do texto (RF26-28, CF33, #160): barra deslizante de porcentagem, previa do texto, Aplicar e o dialogo
// Manter/Reverter (o mesmo da Aparencia). Pagina QML propria com backend C++ (TextScaleBackend): o shell o entrega
// na propriedade `backend` (ADR 0006, adendo CF33). Valores e textos PROVISORIOS: o dono decide os passos e a previa.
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
    // Verdadeiro quando as fontes nao seguem uma escala unica (ajustadas uma a uma no sistema).
    readonly property bool mixedSizes: backend !== null && !stepIsValid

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
            text: i18n("The text sizes are not set to one of these values. Applying a size here sets all of them.")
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
            text: i18n("Make the text on the screen bigger or smaller. Changes reach new windows at once; some programs only change when they are opened again.")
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

        // Previa: a fonte do Plasma a 100% (basePointSize) vezes a porcentagem da barra.
        QQC2.Frame {
            objectName: "previewCard"
            Layout.fillWidth: true
            contentItem: QQC2.Label {
                objectName: "previewText"
                wrapMode: Text.Wrap
                font.pointSize: Math.max(1, (page.backend !== null ? page.backend.basePointSize : 10) * page.chosen / 100)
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
