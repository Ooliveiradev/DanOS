// SPDX-License-Identifier: MIT
// Pagina de teste: um campo de texto e um popup, para provar que o Esc do app nao rouba o
// Esc de quem o usa.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

Kirigami.Page {
    title: "Fields page"

    readonly property bool popupOpen: popup.opened
    readonly property bool fieldFocused: field.activeFocus
    function focusField() { field.forceActiveFocus() }
    function openPopup() { popup.open() }
    // Foco na pagina, fora do campo e do popup.
    function focusPageOnly() {
        field.focus = false
        forceActiveFocus()
    }

    QQC2.TextField {
        id: field
    }

    QQC2.Popup {
        id: popup
        focus: true
        modal: true
        QQC2.Button {
            text: "Inside"
        }
    }
}
