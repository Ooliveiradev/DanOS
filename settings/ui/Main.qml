// SPDX-License-Identifier: MIT
// Janela das Configuracoes (CF22, #149): barra lateral agrupada a esquerda, pagina a direita e
// os botoes Aplicar, Restaurar e Padroes que o modulo hospedado pede (buttons()). So
// componentes padrao do Kirigami; textos provisorios, em ingles como origem (KI18n traduz).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ApplicationWindow {
    id: win

    // O Shell (C++): catalogo, pagina aberta e estado dela.
    required property var shell

    // Estado visivel da area da pagina, para os testes: "none", "kcm", "qml" ou "message".
    property string shownKind: "none"
    readonly property string shownMessage: shownKind === "message" ? shell.pageMessage : ""
    readonly property int pageDepth: pageStack.depth
    property alias sidebarItem: sidebar
    property alias searchBox: searchBox
    // Ultimo controle focado por um resultado da busca (objectName), para os testes.
    property string focusedAnchor: ""
    // A barra de botoes Aplicar, Restaurar e Padroes (para os testes de geometria).
    readonly property Item buttonBar: footerBar
    // A faixa de subpaginas no alto da area da pagina (para os testes).
    readonly property Item subPageBar: subPageBarItem

    // Pagina QML propria criada por esta janela (a do KCM pertence ao modulo hospedado).
    property Item qmlPage: null

    title: shell.appName
    width: Kirigami.Units.gridUnit * 50
    height: Kirigami.Units.gridUnit * 34
    visible: true

    // Larga a pagina atual. O KCM hospedado morre junto com o modulo, entao a pilha
    // precisa soltar o item antes (o Shell avisa por aboutToChangePage).
    function dropPage() {
        // Antes de limpar a pilha: a limpeza nao pode ser lida como "o usuario voltou" (Connections abaixo).
        shownKind = "none"
        pageStack.clear()
        if (qmlPage) {
            // Contrato do backend (ADR 0006, adendo CF33): o Shell destroi o backend logo depois. A pagina o solta
            // antes, porque o destroy() abaixo so age na volta ao laco de eventos.
            if (typeof qmlPage.backend !== "undefined") {
                qmlPage.backend = null
            }
            qmlPage.destroy()
            qmlPage = null
        }
        focusedAnchor = ""
        pendingAnchor = ""
    }

    function loadQmlPage(url) {
        const comp = Qt.createComponent(url)
        if (comp.status !== Component.Ready) {
            shell.reportLoadError(comp.errorString())
            return null
        }
        // Pagina com backend (catalogo: source.backend): o Shell cria o objeto e a pagina o recebe na criacao, na
        // propriedade `backend` (ADR 0006, adendo CF33). Pagina sem backend nao recebe nada.
        const item = shell.backend ? comp.createObject(null, {"backend": shell.backend}) : comp.createObject(null)
        if (!item) {
            shell.reportLoadError(comp.errorString())
            return null
        }
        return item
    }

    function showMessage() {
        pageStack.push(messageComponent, {"shell": win.shell})
        shownKind = "message"
    }

    // Monta a area da pagina conforme o estado do Shell.
    function showCurrent() {
        // O Kirigami leva o foco para a pagina nova; quem navega pela lista continua nela.
        const keepFocus = sidebar.activeFocus
        buildCurrent()
        if (keepFocus) {
            sidebar.forceActiveFocus()
        }
    }

    function buildCurrent() {
        dropPage()
        if (shell.pageState === "ready") {
            if (shell.pageKind === "kcm") {
                if (shell.host.mainUi) {
                    pageStack.push(shell.host.mainUi)
                    // Subpaginas que o modulo ja empilhou ao abrir (o kcm_users abre os detalhes do usuario atual).
                    for (let i = 0; i < shell.host.depth - 1; ++i) {
                        const sub = shell.host.subPage(i)
                        if (sub) {
                            pageStack.push(sub)
                        }
                    }
                    shownKind = "kcm"
                    return
                }
                shell.reportLoadError("module without a main UI")
            } else if (shell.pageKind === "qml") {
                const page = loadQmlPage(shell.qmlSource)
                if (page) {
                    // Contrato da pagina: `pageState` e `pageReason` opcionais.
                    const declared = (typeof page.pageState === "string") ? page.pageState : "ready"
                    shell.reportPageState(declared, (typeof page.pageReason === "string") ? page.pageReason : "")
                    if (shell.pageState === "ready") {
                        qmlPage = page
                        pageStack.push(page)
                        shownKind = "qml"
                        return
                    }
                    page.destroy()
                }
            }
        }
        showMessage()
    }

    // kcm.push() e kcm.pop() do modulo hospedado depois de aberto (ADR 0006, item 7).
    Connections {
        target: win.shell.host
        function onSubPagePushed(page) {
            if (win.shownKind === "kcm" && page) {
                win.pageStack.push(page)
            }
        }
        function onSubPageRemoved() {
            // O modulo ja tirou a pagina da conta dele: a pilha so recua se ainda tem uma a mais (se a janela voltou
            // primeiro, ver abaixo, as duas ja concordam).
            if (win.shownKind === "kcm" && win.pageStack.depth > win.shell.host.depth) {
                win.pageStack.pop()
            }
        }
    }

    // Voltar pela janela (botao Voltar do Kirigami, Backspace, gesto): o modulo nao fica sabendo, e a conta dele
    // (depth, e o proximo kcm.pop()) sairia do compasso com a pilha. A janela devolve a subpagina ao modulo.
    Connections {
        target: win.pageStack
        function onPageRemoved(page) {
            if (win.shownKind === "kcm" && win.pageStack.depth < win.shell.host.depth) {
                win.shell.host.dropLastSubPage()
            }
        }
    }

    function focusSidebar() {
        sidebar.forceActiveFocus()
    }

    // Procura, na pagina aberta, o controle com este objectName (ancora de um resultado da busca).
    function findAnchor(item, name, depth) {
        if (!item || depth > 40) {
            return null
        }
        if (item.objectName === name) {
            return item
        }
        const kids = item.children
        for (let i = 0; i < kids.length; ++i) {
            const hit = findAnchor(kids[i], name, depth + 1)
            if (hit) {
                return hit
            }
        }
        // O conteudo de uma Flickable ou ScrollView fica no contentItem.
        if (item.contentItem && item.contentItem !== item) {
            return findAnchor(item.contentItem, name, depth + 1)
        }
        return null
    }

    // Leva o foco ao controle da ancora (o foco visivel e o destaque); sem ele, volta a lista.
    property string pendingAnchor: ""
    function focusAnchor(name) {
        const target = findAnchor(pageStack.currentItem, name, 0)
        if (target) {
            target.forceActiveFocus(Qt.ShortcutFocusReason)
            focusedAnchor = name
            // O Kirigami pode mover o foco para a pagina quando a pilha assenta: repete uma vez.
            pendingAnchor = name
            anchorRetry.restart()
        } else {
            focusedAnchor = ""
            pendingAnchor = ""
            focusSidebar()
        }
    }

    Timer {
        id: anchorRetry
        interval: 150
        onTriggered: {
            const name = win.pendingAnchor
            win.pendingAnchor = ""
            const target = name.length > 0 ? win.findAnchor(win.pageStack.currentItem, name, 0) : null
            const f = win.activeFocusItem
            // So repete se o foco foi para a propria pagina; quem ja escolheu outro controle fica onde esta.
            if (target && win.focusedAnchor === name && (!f || f === win.pageStack.currentItem)) {
                target.forceActiveFocus(Qt.ShortcutFocusReason)
            }
        }
    }
    Connections {
        target: win.shell
        function onAboutToChangePage() {
            win.dropPage()
            // A pagina pode chegar de fora da busca (--page de uma segunda execucao): a lista de
            // resultados fecha e a barra lateral volta a mostrar a pagina aberta.
            searchBox.reset()
        }
        function onPageChanged() { win.showCurrent() }
        function onAnchorRequested(anchor) { win.focusAnchor(anchor) }
    }

    Component.onCompleted: {
        shell.attachFindShortcut(win)
        if (shell.initialPageId.length > 0) {
            shell.openPage(shell.initialPageId)
        } else {
            showMessage()
        }
    }

    // Esc so e nosso quando ninguem mais o usa: nao com a lista ja focada, nao em campo de
    // texto (TextInput/TextEdit, inclusive o de um SpinBox) e nao dentro de um popup ou dialogo
    // (o popup registra o proprio Esc; dois atalhos iguais ficariam ambiguos e nenhum agiria).
    function escapeIsFree() {
        const f = win.activeFocusItem
        if (!f || sidebar.activeFocus || searchBox.hasFocus) {
            return false
        }
        if (f instanceof TextInput || f instanceof TextEdit) {
            return false
        }
        for (let p = f; p; p = p.parent) {
            if (p === win.overlay) {
                return false
            }
        }
        return true
    }

    // Ctrl+F (D4) e tratado no C++ (FindShortcut, ligado em Component.onCompleted), antes do mapa de
    // atalhos do Qt: um Shortcut de QML com Ctrl+F ficava ambiguo com o do Kirigami.SearchField (e o de
    // um KCM que tenha busca), e o Qt nao disparava nenhum. Esta funcao diz quando a tecla e nossa:
    // nao dentro de um popup ou dialogo (um Manter/Reverter aberto fica com o foco) e nao no campo de
    // busca do proprio KCM (o Kirigami.SearchField dele, que tem `focusSequences`). A barra lateral e a
    // caixa moram no drawer, que tambem esta no overlay: ali a tecla vale.
    function findIsFree() {
        const f = win.activeFocusItem
        for (let p = f; p; p = p.parent) {
            if (p === searchBox || p === sidebar) {
                return true
            }
            if (p === win.overlay) {
                return false
            }
        }
        return !(f && ("focusSequences" in f))
    }

    // Leva o foco para a caixa de busca (chamada pelo FindShortcut).
    function focusSearch() {
        searchBox.focusField()
    }

    // Esc leva o foco de volta para a barra lateral.
    Shortcut {
        sequence: "Escape"
        enabled: win.escapeIsFree()
        onActivated: win.focusSidebar()
    }

    globalDrawer: Kirigami.GlobalDrawer {
        modal: false
        collapsible: false
        title: win.shell.appName
        titleIcon: win.shell.appIcon

        // Mede o titulo com a mesma fonte do cabecalho do drawer (Heading nivel 1).
        Kirigami.Heading {
            id: titleProbe
            visible: false
            text: win.shell.appName
        }

        // topContent: a lista fica logo abaixo do titulo, nao no fim do drawer.
        topContent: [
            SearchBox {
                id: searchBox
                shell: win.shell
                onCloseRequested: win.focusSidebar()
            },
            Sidebar {
                id: sidebar
                shell: win.shell
                visible: !searchBox.active
                // O drawer ajusta a largura ao conteudo; sem isto o titulo (icone, espaco e
                // texto) encostava na borda e era cortado quando o nome e longo.
                implicitWidth: Math.max(Kirigami.Units.gridUnit * 14,
                                        titleProbe.implicitWidth + Kirigami.Units.iconSizes.medium
                                        + Kirigami.Units.gridUnit * 2)
                onPageRequested: pageId => win.shell.openPage(pageId)
            }
        ]
    }

    Component {
        id: messageComponent
        PageMessage {
            shell: win.shell
        }
    }

    // Os mesmos tres botoes do systemsettings: so aparecem se o modulo pede (buttons()).
    // Nao usa `footer` da janela: o Kirigami prende footer.x em -contentItem.x, e com a lateral
    // aberta a barra comecava fora da janela, com Padroes sob a lateral (provado pelo teste
    // footerButtonsStayInPageArea). Aqui a barra e filha da area de conteudo, presa a pilha de
    // paginas: segue a largura util ao lado da lateral, aberta ou recolhida.
    pageStack.anchors.bottomMargin: footerBar.visible ? footerBar.height : 0
    pageStack.anchors.topMargin: subPageBarItem.visible ? subPageBarItem.height : 0

    // Subpaginas (catalogo: parent, R24-5 #152): na pagina pai, uma linha por subpagina (a Luz noturna dentro de Tela); na subpagina,
    // o botao que volta ao pai. O ADR 0006 hospeda um modulo por pagina, entao a subpagina abre o proprio modulo.
    QQC2.ToolBar {
        id: subPageBarItem
        objectName: "subPageBar"
        position: QQC2.ToolBar.Header
        visible: win.shownKind !== "none" && (win.shell.parentPageId.length > 0 || win.shell.subPages.length > 0)
        anchors.left: win.pageStack.left
        anchors.right: win.pageStack.right
        anchors.bottom: win.pageStack.top
        RowLayout {
            anchors.fill: parent
            QQC2.ToolButton {
                objectName: "btnBackToParent"
                visible: win.shell.parentPageId.length > 0
                icon.name: "go-previous"
                text: win.shell.parentTitle.length > 0 ? i18n(win.shell.parentTitle) : ""
                Accessible.name: win.shell.parentTitle.length > 0 ? i18n("Back to %1", i18n(win.shell.parentTitle)) : ""
                onClicked: win.shell.openPage(win.shell.parentPageId)
            }
            Repeater {
                model: win.shell.subPages
                QQC2.ToolButton {
                    required property var modelData
                    objectName: "subPageLink-" + modelData.pageId
                    icon.name: modelData.iconName
                    text: i18n(modelData.title)
                    Accessible.name: text
                    onClicked: win.shell.openPage(modelData.pageId)
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }
    }

    QQC2.ToolBar {
        id: footerBar
        objectName: "buttonBar"
        position: QQC2.ToolBar.Footer
        visible: win.shownKind === "kcm" && (win.shell.host.showApply || win.shell.host.showDefaults)
        anchors.left: win.pageStack.left
        anchors.right: win.pageStack.right
        anchors.top: win.pageStack.bottom
        RowLayout {
            anchors.fill: parent
            QQC2.Button {
                objectName: "btnDefaults"
                Accessible.name: text
                text: i18n("Defaults")
                visible: win.shell.host.showDefaults
                enabled: !win.shell.host.representsDefaults
                onClicked: win.shell.host.restoreDefaults()
            }
            Item {
                Layout.fillWidth: true
            }
            QQC2.Button {
                objectName: "btnReset"
                Accessible.name: text
                text: i18n("Reset")
                visible: win.shell.host.showApply
                enabled: win.shell.host.needsSave
                onClicked: win.shell.host.reset()
            }
            QQC2.Button {
                objectName: "btnApply"
                Accessible.name: text
                text: i18n("Apply")
                visible: win.shell.host.showApply
                enabled: win.shell.host.needsSave
                onClicked: win.shell.host.apply()
            }
        }
    }
}
