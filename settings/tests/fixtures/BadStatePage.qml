// SPDX-License-Identifier: MIT
// Pagina de teste DEFEITUOSA de proposito: declara um estado fora do contrato.
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Page {
    property string pageState: "maybe"

    title: "Bad state page"
}