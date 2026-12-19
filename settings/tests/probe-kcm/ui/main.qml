// SPDX-License-Identifier: MIT
// Pagina de teste do spike CF21 (#148). Nao e pagina do produto.
import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    Kirigami.FormLayout {
        QQC2.SpinBox {
            Kirigami.FormData.label: "Valor:"
            from: 0
            to: 100
            value: kcm.value
            onValueModified: kcm.value = value
        }
    }
}