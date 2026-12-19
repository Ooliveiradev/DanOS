// SPDX-License-Identifier: MIT
// Pagina de teste da busca (CF23, #150): o controle `target` e a ancora da opcao "Zebra switch".
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    title: "Anchor page"

    ColumnLayout {
        QQC2.Switch {
            objectName: "other"
            text: "Other"
        }
        QQC2.Switch {
            objectName: "target"
            text: "Target"
        }
    }
}