// SPDX-License-Identifier: MIT
// Pagina Atualizacoes (CF35, #162, RF35). Nao verifica nem instala nada: abre o Discover na secao de atualizacoes (o
// motor e o PackageKit, que o Discover usa) e mostra, so como aviso, que o sistema pede reinicio. Nunca reinicia o
// sistema. Textos provisorios (decisao de design e de produto do dono). Sem cor, icone ou texto de marca novo: o
// icone do botao e o do modulo de atualizacoes do KDE (system-software-update).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: root

    // O UpdatesBackend, que o app poe no contexto raiz do motor (main.cpp; os testes fazem o mesmo).
    // qmllint disable unqualified
    readonly property var backend: updatesBackend

    // Contrato das paginas QML do app (ui/Main.qml): sem o Discover a pagina fica indisponivel, com o motivo.
    readonly property string pageState: backend.discoverAvailable ? "ready" : "unavailable"
    readonly property string pageReason: backend.discoverAvailable ? "" : i18n("Discover is not installed.")

    title: i18n("Updates")

    // O backend vive o tempo do app: ao abrir a pagina le o estado de novo (o sistema pode ter pedido reinicio ou o Discover
    // ter sido instalado ou removido desde a ultima leitura).
    Component.onCompleted: root.backend.refresh()

    // De volta a esta janela (por exemplo depois de atualizar no Discover): le o aviso de reinicio de novo.
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive) {
                root.backend.refresh()
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Kirigami.InlineMessage {
            objectName: "restartMessage"
            Layout.fillWidth: true
            visible: root.backend.rebootRequired
            type: Kirigami.MessageType.Information
            text: i18n("A restart is needed to finish installing updates. Restart when it suits you: nothing restarts on its own.")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("Discover checks for updates and installs them when you ask. This page does not install anything by itself.")
        }

        QQC2.Button {
            objectName: "openDiscoverButton"
            icon.name: "system-software-update"
            text: i18n("Open Discover to check and install updates")
            onClicked: root.backend.openDiscoverUpdates()
        }

        Kirigami.InlineMessage {
            objectName: "launchErrorMessage"
            Layout.fillWidth: true
            visible: root.backend.launchFailed
            type: Kirigami.MessageType.Error
            text: i18n("Discover could not be opened.")
        }
    }
}
