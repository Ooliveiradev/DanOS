// SPDX-License-Identifier: MIT
// Caixa de busca no alto da barra lateral (CF23, #150), com a lista de resultados ou, sem
// texto, dos recentes. Enter ou clique abre o resultado; Esc fecha. So componentes padrao do
// Kirigami e do Qt Quick Controls; nenhum valor de design proprio.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ColumnLayout {
    id: root

    // O Shell (busca, recentes e abertura do resultado); o Main.qml passa.
    required property var shell

    // Aberta por Ctrl+F, clique ou Tab; fechada ao abrir um resultado, com Esc ou ao perder o foco
    // sem texto. Com texto digitado a lista fica sempre aberta.
    property bool opened: false
    readonly property bool active: opened || field.text.length > 0
    readonly property bool hasFocus: field.activeFocus || results.activeFocus || clearButton.activeFocus
    property alias field: field
    property alias results: results
    // Nomes acessiveis da caixa e da lista (para o teste de acessibilidade).
    readonly property string fieldAccessibleName: field.Accessible.name
    readonly property string listAccessibleName: results.Accessible.name
    // Texto lido pelo leitor de tela e mostrado acima da lista.
    readonly property string statusText: {
        if (shell.search.showingRecents) {
            return shell.search.count > 0 ? i18n("Recent") : i18n("Type to search the settings.")
        }
        return shell.search.noResults ? i18n("No settings match your search.")
                                      : i18np("%1 result", "%1 results", shell.search.count)
    }

    function focusField() {
        opened = true
        field.forceActiveFocus(Qt.ShortcutFocusReason)
        field.selectAll()
        // A barra lateral some (visible) e o Kirigami pode devolver o foco no mesmo ciclo: repete uma vez.
        Qt.callLater(function() {
            if (root.opened && !field.activeFocus) {
                field.forceActiveFocus(Qt.ShortcutFocusReason)
                field.selectAll()
            }
        })
    }

    // Limpa o texto e fecha a lista, sem mexer no foco.
    function reset() {
        field.text = ""
        opened = false
    }

    // Esc: fecha e devolve o foco a quem chamou (a barra lateral).
    signal closeRequested()
    function close() {
        reset()
        closeRequested()
    }

    // Abre o resultado da linha row.
    function openRow(row) {
        const id = shell.search.entryIdAt(row)
        if (id.length === 0) {
            return false
        }
        // Fecha antes: o foco final e o do controle da pagina, que o Main.qml leva.
        reset()
        return shell.openEntry(id)
    }

    spacing: Kirigami.Units.smallSpacing
    Layout.fillWidth: true

    Kirigami.SearchField {
        id: field
        objectName: "searchField"
        Layout.fillWidth: true
        Layout.margins: Kirigami.Units.smallSpacing
        placeholderText: i18n("Search settings")
        autoAccept: false
        // Sem o Ctrl+F proprio do Kirigami.SearchField: o da janela (FindShortcut) e o unico (D4).
        focusSequences: []
        activeFocusOnTab: true

        Accessible.name: i18n("Search settings")
        Accessible.description: i18n("Type to find pages and options. Press Down to reach the results.")

        onTextChanged: root.shell.search.query = text
        onActiveFocusChanged: {
            if (activeFocus) {
                // O foco inicial da janela nao abre a lista; Tab, clique e Ctrl+F abrem.
                if (focusReason !== Qt.OtherFocusReason && focusReason !== Qt.ActiveWindowFocusReason
                    && focusReason !== Qt.PopupFocusReason) {
                    root.opened = true
                }
            } else if (text.length === 0 && !results.activeFocus && !clearButton.activeFocus) {
                root.opened = false
            }
        }
        onAccepted: root.openRow(0)
        Keys.onDownPressed: event => {
            if (results.count > 0) {
                results.currentIndex = 0
                results.forceActiveFocus(Qt.TabFocusReason)
            }
            event.accepted = true
        }
        Keys.onEscapePressed: event => {
            root.close()
            event.accepted = true
        }
    }

    // Anuncia a quantidade de resultados ao leitor de tela.
    QQC2.Label {
        id: status
        objectName: "searchStatus"
        visible: root.active
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        wrapMode: Text.WordWrap
        text: root.statusText
        color: Kirigami.Theme.disabledTextColor
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    ListView {
        id: results
        objectName: "searchResults"
        visible: root.active && count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: visible ? contentHeight : 0
        interactive: false
        model: root.shell.search
        keyNavigationEnabled: true
        keyNavigationWraps: false
        activeFocusOnTab: true
        currentIndex: 0

        Accessible.role: Accessible.List
        Accessible.name: i18n("Search results")

        // Nomes acessiveis de todos os itens, na ordem (usado pelo teste de acessibilidade).
        function accessibleNames() {
            const names = []
            for (let i = 0; i < count; ++i) {
                const item = itemAtIndex(i)
                names.push(item ? item.Accessible.name : "")
            }
            return names
        }

        Keys.onReturnPressed: event => openCurrent(event)
        Keys.onEnterPressed: event => openCurrent(event)
        Keys.onEscapePressed: event => {
            root.close()
            event.accepted = true
        }
        // Seta para cima no primeiro item volta para a caixa.
        Keys.onUpPressed: event => {
            if (currentIndex <= 0) {
                field.forceActiveFocus(Qt.BacktabFocusReason)
            } else {
                decrementCurrentIndex()
            }
            event.accepted = true
        }
        function openCurrent(event) {
            root.openRow(currentIndex)
            event.accepted = true
        }

        highlight: Rectangle {
            color: "transparent"
            border.width: results.activeFocus ? 2 : 0
            border.color: Kirigami.Theme.focusColor
        }

        delegate: QQC2.ItemDelegate {
            id: delegate

            required property int index
            required property string entryId
            required property string title
            required property string pageTitle
            required property string groupTitle
            required property string iconName
            required property bool isOption

            // Opcao: "Pagina, Grupo"; pagina: so o grupo.
            readonly property string where: isOption ? i18n("%1, %2", pageTitle, groupTitle) : groupTitle

            width: ListView.view.width
            icon.name: iconName
            focusPolicy: Qt.NoFocus // o foco fica na lista; as setas movem o item atual

            contentItem: RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Icon {
                    source: delegate.iconName
                    implicitWidth: Kirigami.Units.iconSizes.smallMedium
                    implicitHeight: Kirigami.Units.iconSizes.smallMedium
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: delegate.title
                        elide: Text.ElideRight
                    }
                    QQC2.Label {
                        Layout.fillWidth: true
                        text: delegate.where
                        elide: Text.ElideRight
                        font: Kirigami.Theme.smallFont
                        color: Kirigami.Theme.disabledTextColor
                    }
                }
            }

            Accessible.role: Accessible.ListItem
            Accessible.name: title
            Accessible.description: where

            onClicked: {
                results.currentIndex = index
                root.openRow(index)
            }
        }
    }

    QQC2.Button {
        id: clearButton
        objectName: "clearRecents"
        visible: root.active && root.shell.search.showingRecents && root.shell.search.count > 0
        Layout.alignment: Qt.AlignRight
        Layout.rightMargin: Kirigami.Units.smallSpacing
        text: i18n("Clear")
        icon.name: "edit-clear-history"
        Accessible.name: i18n("Clear recent items")
        onClicked: {
            root.shell.search.clearRecents()
            field.forceActiveFocus(Qt.ShortcutFocusReason)
        }
    }
}
