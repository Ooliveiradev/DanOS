// SPDX-License-Identifier: MIT
// Servicos do sistema de que algumas paginas dependem (CF25, #152). O modulo do KDE carrega mesmo sem o
// servico, mas a pagina ficaria vazia ou enganosa; por isso o shell confere antes e mostra "indisponivel".
// So le o estado (soquete e barramento de sessao): nunca inicia nem para servico.
#pragma once

#include <QString>

namespace ServiceCheck
{
// `name` e um dos nomes de Catalog::knownServices(): "pipewire" (soquete do PipeWire na pasta de execucao
// do usuario) ou "compositor" (o KWin registrado no barramento de sessao). Nome desconhecido: false.
bool isRunning(const QString &name);

// Caminho do soquete do PipeWire que o cliente usaria (PIPEWIRE_REMOTE, PIPEWIRE_RUNTIME_DIR e
// XDG_RUNTIME_DIR, como a libpipewire); vazio se nao der para saber.
QString pipewireSocketPath();
}
