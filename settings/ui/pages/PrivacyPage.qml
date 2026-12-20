// SPDX-License-Identifier: MIT
// Pagina Privacidade (CF18, #142, RF18, RNF06): lista cada coletor de dados conhecido, o que ele envia, o padrao desta
// imagem e o estado agora. So QML, sem backend proprio (ADR 0006: o contrato de pagina com backend C++ e do PR #192).
// Por isso a leitura do estado real e o "Desligar tudo" ainda nao existem: todo estado aparece como "Unknown" (a regra da
// issue: o que nao foi lido nunca aparece como desligado) e o botao fica desabilitado, com o motivo escrito na pagina.
// A lista vem de data/coletores.json (declarativo, validado por tests/settings/coletores.bats). Sem rede: o unico
// XMLHttpRequest e uma leitura do recurso local, e nenhum endereco da lista vira link.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page

    // Contrato da pagina (README, "Como criar uma pagina"): sem a lista de coletores a pagina fica indisponivel.
    readonly property var collectors: loadCollectors()
    property string pageState: collectors.length > 0 ? "ready" : "unavailable"
    property string pageReason: collectors.length > 0 ? "" : i18n("The list of data collectors could not be read.")

    // Estado de cada coletor, por id: "on", "off", "absent" ou "unknown". O leitor de estado (backend, depois do PR #192)
    // preenche este mapa; sem ele, tudo e "unknown".
    property var states: ({})
    readonly property bool canDisableAll: false

    title: i18n("Privacy")

    function loadCollectors() {
        try {
            const xhr = new XMLHttpRequest()
            // Recurso local do proprio app (qrc:), de forma sincrona: a lista e pequena e a pagina precisa dela para abrir.
            xhr.open("GET", Qt.resolvedUrl("../../data/coletores.json"), false)
            xhr.send()
            if ((xhr.status !== 0 && xhr.status !== 200) || xhr.responseText.length === 0) {
                console.warn("danos-settings: privacy: could not read coletores.json (status " + xhr.status + ")")
                return []
            }
            const doc = JSON.parse(xhr.responseText)
            if (doc.version !== 1 || !Array.isArray(doc.collectors)) {
                console.warn("danos-settings: privacy: unsupported coletores.json")
                return []
            }
            return doc.collectors
        } catch (e) {
            console.warn("danos-settings: privacy: could not read coletores.json: " + e)
            return []
        }
    }

    // Texto do idioma do usuario (pt-BR ou en-US, os dois do coletores.json).
    function localized(text) {
        if (!text) {
            return ""
        }
        return Qt.locale().name.indexOf("pt") === 0 ? text["pt-BR"] : text["en-US"]
    }

    function stateOf(id) {
        return states[id] !== undefined ? states[id] : "unknown"
    }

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

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18n("These programs can collect or send data about how you use the computer. DanOS ships all of them turned off.")
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            visible: page.collectors.length > 0
            type: Kirigami.MessageType.Information
            text: i18n("The current state of each program is not read yet, so every state shows as Unknown. A program is only shown as Off after its state is read.")
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            QQC2.Button {
                objectName: "disableAllButton"
                text: i18n("Turn off all")
                icon.name: "dialog-ok-apply"
                enabled: page.canDisableAll
                Accessible.name: text
                Accessible.description: i18n("Turns off every collector that is on, then reads the states again. Not available yet.")
            }
            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: i18n("Available when the current state can be read.")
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
                    Accessible.name: page.localized(modelData.name) + ", " + page.stateText(page.stateOf(modelData.id))

                    contentItem: ColumnLayout {
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.Label {
                            objectName: "name-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            font.bold: true
                            text: page.localized(card.modelData.name)
                        }
                        QQC2.Label {
                            objectName: "sends-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: page.localized(card.modelData.sends)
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
                            text: i18n("State now: %1", page.stateText(page.stateOf(card.modelData.id)))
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
