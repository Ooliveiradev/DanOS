// SPDX-License-Identifier: MIT
// Area da pagina quando ela nao esta pronta: falha ao carregar, indisponivel ou sem permissao.
// Mostra so texto para o usuario, nunca um comando (RF26).
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Page {
    id: root

    required property var shell

    title: shell.currentTitle.length > 0 ? i18n(shell.currentTitle) : shell.appName

    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 4
        icon.name: root.shell.pageState === "error" ? "dialog-error" : "dialog-information"
        text: root.shell.pageMessage
        Accessible.name: text
    }
}
