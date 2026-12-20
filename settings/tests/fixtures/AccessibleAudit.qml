// SPDX-License-Identifier: MIT
// Auditoria de acessibilidade (CF33, #160): percorre a arvore de uma pagina e lista os controles que o
// teclado alcanca (activeFocusOnTab) mas que nao tem nome acessivel (heuristica: Accessible.name, texto ou titulo;
// pode superestimar, entao o resultado e lista de candidatos para o roteiro com leitor de tela real). Vale para a pagina hospedada de um KCM do
// KDE, que o app nao altera: o resultado e relatorio, nao reprovacao (os achados vao para o roteiro do dono).
import QtQuick

QtObject {
    // Nome acessivel de um item: Accessible.name e, na falta dele, o texto ou o titulo que o Qt expoe como nome.
    function nameOf(item) {
        const named = item.Accessible ? item.Accessible.name : ""
        if (typeof named === "string" && named.length > 0) {
            return named
        }
        for (const key of ["text", "title", "placeholderText", "currentText", "displayText"]) {
            if (typeof item[key] === "string" && item[key].length > 0) {
                return item[key]
            }
        }
        return ""
    }

    function describe(item) {
        const cls = String(item).split("_QML")[0].split("(")[0]
        return item.objectName.length > 0 ? cls + "#" + item.objectName : cls
    }

    function walk(item, report, depth) {
        if (!item || depth > 60) {
            return
        }
        if (item.visible && item.activeFocusOnTab === true) {
            report.controls += 1
            if (nameOf(item).length === 0) {
                report.unnamed.push(describe(item))
            }
        }
        const kids = item.children
        for (let i = 0; i < kids.length; ++i) {
            walk(kids[i], report, depth + 1)
        }
        if (item.contentItem && item.contentItem !== item) {
            walk(item.contentItem, report, depth + 1)
        }
    }

    function audit(root) {
        const report = {"controls": 0, "unnamed": []}
        walk(root, report, 0)
        return report
    }
}
