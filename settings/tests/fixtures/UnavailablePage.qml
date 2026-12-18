// SPDX-License-Identifier: MIT
// Pagina de teste: declara "indisponivel" com a razao.
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Page {
    property string pageState: "unavailable"
    property string pageReason: "Sem Btrfs."

    title: "Unavailable page"
}