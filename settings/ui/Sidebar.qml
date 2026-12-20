// SPDX-License-Identifier: MIT
// Barra lateral agrupada: uma view do modelo do catalogo (SidebarModel). Os grupos viram
// cabecalhos de secao. So componentes padrao do Kirigami e do Qt Quick Controls; nenhum
// valor de design proprio.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

ListView {
    id: root

    // O Shell (modelo e pagina aberta); o Main.qml passa.
    required property var shell
    // Pagina aberta agora, para marcar o item.
    readonly property string openPageId: shell.currentPageId

    // O usuario escolheu uma pagina (clique ou Enter).
    signal pageRequested(string pageId)
    // Ctrl+F com o foco na lista: o atalho da janela pode nao chegar (D4); a tecla chega aqui.
    signal findRequested()

    // Nomes acessiveis de todos os itens, na ordem (usado pelo teste de acessibilidade).
    function accessibleNames() {
        const names = []
        for (let i = 0; i < count; ++i) {
            const item = itemAtIndex(i)
            names.push(item ? item.Accessible.name : "")
        }
        return names
    }

    // Seleciona e abre a pagina `pageId` como se o usuario a tivesse escolhido.
    function activate(pageId) {
        const i = shell.sidebar.indexOfPage(pageId)
        if (i >= 0) {
            currentIndex = i
            pageRequested(pageId)
        }
    }

    objectName: "sidebar"
    Layout.fillWidth: true
    Layout.preferredHeight: contentHeight
    interactive: false
    model: shell.sidebar
    keyNavigationEnabled: true
    keyNavigationWraps: false
    activeFocusOnTab: true
    currentIndex: 0

    // Segue a pagina aberta, venha o pedido do clique, do teclado ou de fora do app.
    Connections {
        target: root.shell
        function onPageChanged() {
            root.currentIndex = Math.max(0, root.shell.sidebar.indexOfPage(root.shell.currentPageId))
        }
    }

    Accessible.role: Accessible.List
    Accessible.name: i18n("Settings pages")

    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            root.findRequested()
            event.accepted = true
        }
    }
    Keys.onReturnPressed: event => openCurrent(event)
    Keys.onEnterPressed: event => openCurrent(event)
    function openCurrent(event) {
        if (currentIndex >= 0 && currentItem) {
            pageRequested(currentItem.pageId)
        }
        event.accepted = true
    }

    section.property: "groupTitle"
    section.criteria: ViewSection.FullString
    section.delegate: Kirigami.ListSectionHeader {
        required property string section
        width: root.width
        label: i18n(section)
        Accessible.role: Accessible.Heading
        Accessible.name: label
    }

    // Foco visivel: contorno na cor de foco do tema, so quando a lista tem o foco.
    highlight: Rectangle {
        color: "transparent"
        border.width: root.activeFocus ? 2 : 0
        border.color: Kirigami.Theme.focusColor
    }

    delegate: QQC2.ItemDelegate {
        id: delegate

        required property int index
        required property string pageId
        required property string title
        required property string iconName
        required property string description

        width: ListView.view.width
        text: i18n(title)
        icon.name: iconName
        highlighted: pageId === root.openPageId
        focusPolicy: Qt.NoFocus // o foco fica na lista; as setas movem o item atual

        Accessible.role: Accessible.ListItem
        Accessible.name: text
        Accessible.description: description.length > 0 ? i18n(description) : ""

        onClicked: {
            root.currentIndex = index
            root.forceActiveFocus()
            root.pageRequested(pageId)
        }
    }
}
