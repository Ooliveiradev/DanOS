// SPDX-License-Identifier: MIT
// Backends C++ das paginas QML proprias do app (ADR 0006, adendo CF33). Uma pagina `qml` do catalogo pode
// declarar `"backend": "<nome>"`; o Shell cria o objeto ao abrir a pagina, entrega-o a ela (propriedade
// `backend`) e o destroi ao trocar de pagina ou encerrar, no mesmo ciclo de vida do ModuleHost dos KCMs.
// Nomes validos: Catalog::knownBackends().
#pragma once

#include <QObject>
#include <QString>

namespace PageBackends
{
// Cria o backend `name` com `parent` como dono; nullptr se o nome nao existe.
QObject *create(const QString &name, QObject *parent);
}
