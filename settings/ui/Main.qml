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

    // Pagina QML propria criada por esta janela (a do KCM pertence ao modulo hospedado).
    property Item qmlPage: null

    title: shell.appName
    width: Kirigami.Units.gridUnit * 50
    height: Kirigami.Units.gridUnit * 34
    visible: true

    // Larga a pagina atual. O KCM hospedado morre junto com o modulo, entao a pilha
    // precisa soltar o item antes (o Shell avisa por aboutToChangePage).
    function dropPage() {
        pageStack.clear()
        if (qmlPage) {
            qmlPage.destroy()
            qmlPage = null
        }
        shownKind = "none"
    }

    function loadQmlPage(url) {
        const comp = Qt.createComponent(url)
        if (comp.status !== Component.Ready) {
            shell.reportLoadError(comp.errorString())
            return null
        }
        const item = comp.createObject(null)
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

    function focusSidebar() {
        sidebar.forceActiveFocus()
    }

    Connections {
        target: win.shell
        function onAboutToChangePage() { win.dropPage() }
        function onPageChanged() { win.showCurrent() }
    }

    Component.onCompleted: {
        if (shell.initialPageId.length > 0) {
            shell.openPage(shell.initialPageId)
        } else {
            showMessage()
        }
    }

    // Esc leva o foco de volta para a barra lateral.
    Shortcut {
        sequence: "Escape"
        enabled: !sidebar.activeFocus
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
            Sidebar {
                id: sidebar
                shell: win.shell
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
    // O Kirigami coloca o rodape a partir da borda da janela, sob a lateral; a barra
    // acompanha a area da pagina (x da pilha de paginas) para Aplicar ficar na borda direita.
    footer: Item {
        id: footerRoot
        visible: win.shownKind === "kcm" && (win.shell.host.showApply || win.shell.host.showDefaults)
        implicitHeight: footerBar.implicitHeight
        QQC2.ToolBar {
            id: footerBar
            x: {
                footerRoot.width // refaz a conta quando o rodape muda de tamanho
                win.pageStack.x
                return win.pageStack.mapToItem(footerRoot, 0, 0).x
            }
            width: win.pageStack.width
            RowLayout {
                anchors.fill: parent
                QQC2.Button {
                    text: i18n("Defaults")
                    visible: win.shell.host.showDefaults
                    enabled: !win.shell.host.representsDefaults
                    onClicked: win.shell.host.restoreDefaults()
                }
                Item {
                    Layout.fillWidth: true
                }
                QQC2.Button {
                    text: i18n("Reset")
                    visible: win.shell.host.showApply
                    enabled: win.shell.host.needsSave
                    onClicked: win.shell.host.reset()
                }
                QQC2.Button {
                    text: i18n("Apply")
                    visible: win.shell.host.showApply
                    enabled: win.shell.host.needsSave
                    onClicked: win.shell.host.apply()
                }
            }
        }
    }
}
