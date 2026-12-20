// SPDX-License-Identifier: MIT
// Servicos do sistema de que algumas paginas dependem (CF25, #152). O modulo do KDE carrega mesmo sem o
// servico, mas a pagina ficaria vazia ou enganosa; por isso o shell confere antes e mostra "indisponivel".
// So le o estado (soquete e barramento de sessao): nunca inicia nem para servico.
#pragma once

#include <QString>

namespace ServiceCheck
{
// `name` e um dos nomes de Catalog::knownServices(): "pipewire" (soquete do PipeWire na pasta de execucao
// do usuario), "compositor" (o KWin registrado no barramento de sessao), "bluez" (org.bluez no barramento do
// sistema, ja rodando ou ativavel por D-Bus), "cups" (soquete do CUPS), "upower" (org.freedesktop.UPower no barramento
// do sistema, como o BlueZ), "powerdevil" (org.kde.Solid.PowerManagement no barramento de sessao), "accountsservice"
// (org.freedesktop.Accounts, como o BlueZ) ou "packagekit" (org.freedesktop.PackageKit, como o BlueZ), os dois no
// barramento do sistema. Nome desconhecido: false.
bool isRunning(const QString &name);

// Caminho do soquete do PipeWire que o cliente usaria (PIPEWIRE_REMOTE, PIPEWIRE_RUNTIME_DIR e
// XDG_RUNTIME_DIR, como a libpipewire); vazio se nao der para saber.
QString pipewireSocketPath();

// Endereco do barramento do sistema (DBUS_SYSTEM_BUS_ADDRESS ou o padrao do D-Bus).
QString systemBusAddress();

// Soquete do CUPS: CUPS_SERVER se for um caminho, senao /run/cups/cups.sock. Vazio quando CUPS_SERVER aponta
// para um servidor de rede (nao se confere, sem rede: RNF06).
QString cupsSocketPath();
}
