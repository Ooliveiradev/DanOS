#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Testes do danos-appearance (RF11, RF12). Rodam sem KDE: os comandos do
# Plasma sao substituidos por stubs em tests/appearance/stubs/.
# Falhas conhecidas do script atual usam `falha_conhecida` e ficam listadas
# na issue #35 (reescrita do script).

load helpers

setup() { preparar_ambiente; }

# T-APP-10
@test "T-APP-10: dark aplica o esquema escuro e grava THEME=dark" {
  run danos dark
  [ "$status" -eq 0 ]
  grep -qx 'THEME=dark' "$CONF"
  chamou 'plasma-apply-colorscheme BreezeDark'
}

@test "T-APP-10: dark usa DanOSDark quando instalado" {
  export STUB_AVAILABLE='BreezeDark DanOSDark'
  run danos dark
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-colorscheme DanOSDark'
}

# T-APP-11
@test "T-APP-11: light aplica o esquema claro e grava THEME=light" {
  run danos light
  [ "$status" -eq 0 ]
  grep -qx 'THEME=light' "$CONF"
  chamou 'plasma-apply-colorscheme BreezeLight'
}

@test "T-APP-11: light usa DanOSLight quando instalado" {
  export STUB_AVAILABLE='BreezeLight DanOSLight'
  run danos light
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-colorscheme DanOSLight'
}

# T-APP-12
@test "T-APP-12: blur off grava blurEnabled false e recarrega o KWin por D-Bus" {
  run danos blur off
  [ "$status" -eq 0 ]
  grep -qx 'BLUR=off' "$CONF"
  chamou 'kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false'
  chamou 'dbus-send --session --dest=org.kde.KWin --type=method_call /KWin org.kde.KWin.reconfigure'
}

@test "T-APP-12: blur off aplica o tema de shell opaco quando instalado" {
  export STUB_AVAILABLE='danos-solid danos-glass'
  run danos blur off
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-desktoptheme danos-solid'
  nao_chamou 'plasma-apply-desktoptheme danos-glass'
}

# T-APP-13
@test "T-APP-13: blur on grava blurEnabled true" {
  run danos blur on
  [ "$status" -eq 0 ]
  grep -qx 'BLUR=on' "$CONF"
  chamou 'kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled true'
}

@test "T-APP-13: blur on aplica o tema de shell translucido quando instalado" {
  export STUB_AVAILABLE='danos-solid danos-glass'
  run danos blur on
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-desktoptheme danos-glass'
}

# T-APP-14
@test "T-APP-14: status imprime tema e vidro fosco" {
  run danos status
  [ "$status" -eq 0 ]
  [[ "$output" == *"Tema: dark"* ]]
  [[ "$output" == *"Vidro fosco: on"* ]]
}

@test "T-APP-14: status nao altera nada no sistema" {
  run danos status
  [ "$status" -eq 0 ]
  [ ! -s "$STUB_LOG" ]
  [ ! -e "$CONF" ]
}

# T-APP-15
@test "T-APP-15: argumento invalido sai com codigo 2 e mostra o uso" {
  run danos xyz
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

@test "T-APP-15: sem argumento sai com codigo 2 e mostra o uso" {
  run danos
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

@test "T-APP-15: blur com argumento invalido sai com codigo 2" {
  run danos blur talvez
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
  [ ! -e "$CONF" ]
}

@test "T-APP-15: --help mostra o uso e sai com codigo 0" {
  run danos --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

# T-APP-16
@test "T-APP-16: segunda execucao le o estado salvo em appearance.conf" {
  run danos light
  [ "$status" -eq 0 ]
  run danos blur off
  [ "$status" -eq 0 ]
  run danos status
  [[ "$output" == *"Tema: light"* ]]
  [[ "$output" == *"Vidro fosco: off"* ]]
}

@test "T-APP-16: blur preserva o tema salvo" {
  run danos light
  run danos blur off
  grep -qx 'THEME=light' "$CONF"
  grep -qx 'BLUR=off' "$CONF"
}

# T-APP-17
@test "T-APP-17: sem kwriteconfig6, usa kwriteconfig5" {
  remover_stub kwriteconfig6
  run danos blur off
  [ "$status" -eq 0 ]
  chamou 'kwriteconfig5 --file kwinrc --group Plugins --key blurEnabled false'
  nao_chamou 'kwriteconfig6'
}

# T-APP-18
@test "T-APP-18: sem kwriteconfig6 nem 5, mostra erro em pt-BR e nao grava nada" {
  falha_conhecida "script atual mostra 'command not found' e ja gravou appearance.conf (#35)"
  remover_stub kwriteconfig6
  remover_stub kwriteconfig5
  run danos blur off
  [ "$status" -ne 0 ]
  [[ "$output" == *"kwriteconfig"* ]]
  [[ "$output" == *"nao encontrado"* || "$output" == *"não encontrado"* ]]
  [ ! -e "$CONF" ]
  nao_chamou 'dbus-send'
}

# T-APP-19
@test "T-APP-19: apply repetido e idempotente" {
  run danos light
  [ "$status" -eq 0 ]
  : > "$STUB_LOG"
  run danos apply
  [ "$status" -eq 0 ]
  cp "$STUB_LOG" "$BATS_TEST_TMPDIR/primeira"
  cp "$CONF" "$BATS_TEST_TMPDIR/conf1"
  : > "$STUB_LOG"
  run danos apply
  [ "$status" -eq 0 ]
  diff "$BATS_TEST_TMPDIR/primeira" "$STUB_LOG"
  diff "$BATS_TEST_TMPDIR/conf1" "$CONF"
}

@test "T-APP-19: apply reaplica o estado salvo sem reescrever appearance.conf" {
  run danos light
  rm -f "$CONF"
  run danos apply
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-colorscheme BreezeDark'
  [ ! -e "$CONF" ]
}

# Isolamento
@test "grava apenas em XDG_CONFIG_HOME e so no kwinrc" {
  run danos light
  run danos blur off
  run danos apply
  [ "$status" -eq 0 ]
  # Nada novo no HOME fora de XDG_CONFIG_HOME.
  [ "$(find "$HOME" -mindepth 1 -not -path "$XDG_CONFIG_HOME" -not -path "$XDG_CONFIG_HOME/*" | wc -l)" -eq 0 ]
  # Toda gravacao de configuracao do KDE mira o kwinrc.
  grep -qE '^kwriteconfig' "$STUB_LOG"
  run grep -E '^kwriteconfig[56] ' "$STUB_LOG"
  [ "$(grep -cv -- '--file kwinrc ' <<< "$output")" -eq 0 ]
}

@test "respeita XDG_CONFIG_HOME customizado" {
  export XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/outro"
  run danos blur off
  [ "$status" -eq 0 ]
  [ -f "$BATS_TEST_TMPDIR/outro/danos/appearance.conf" ]
}
