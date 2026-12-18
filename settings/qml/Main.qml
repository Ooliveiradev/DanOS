// SPDX-License-Identifier: MIT
// Janela do prototipo (CF21, #148): barra lateral de 3 itens e a pagina do KCM hospedado.
// So componentes padrao do Kirigami. Nada de design proprio; os textos sao provisorios.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ApplicationWindow {
    id: win

    // `appName`, `sidebar` (lista de {title, module}) e `host` vem do C++.
    title: appName
    width: Kirigami.Units.gridUnit * 50
    height: Kirigami.Units.gridUnit * 34
    visible: true

    function openModule(id) {
        pageStack.clear();
        if (host.open(id)) {
            pageStack.push(host.mainUi);
            host.notifyPageShown();
        } else {
            pageStack.push(emptyPage);
        }
    }

    globalDrawer: Kirigami.GlobalDrawer {
        modal: false
        collapsible: false
        actions: [
            Kirigami.Action {
                text: win.sidebar[0].title
                onTriggered: win.openModule(win.sidebar[0].module)
            },
            Kirigami.Action {
                text: win.sidebar[1].title
                onTriggered: win.openModule(win.sidebar[1].module)
            },
            Kirigami.Action {
                text: win.sidebar[2].title
                onTriggered: win.openModule(win.sidebar[2].module)
            }
        ]
    }

    pageStack.initialPage: emptyPage

    Kirigami.Page {
        id: emptyPage
        title: win.title
        Kirigami.InlineMessage {
            anchors.left: parent.left
            anchors.right: parent.right
            visible: host.error.length > 0
            type: Kirigami.MessageType.Error
            text: host.error
        }
    }

    // Os mesmos tres botoes do systemsettings: so aparecem se o modulo pede.
    footer: QQC2.ToolBar {
        visible: host.showApply || host.showDefaults
        RowLayout {
            anchors.fill: parent
            QQC2.Button {
                text: "Padrões"
                visible: host.showDefaults
                enabled: !host.representsDefaults
                onClicked: host.restoreDefaults()
            }
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: "Restaurar"
                visible: host.showApply
                enabled: host.needsSave
                onClicked: host.reset()
            }
            QQC2.Button {
                text: "Aplicar"
                visible: host.showApply
                enabled: host.needsSave
                onClicked: host.apply()
            }
        }
    }

    property var sidebar: []
    Component.onCompleted: {
        // Entra pela barra lateral: o primeiro item e o que o teste abre.
        if (startupModule.length > 0) {
            openModule(startupModule);
        }
    }
}