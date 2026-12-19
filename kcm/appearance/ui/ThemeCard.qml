// SPDX-License-Identifier: MIT
// Cartao de tema com previa (claro ou escuro). As cores da previa vem de
// design/tokens.json pelo motor; o realce do cartao ativo e do tema do Plasma.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

QQC2.AbstractButton {
    id: card

    // Motor (AppearanceBackend) e o tema que este cartao mostra.
    property var backend
    property bool previewDark: true
    property string accentName: backend ? backend.accent : ""

    // Le `accents` so para o QML refazer as cores quando o motor recarrega design/tokens.json.
    function token(name, fallback) {
        const loaded = backend ? backend.accents : null;
        const c = loaded !== null ? backend.tokenColor(name, previewDark) : undefined;
        return c !== undefined && c.valid ? c : fallback;
    }

    // Para os testes: o nome que o leitor de tela recebe.
    readonly property string accessibleName: Accessible.name

    // O estado vem do motor, nao do clique: o cartao nao alterna sozinho.
    checkable: false
    hoverEnabled: true
    padding: Kirigami.Units.smallSpacing

    Accessible.role: Accessible.RadioButton
    Accessible.name: text
    Accessible.checked: checked
    Accessible.onPressAction: clicked()

    background: Rectangle {
        radius: card.backend ? card.backend.tokenRadius("window") : 0
        color: "transparent"
        border.width: card.checked ? 2 : 1
        border.color: card.checked ? Kirigami.Theme.highlightColor
                                   : (card.hovered || card.visualFocus ? Kirigami.Theme.hoverColor : Kirigami.Theme.disabledTextColor)
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        // Previa de uma janela no tema do cartao.
        Rectangle {
            id: preview
            objectName: "preview"
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: Kirigami.Units.gridUnit * 10
            implicitHeight: Kirigami.Units.gridUnit * 6
            radius: card.backend ? card.backend.tokenRadius("control") : 0
            color: card.token("surface-base", Kirigami.Theme.backgroundColor)
            clip: true

            Rectangle {
                id: titleBar
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: Kirigami.Units.gridUnit * 1.5
                color: card.token("surface-raised", Kirigami.Theme.alternateBackgroundColor)

                Rectangle {
                    anchors { left: parent.left; leftMargin: Kirigami.Units.smallSpacing; verticalCenter: parent.verticalCenter }
                    width: Kirigami.Units.gridUnit * 3
                    height: Kirigami.Units.smallSpacing
                    radius: height / 2
                    color: card.token("text-primary", Kirigami.Theme.textColor)
                }
            }

            ColumnLayout {
                anchors {
                    left: parent.left; right: parent.right; top: titleBar.bottom; bottom: parent.bottom
                    margins: Kirigami.Units.smallSpacing
                }
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [0.9, 0.6]
                    Rectangle {
                        required property real modelData
                        Layout.preferredWidth: (preview.width - Kirigami.Units.largeSpacing) * modelData
                        Layout.preferredHeight: Kirigami.Units.smallSpacing
                        radius: height / 2
                        color: card.token("text-secondary", Kirigami.Theme.disabledTextColor)
                    }
                }

                Rectangle {
                    objectName: "previewAccent"
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 3
                    Layout.preferredHeight: Kirigami.Units.gridUnit
                    radius: card.backend ? card.backend.tokenRadius("control") / 2 : 0
                    color: {
                        const loaded = card.backend ? card.backend.accents : null;
                        const c = loaded !== null ? card.backend.accentColor(card.accentName, card.previewDark) : undefined;
                        return c !== undefined && c.valid ? c : card.token("accent", Kirigami.Theme.highlightColor);
                    }
                }
            }
        }

        QQC2.Label {
            Layout.alignment: Qt.AlignHCenter
            text: card.text
            font.bold: card.checked
        }
    }
}