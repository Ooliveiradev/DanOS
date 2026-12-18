// SPDX-License-Identifier: MIT
// Circulo de cor de destaque. O nome aparece ao passar o mouse e vai em
// Accessible.name. A cor vem de design/tokens.json pelo motor.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: swatch

    property color swatchColor: "transparent"
    // Nome ja traduzido (dica de ferramenta e leitor de tela).
    property string label

    // Para os testes: o nome que o leitor de tela recebe.
    readonly property string accessibleName: Accessible.name

    checkable: false
    hoverEnabled: true
    implicitWidth: Kirigami.Units.gridUnit * 2
    implicitHeight: implicitWidth
    text: label

    Accessible.role: Accessible.RadioButton
    Accessible.name: label
    Accessible.checked: checked
    Accessible.onPressAction: clicked()

    contentItem: Item {}

    background: Rectangle {
        radius: width / 2
        color: swatch.swatchColor
        // Anel de selecao e de foco, na cor do tema do Plasma (nao e cor nova).
        border.width: swatch.checked || swatch.visualFocus ? 3 : (swatch.hovered ? 2 : 0)
        border.color: swatch.checked ? Kirigami.Theme.textColor : Kirigami.Theme.highlightColor
    }

    QQC2.ToolTip.visible: hovered || visualFocus
    QQC2.ToolTip.text: label
    QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
}