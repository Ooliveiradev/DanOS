// SPDX-License-Identifier: MIT
// Dialogo Manter/Reverter com contagem regressiva. Reutilizavel (ADR 0005): so
// conhece os segundos restantes e emite `kept` e `reverted`. Quem o usa reverte
// tambem quando a contagem chega a zero sem escolha.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.Dialog {
    id: dialog

    // Verdadeiro enquanto a janela de escolha esta aberta.
    property bool active: false
    property int secondsLeft: 0
    // Desabilita os botoes enquanto o motor aplica uma mudanca.
    property bool busy: false
    // Textos ja traduzidos.
    property string heading
    property string keepText
    property string revertText
    property string countdownText

    signal kept()
    signal reverted()

    // Fecha por codigo sem emitir kept/reverted.
    property bool closingByCode: false

    onActiveChanged: {
        if (active && !visible) {
            open();
        } else if (!active && visible) {
            closingByCode = true;
            close();
            closingByCode = false;
        }
    }

    // Nao modal: o usuario pode seguir mudando e cada mudanca reinicia a contagem.
    // So os botoes fecham; Esc reverte (abaixo), como o tempo esgotado.
    modal: false
    closePolicy: QQC2.Popup.NoAutoClose
    parent: QQC2.Overlay.overlay
    anchors.centerIn: parent
    title: heading

    // Aceitar = Manter; rejeitar = Reverter. Fechar por codigo nao emite nada.
    onAccepted: if (!closingByCode) kept()
    onRejected: if (!closingByCode) reverted()

    Shortcut {
        sequence: "Escape"
        enabled: dialog.visible && !dialog.busy
        onActivated: revertButton.click()
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        // Anunciado ao leitor de tela quando o dialogo abre.
        Accessible.role: Accessible.AlertMessage
        Accessible.name: dialog.heading
        Accessible.description: dialog.countdownText

        QQC2.Label {
            objectName: "countdown"
            // Largura preferida fixa: com `fillWidth` e `Text.Wrap` o implicitWidth do rotulo dependia da
            // largura que o proprio dialogo tira dele (Binding loop em implicitWidth).
            Layout.preferredWidth: Kirigami.Units.gridUnit * 22
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: dialog.countdownText
        }
    }

    footer: QQC2.DialogButtonBox {
        QQC2.Button {
            objectName: "keepButton"
            text: dialog.keepText
            enabled: !dialog.busy
            QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.AcceptRole
        }
        QQC2.Button {
            id: revertButton
            objectName: "revertButton"
            text: dialog.revertText
            enabled: !dialog.busy
            focus: true
            QQC2.DialogButtonBox.buttonRole: QQC2.DialogButtonBox.RejectRole
        }
    }
}