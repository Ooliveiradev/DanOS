// SPDX-License-Identifier: MIT
// Licencas e marca (CF20, #144): so QML, sem backend proprio. Mostra a nota de nao afiliacao (a mesma frase do
// TRADEMARKS.md; o tst_legalpage confere) e tres botoes que abrem, por clique, os textos instalados em
// /usr/share/doc/danos: LICENSE, THIRD-PARTY.md e TRADEMARKS.md. Os textos completos nao sao copiados para a pagina: o
// aplicativo de texto do usuario abre o arquivo empacotado. Nenhum acesso a rede; nenhum link abre sozinho.
// Layout e textos provisorios: decisao de design e de produto do dono (docs/configuracoes-paginas.md).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page

    // Pasta dos textos empacotados (os testes apontam para uma pasta temporaria).
    property string docDir: "/usr/share/doc/danos"
    // Quem abre o endereco: Qt.openUrlExternally por padrao; os testes trocam por um registro.
    property var openUrl: function (url) { return Qt.openUrlExternally(url) }
    // Ultimo endereco pedido e o aviso quando o sistema nao conseguiu abrir (so para a janela e para os testes).
    property string lastUrl: ""
    property string errorText: ""
    // Contrato das paginas QML do app: pagina sempre pronta.
    property string pageState: "ready"

    title: i18n("Licenses and trademarks")

    function openDoc(name) {
        const url = "file://" + docDir + "/" + name
        lastUrl = url
        if (openUrl(url)) {
            errorText = ""
        } else {
            errorText = i18n("Could not open %1. The file is installed with the system in %2.", name, docDir)
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        QQC2.Label {
            objectName: "notAffiliatedNote"
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("DanOS is based on Ubuntu, but it is not affiliated with Canonical and is not endorsed by Canonical.")
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            text: i18n("The full texts are installed with the system. Each button opens one of them in your text viewer.")
        }

        Kirigami.InlineMessage {
            objectName: "openError"
            Layout.fillWidth: true
            type: Kirigami.MessageType.Error
            visible: page.errorText.length > 0
            text: page.errorText
        }

        QQC2.Button {
            objectName: "licenseButton"
            icon.name: "document-open"
            text: i18n("Open the DanOS license (LICENSE)")
            onClicked: page.openDoc("LICENSE")
        }

        QQC2.Button {
            objectName: "thirdPartyButton"
            icon.name: "document-open"
            text: i18n("Open the third-party components (THIRD-PARTY.md)")
            onClicked: page.openDoc("THIRD-PARTY.md")
        }

        QQC2.Button {
            objectName: "trademarksButton"
            icon.name: "document-open"
            text: i18n("Open the trademark notice (TRADEMARKS.md)")
            onClicked: page.openDoc("TRADEMARKS.md")
        }
    }
}
