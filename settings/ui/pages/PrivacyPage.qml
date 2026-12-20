// SPDX-License-Identifier: MIT
// Pagina Privacidade (CF18, #142, RF18, RNF06): lista cada coletor de dados conhecido, o que ele envia, o padrao da imagem e o
// estado REAL agora. Backend C++ (PrivacyBackend, contrato do ADR 0006, adendo CF33): a lista vem do coletores.json lido por ele
// (sem XMLHttpRequest) e o estado vem da leitura de cada coletor; o que nao foi lido aparece como "Unknown", nunca como
// desligado. "Desligar tudo" fica desabilitado ate o PR seguinte da #142 (acao de administrador com aviso e senha). Sem rede:
// nenhum endereco da lista vira link. Textos e icone provisorios.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page

    // PrivacyBackend, criado pelo Shell (catalogo: source.backend). Nulo enquanto a pagina e solta.
    property var backend: null
    readonly property bool hasBackend: backend !== null
    readonly property var collectors: hasBackend ? backend.collectors : []

    // Contrato das paginas QML do app (ui/Main.qml): sem a lista de coletores a pagina fica indisponivel, com o motivo.
    readonly property string pageState: hasBackend && backend.available ? "ready" : "unavailable"
    readonly property string pageReason: hasBackend && backend.available ? "" : i18n("The list of data collectors could not be read.")

    title: i18n("Privacy")

    function stateText(state) {
        switch (state) {
        case "on":
            return i18n("On")
        case "off":
            return i18n("Off")
        case "absent":
            return i18n("Not installed")
        default:
            return i18n("Unknown")
        }
    }

    function defaultText(isoDefault) {
        return isoDefault === "absent" ? i18n("Not installed") : i18n("Off")
    }

    // De volta a esta janela (por exemplo depois de mudar algo num terminal): le o estado de novo.
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive && page.hasBackend) {
                page.backend.refresh()
            }
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18n("These programs can collect or send data about how you use the computer. DanOS ships all of them turned off.")
        }

        Kirigami.InlineMessage {
            objectName: "readingMessage"
            Layout.fillWidth: true
            visible: page.hasBackend && page.backend.reading
            type: Kirigami.MessageType.Information
            text: i18n("Reading the current state of each program.")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            QQC2.Button {
                objectName: "disableAllButton"
                text: i18n("Turn off all")
                icon.name: "dialog-ok-apply"
                enabled: false
                Accessible.name: text
                Accessible.description: i18n("Turns off every collector that is on, then reads the states again. Not available yet.")
            }
            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: i18n("Not available yet.")
            }
        }

        ColumnLayout {
            id: list
            objectName: "collectorList"
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Accessible.name: i18n("Data collectors")

            Repeater {
                model: page.collectors

                delegate: Kirigami.AbstractCard {
                    id: card

                    required property var modelData

                    objectName: "collector-" + modelData.id
                    Layout.fillWidth: true
                    Accessible.name: modelData.name + ", " + page.stateText(modelData.state)

                    contentItem: ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.Label {
                            objectName: "name-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            font.bold: true
                            text: card.modelData.name
                        }
                        QQC2.Label {
                            objectName: "sends-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: card.modelData.sends
                        }
                        QQC2.Label {
                            objectName: "default-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: i18n("Default in this image: %1", page.defaultText(card.modelData.isoDefault))
                        }
                        QQC2.Label {
                            objectName: "state-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: i18n("State now: %1", page.stateText(card.modelData.state))
                        }
                        QQC2.Label {
                            objectName: "admin-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            visible: card.modelData.needsAdmin === true
                            text: i18n("Turning this off needs an administrator.")
                        }
                    }
                }
            }
        }
    }
}
