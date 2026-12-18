// SPDX-License-Identifier: MIT
// Pagina de teste: pronta. Mostra o contrato minimo de uma pagina QML propria.
import QtQuick
import org.kde.kirigami as Kirigami

Kirigami.Page {
    // Estado declarado (opcional; o padrao e "ready").
    property string pageState: "ready"
    // Entradas de busca para a #150: id, texto e ancora.
    readonly property var searchEntries: [{"id": "ok-entry", "text": "Entry", "anchor": "top"}]

    title: "Ok page"
}