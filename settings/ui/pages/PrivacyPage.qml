// SPDX-License-Identifier: MIT
// Pagina Privacidade (CF18, #142, RF18, RNF06): lista cada coletor de dados conhecido, o que ele envia, o padrao da imagem e o
// estado REAL agora, e tem o "Desligar tudo". Backend C++ (PrivacyBackend, contrato do ADR 0006, adendo CF33): a lista vem do
// coletores.json lido por ele (a pagina nao le arquivo), o estado vem da leitura de cada coletor e o que nao foi lido aparece como
// "Unknown", nunca como desligado. "Desligar tudo" avisa antes; o que exige administrador passa por uma acao polkit separada,
// com senha, e o resultado aparece por coletor. Sem rede: nenhum endereco da lista vira link. Textos e icone provisorios.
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

    // O aviso de "Desligar tudo" esta aberto (os testes leem).
    readonly property bool confirming: confirmDialog.opened

    title: i18n("Privacy")

    // Nomes dos coletores que exigem administrador e ainda estao ligados ou desconhecidos.
    function adminNames() {
        const names = []
        for (let i = 0; i < collectors.length; ++i) {
            const c = collectors[i]
            if (c.needsAdmin && (c.state === "on" || c.state === "unknown")) {
                names.push(c.name)
            }
        }
        return names
    }

    function warningText() {
        const parts = [i18n("This turns off every program below that is on or whose state could not be read. Turning off apport also stops the local collection of crash reports. Nothing is sent over the network.")]
        const names = adminNames()
        if (names.length > 0) {
            parts.push(i18n("These need an administrator, so a separate window will ask for your password: %1", names.join(", ")))
        }
        return parts.join("\n\n")
    }

    function askDisableAll() {
        confirmDialog.open()
    }

    function cancelDisableAll() {
        confirmDialog.close()
    }

    function startDisableAll() {
        confirmDialog.close()
        if (hasBackend) {
            backend.disableAll()
        }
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

    function resultText(result) {
        switch (result) {
        case "unchanged":
            return i18n("Already off, nothing changed")
        case "disabled":
            return i18n("Turned off")
        case "unverified":
            return i18n("The command ran, but the state could not be confirmed as off")
        case "failed":
            return i18n("Could not be turned off")
        case "cancelled":
            return i18n("Not changed: administrator permission was not given")
        case "absent":
            return i18n("Not installed, nothing to do")
        default:
            return ""
        }
    }

    function outcomeText(outcome) {
        switch (outcome) {
        case "denied":
            return i18n("Administrator permission was not given, so the programs that need an administrator were not changed.")
        case "helperMissing":
            return i18n("The administrator helper is not installed, so the programs that need an administrator were not changed.")
        case "failed":
            return i18n("The administrator step failed. See the result of each program below.")
        default:
            return i18n("Finished. See the result of each program below.")
        }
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

    Kirigami.PromptDialog {
        id: confirmDialog
        objectName: "confirmDialog"
        title: i18n("Turn off all data collectors?")
        subtitle: page.warningText()
        dialogType: Kirigami.PromptDialog.Warning
        standardButtons: Kirigami.Dialog.Cancel
        customFooterActions: [
            Kirigami.Action {
                objectName: "confirmDisableAll"
                text: i18n("Turn off all")
                icon.name: "dialog-ok-apply"
                onTriggered: page.startDisableAll()
            }
        ]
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

        Kirigami.InlineMessage {
            objectName: "outcomeMessage"
            Layout.fillWidth: true
            visible: page.hasBackend && page.backend.outcome !== ""
            type: page.hasBackend && page.backend.outcome === "done" ? Kirigami.MessageType.Information : Kirigami.MessageType.Warning
            text: page.hasBackend ? page.outcomeText(page.backend.outcome) : ""
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            QQC2.Button {
                objectName: "disableAllButton"
                text: i18n("Turn off all")
                icon.name: "dialog-ok-apply"
                enabled: page.hasBackend && page.backend.canDisableAll
                Accessible.name: text
                Accessible.description: i18n("Asks for confirmation, then turns off every program that is on or unknown. Programs that need an administrator are turned off in a separate step that asks for your password.")
                onClicked: page.askDisableAll()
            }
            QQC2.Label {
                objectName: "disableAllReason"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: !page.hasBackend ? "" : page.backend.busy ? i18n("Turning off. A window may ask for your administrator password.") : page.backend.reading ? i18n("Reading the current state.") : page.backend.canDisableAll ? i18n("Asks for confirmation first.") : i18n("Nothing to turn off: every program is off or not installed.")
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
                            objectName: "result-" + card.modelData.id
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            visible: card.modelData.result !== ""
                            text: card.modelData.result !== "" ? i18n("Result: %1", page.resultText(card.modelData.result)) : ""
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
