// SPDX-License-Identifier: MIT
// Linha de comando e instancia unica das Configuracoes (CF22, #149): a opcao --page, a
// validacao do id contra o catalogo e o tratamento de uma segunda execucao (que chega por
// KDBusService como lista de argumentos). Sem QML: a janela so recebe o que sai daqui.
#pragma once

#include "catalog.h"

#include <QString>
#include <QStringList>
#include <functional>
#include <optional>

class QCommandLineParser;
class QWindow;
class Shell;

namespace Launch
{
// Nome da opcao: `--page <id>`.
QString pageOptionName();

// Declara --help, --version e --page no `parser`, com os textos traduzidos. A ajuda lista os
// ids de pagina do `catalog`.
void setupParser(QCommandLineParser &parser, const Catalog &catalog);

// Frase de erro (traduzida) se o `parser` ja analisado recebeu argumentos soltos, que o app nao
// aceita; vazio se esta tudo certo.
QString unexpectedArguments(const QCommandLineParser &parser);

// O valor de --page no `parser` ja analisado; sem valor se a opcao nao foi dada (`--page=` conta
// como dada, com texto vazio).
std::optional<QString> requestedPage(const QCommandLineParser &parser);

// Pagina a abrir para o pedido `requested` (o valor de --page, se foi dado). Sem pedido: a
// primeira pagina, sem aviso. Id desconhecido (inclusive vazio): a primeira pagina, com `warning`
// preenchido (frase pronta, traduzida, uma linha). Sem nenhuma pagina: texto vazio.
QString resolvePage(const Catalog &catalog, const std::optional<QString> &requested, QString *warning);

// Trata uma segunda execucao do app, vista pela instancia que ja esta aberta. `arguments` e a
// lista completa da outra execucao (inclui o nome do programa). Abre a pagina pedida (se
// houver --page; id desconhecido abre a primeira e preenche `warning`), mostra e traz a janela
// para a frente. Devolve false se os argumentos nao sao validos (`warning` tem o motivo); a
// janela ainda vem para a frente, pois o usuario tentou abrir o app.
//
// A janela e ativada com o token xdg-activation da segunda execucao (`activationToken()`), sem o
// qual o KWin do Wayland so pisca o botao no painel. `activator` troca a ativacao real (teste).
using WindowActivator = std::function<void(QWindow *window, const QString &token)>;
bool handleActivation(const QStringList &arguments, const Catalog &catalog, Shell *shell, QWindow *window, QString *warning, const WindowActivator &activator = {});

// Token de ativacao (xdg-activation) que o KDBusService da primeira instancia deixa em
// XDG_ACTIVATION_TOKEN enquanto trata a segunda execucao (o da execucao que veio de um lancador).
// Vazio se nao veio nenhum.
QString activationToken();

// Ativacao real: repassa o token ao KWindowSystem e pede a ativacao da janela (Wayland e X11).
void activateWindowWithToken(QWindow *window, const QString &token);
} // namespace Launch
