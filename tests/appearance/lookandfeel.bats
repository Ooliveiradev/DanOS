#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# danos-appearance com o Look and Feel org.danos.dark e org.danos.light (C4, #32, RF11).
# Rodam sem KDE: o plasma-apply-lookandfeel e os outros comandos do Plasma sao stubs.

load helpers

setup() { preparar_ambiente; }

# Numero da primeira linha do registro de chamadas que contem o texto (vazio se nao houver).
linha_da_chamada() { grep -nF -- "$1" "$STUB_LOG" | head -n 1 | cut -d: -f1; }

@test "T-LNF-01: dark aplica o Look and Feel org.danos.dark quando instalado" {
  export STUB_AVAILABLE='org.danos.dark org.danos.light DanOSDark danos-glass-dark'
  run danos dark
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-lookandfeel --apply org.danos.dark'
  nao_chamou '--apply org.danos.light'
  grep -qx 'THEME=dark' "$CONF"
}

@test "T-LNF-02: light aplica o Look and Feel org.danos.light quando instalado" {
  export STUB_AVAILABLE='org.danos.dark org.danos.light DanOSLight danos-glass-light'
  run danos light
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-lookandfeel --apply org.danos.light'
  nao_chamou '--apply org.danos.dark'
  grep -qx 'THEME=light' "$CONF"
}

@test "T-LNF-03: o Look and Feel vem antes do esquema, do destaque e do tema do shell" {
  export STUB_AVAILABLE='org.danos.dark DanOSDark danos-glass-dark'
  run danos accent pink
  [ "$status" -eq 0 ]
  # Troca do tema de modo, ja com destaque salvo: as 3 chamadas da cor de destaque continuam.
  : > "$STUB_LOG"
  run danos dark
  [ "$status" -eq 0 ]
  local lnf esquema chave destaque tema
  lnf=$(linha_da_chamada 'plasma-apply-lookandfeel --apply org.danos.dark')
  esquema=$(linha_da_chamada 'plasma-apply-colorscheme DanOSDark')
  chave=$(linha_da_chamada '--key AccentColor')
  destaque=$(linha_da_chamada 'plasma-apply-colorscheme --accent-color')
  tema=$(linha_da_chamada 'plasma-apply-desktoptheme danos-glass-dark')
  [ -n "$lnf" ] && [ -n "$esquema" ] && [ -n "$chave" ] && [ -n "$destaque" ] && [ -n "$tema" ]
  [ "$lnf" -lt "$esquema" ]
  [ "$esquema" -lt "$chave" ]
  [ "$chave" -lt "$destaque" ]
  [ "$destaque" -lt "$tema" ]
}

@test "T-LNF-04: com o vidro desligado o tema do shell final e o opaco, mesmo com o Look and Feel" {
  export STUB_AVAILABLE='org.danos.light DanOSLight danos-glass-light danos-solid-light'
  run danos blur off
  [ "$status" -eq 0 ]
  : > "$STUB_LOG"
  run danos light
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-lookandfeel --apply org.danos.light'
  local lnf tema
  lnf=$(linha_da_chamada 'plasma-apply-lookandfeel --apply org.danos.light')
  tema=$(linha_da_chamada 'plasma-apply-desktoptheme danos-solid-light')
  [ "$lnf" -lt "$tema" ]
  nao_chamou 'plasma-apply-desktoptheme danos-glass-light'
}

@test "T-LNF-05: sem o Look and Feel instalado, usa so o caminho antigo, sem aviso" {
  export STUB_AVAILABLE='DanOSDark danos-glass-dark'
  run danos dark
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  nao_chamou '--apply'
  chamou 'plasma-apply-colorscheme DanOSDark'
  chamou 'plasma-apply-desktoptheme danos-glass-dark'
}

@test "T-LNF-06: sem o plasma-apply-lookandfeel, usa so o caminho antigo, sem aviso" {
  export STUB_AVAILABLE='org.danos.dark DanOSDark danos-glass-dark'
  remover_stub plasma-apply-lookandfeel
  run danos dark
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  chamou 'plasma-apply-colorscheme DanOSDark'
  chamou 'plasma-apply-desktoptheme danos-glass-dark'
}

@test "T-LNF-07: falha no Look and Feel avisa em pt-BR e o resto e aplicado" {
  export STUB_AVAILABLE='org.danos.dark DanOSDark danos-glass-dark'
  export STUB_FAIL_LOOKANDFEEL=1
  run danos dark
  [ "$status" -eq 0 ]
  [[ "$output" == *"nao foi possivel aplicar o Look and Feel org.danos.dark"* ]]
  chamou 'plasma-apply-colorscheme DanOSDark'
  chamou 'plasma-apply-desktoptheme danos-glass-dark'
  grep -qx 'THEME=dark' "$CONF"
}

@test "T-LNF-08: apply, blur, accent e blur-strength nao reaplicam o Look and Feel" {
  export STUB_AVAILABLE='org.danos.dark org.danos.light DanOSDark danos-glass-dark danos-solid-dark'
  run danos apply
  [ "$status" -eq 0 ]
  run danos blur off
  [ "$status" -eq 0 ]
  run danos blur on
  [ "$status" -eq 0 ]
  run danos accent green
  [ "$status" -eq 0 ]
  run danos blur-strength intense
  [ "$status" -eq 0 ]
  nao_chamou 'plasma-apply-lookandfeel --apply'
}

@test "T-LNF-09: o status --json nao muda de formato" {
  export STUB_AVAILABLE='org.danos.dark DanOSDark danos-glass-dark'
  run danos dark
  [ "$status" -eq 0 ]
  run danos status --json
  [ "$status" -eq 0 ]
  [ "$output" = '{"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]
}

@test "T-LNF-10: o destaque continua gravado em kdeglobals depois do Look and Feel" {
  export STUB_AVAILABLE='org.danos.light DanOSLight danos-glass-light'
  run danos accent violet
  [ "$status" -eq 0 ]
  : > "$STUB_LOG"
  run danos light
  [ "$status" -eq 0 ]
  chamou '--file kdeglobals --group General --key AccentColor'
  chamou 'plasma-apply-colorscheme --accent-color'
}

@test "T-LNF-11: dark e light nao resetam o layout do painel" {
  export STUB_AVAILABLE='org.danos.dark org.danos.light DanOSDark DanOSLight danos-glass-dark danos-glass-light'
  run danos light
  [ "$status" -eq 0 ]
  run danos dark
  [ "$status" -eq 0 ]
  # Sem --resetLayout o plasma-apply-lookandfeel nao recria o painel; o lookandfeeltool recriaria.
  nao_chamou 'resetLayout'
  nao_chamou 'lookandfeeltool'
  chamou 'plasma-apply-lookandfeel --apply org.danos.light'
  chamou 'plasma-apply-lookandfeel --apply org.danos.dark'
}
