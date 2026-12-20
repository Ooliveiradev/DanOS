#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Testes do danos-appearance como motor dos KCMs (CF10, RF11 a RF13):
# status --json, accent e blur-strength. Sem KDE: comandos do Plasma em stubs.
# Exigem jq (no CI: pacote jq).

load helpers

setup() {
  command -v jq >/dev/null || skip "jq nao instalado"
  preparar_ambiente
  TOKENS="$DANOS_TOKENS"
}

# Hex de uma variante de destaque em design/tokens.json: $1 = nome, $2 = dark|light.
hex_do_token() { jq -r --arg n "$1" --arg m "$2" '.["accent-variants"][$n][$m].hex' "$TOKENS"; }

# Saida de "status --json" (so o stdout).
json() { danos status --json 2>/dev/null; }

# T-APP-20
@test "T-APP-20: status --json e JSON valido com os 6 campos e os valores padrao" {
  run danos status --json
  [ "$status" -eq 0 ]
  printf '%s' "$output" | jq -e . >/dev/null
  printf '%s' "$output" | jq -e '
    (keys | sort) == ["accent","auto_blur_disabled","blur","blur_strength","theme","version"]
    and .version == 1 and .theme == "dark" and .blur == "on"
    and .accent == "blue" and .blur_strength == 8 and .auto_blur_disabled == false' >/dev/null
}

@test "T-APP-20: status --json tem uma linha e a ordem das chaves e fixa" {
  run danos status --json
  [ "$status" -eq 0 ]
  [ "${#lines[@]}" -eq 1 ]
  [ "$output" = '{"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]
}

@test "T-APP-20: status --json nao altera nada no sistema" {
  run danos status --json
  [ "$status" -eq 0 ]
  [ ! -s "$STUB_LOG" ]
  [ ! -e "$CONF" ]
}

@test "T-APP-20: status --json segue o estado salvo" {
  run danos light
  run danos blur off
  [ "$(json)" = '{"version":1,"theme":"light","blur":"off","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]
}

@test "T-APP-20: status sem flag segue em texto, sem as chaves novas" {
  run danos status
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "Tema: dark" ]
  [ "${lines[1]}" = "Vidro fosco: on" ]
  [ "${#lines[@]}" -eq 2 ]
}

@test "T-APP-20: status com argumento desconhecido sai com codigo 2" {
  run danos status --porcelain
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

@test "T-APP-20: auto_blur_disabled e true quando o danos-detect-3d desligou o vidro" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'THEME=dark\nBLUR=off\nAUTO_BLUR_DISABLED=true\n' > "$CONF"
  [ "$(json)" = '{"version":1,"theme":"dark","blur":"off","accent":"blue","blur_strength":8,"auto_blur_disabled":true}' ]
  [ "$(json | jq .version)" = 1 ]
}

@test "T-APP-20: auto_blur_disabled e false com a chave false, ausente ou invalida" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'AUTO_BLUR_DISABLED=false\n' > "$CONF"
  [ "$(json | jq .auto_blur_disabled)" = false ]
  printf 'THEME=dark\n' > "$CONF"
  [ "$(json | jq .auto_blur_disabled)" = false ]
  printf 'AUTO_BLUR_DISABLED=$(touch %s/pwned)\n' "$BATS_TEST_TMPDIR" > "$CONF"
  [ "$(json | jq .auto_blur_disabled)" = false ]
  [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
}

@test "T-APP-20: accent e blur-strength preservam auto_blur_disabled no JSON" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'BLUR=off\nAUTO_BLUR_DISABLED=true\n' > "$CONF"
  run danos accent pink
  run danos blur-strength soft
  [ "$(json | jq .auto_blur_disabled)" = true ]
}
# T-APP-21
@test "T-APP-21: accent aceita as 5 variantes e aplica o hex do tokens.json (escuro)" {
  local nome
  for nome in blue violet pink green orange; do
    : > "$STUB_LOG"
    run danos accent "$nome"
    [ "$status" -eq 0 ]
    chamou "plasma-apply-colorscheme --accent-color $(hex_do_token "$nome" dark)"
    [ "$(json | jq -r .accent)" = "$nome" ]
  done
}

@test "T-APP-21: no tema claro usa o hex claro do tokens.json" {
  run danos light
  run danos accent violet
  [ "$status" -eq 0 ]
  chamou "plasma-apply-colorscheme --accent-color $(hex_do_token violet light)"
}

@test "T-APP-21: trocar de tema reaplica o destaque salvo" {
  run danos accent pink
  : > "$STUB_LOG"
  run danos light
  [ "$status" -eq 0 ]
  chamou "--accent-color $(hex_do_token pink light)"
  grep -qx 'ACCENT=pink' "$CONF"
}

@test "T-APP-21: accent grava ACCENT e preserva o resto do estado" {
  run danos light
  run danos blur off
  run danos accent green
  [ "$status" -eq 0 ]
  [ "$(json)" = '{"version":1,"theme":"light","blur":"off","accent":"green","blur_strength":8,"auto_blur_disabled":false}' ]
}

@test "T-APP-21: nome invalido sai com codigo 2, lista os validos e nao grava" {
  run danos accent roxo
  [ "$status" -eq 2 ]
  [[ "$output" == *"cor de destaque desconhecida"* ]]
  [[ "$output" == *"blue violet pink green orange"* ]]
  [ ! -e "$CONF" ]
  [ ! -s "$STUB_LOG" ]
}

@test "T-APP-21: nome invalido nao altera um appearance.conf existente" {
  run danos accent pink
  cp "$CONF" "$BATS_TEST_TMPDIR/antes"
  run danos accent ciano
  [ "$status" -eq 2 ]
  diff "$BATS_TEST_TMPDIR/antes" "$CONF"
}

@test "T-APP-21: accent sem nome sai com codigo 2 e mostra o uso" {
  run danos accent
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
  [ ! -e "$CONF" ]
}

@test "T-APP-21: nome com metacaracteres do shell e recusado sem executar nada" {
  run danos accent "blue; touch $BATS_TEST_TMPDIR/pwned"
  [ "$status" -eq 2 ]
  run danos accent "\$(touch $BATS_TEST_TMPDIR/pwned)"
  [ "$status" -eq 2 ]
  [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
  [ ! -e "$CONF" ]
}

@test "T-APP-21: nomes de maiusculas ou parciais sao recusados" {
  run danos accent Blue
  [ "$status" -eq 2 ]
  run danos accent blu
  [ "$status" -eq 2 ]
}

@test "T-APP-21: sem o tokens.json, accent falha em pt-BR e nao grava" {
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/nao-existe.json"
  run danos accent blue
  [ "$status" -eq 1 ]
  [[ "$output" == *"não foi possível ler as cores de destaque"* ]]
  [ ! -e "$CONF" ]
}

@test "T-APP-21: tokens.json com chaves em varias linhas tambem e lido" {
  cat > "$BATS_TEST_TMPDIR/tokens.json" <<'JSON'
{
  "color": { "accent": { "dark": { "hex": "#000001" } } },
  "accent-variants": {
    "teal": {
      "dark": {
        "hex": "#112233"
      },
      "light": { "hex": "#445566" }
    }
  }
}
JSON
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/tokens.json"
  run danos accent teal
  [ "$status" -eq 0 ]
  chamou 'plasma-apply-colorscheme --accent-color #112233'
  run danos accent blue
  [ "$status" -eq 2 ]
}

@test "T-APP-21: os nomes da ajuda sao os do tokens.json" {
  run danos --help
  [ "$status" -eq 0 ]
  local nome
  for nome in $(jq -r '.["accent-variants"] | keys_unsorted[]' "$TOKENS" | tr -d '\r'); do
    [[ "$output" == *"$nome"* ]]
  done
}

@test "T-APP-21: o script nao repete nenhum hex de destaque" {
  local hex
  for hex in $(jq -r '.["accent-variants"][][].hex' "$TOKENS" | tr -d '\r'); do
    ! grep -qiF "$hex" "$SCRIPT"
  done
}

# T-APP-22
@test "T-APP-22: os 3 niveis valem 4, 8 e 12" {
  local par
  for par in soft:4 default:8 intense:12; do
    run danos blur-strength "${par%%:*}"
    [ "$status" -eq 0 ]
    grep -qx "BLUR_STRENGTH=${par##*:}" "$CONF"
    [ "$(json | jq .blur_strength)" = "${par##*:}" ]
    chamou "kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength ${par##*:}"
  done
}

@test "T-APP-22: aceita o numero de 1 a 15, inclusive os limites" {
  local n
  for n in 1 2 9 14 15; do
    run danos blur-strength "$n"
    [ "$status" -eq 0 ]
    [ "$(json | jq .blur_strength)" = "$n" ]
  done
}

@test "T-APP-22: zero a esquerda nao vira octal" {
  run danos blur-strength 08
  [ "$status" -eq 0 ]
  [ "$(json | jq .blur_strength)" = 8 ]
  run danos blur-strength 010
  [ "$status" -eq 2 ]
}

@test "T-APP-22: fora do intervalo ou nao numerico sai com codigo 2 e nao grava" {
  local v
  for v in 0 16 99 100 -3 1.5 abc Soft '' ' 8' '8 '; do
    run danos blur-strength "$v"
    [ "$status" -eq 2 ]
    [ ! -e "$CONF" ]
    [ ! -s "$STUB_LOG" ]
  done
}

@test "T-APP-22: erro e em pt-BR e mostra os niveis e o intervalo" {
  run danos blur-strength 16
  [ "$status" -eq 2 ]
  [[ "$output" == *"intensidade do blur inválida"* ]]
  [[ "$output" == *"soft, default, intense"* ]]
  [[ "$output" == *"1 a 15"* ]]
}

@test "T-APP-22: blur-strength sem valor sai com codigo 2 e mostra o uso" {
  run danos blur-strength
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

@test "T-APP-22: valor invalido nao altera um appearance.conf existente" {
  run danos blur-strength intense
  cp "$CONF" "$BATS_TEST_TMPDIR/antes"
  run danos blur-strength 16
  [ "$status" -eq 2 ]
  diff "$BATS_TEST_TMPDIR/antes" "$CONF"
}

@test "T-APP-22: o nivel padrao e o glass.blur-strength do tokens.json" {
  [ "$(jq '.glass["blur-strength"]' "$TOKENS")" = 8 ]
  [ "$(json | jq .blur_strength)" = 8 ]
}

@test "T-APP-22: sem kwriteconfig, blur-strength falha sem gravar" {
  remover_stub kwriteconfig6
  remover_stub kwriteconfig5
  run danos blur-strength soft
  [ "$status" -ne 0 ]
  [ ! -e "$CONF" ]
}

# T-APP-23
@test "T-APP-23: ACCENT e BLUR_STRENGTH adulterados nao executam comandos e caem no padrao" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'ACCENT=$(touch %s/pwned)\nBLUR_STRENGTH=`touch %s/pwned2`\n' \
    "$BATS_TEST_TMPDIR" "$BATS_TEST_TMPDIR" > "$CONF"
  run danos status --json
  [ "$status" -eq 0 ]
  [[ "$output" == *'{"version":1,"theme":"dark","blur":"on","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]]
  [[ "$output" == *"valor inválido ignorado"* ]]
  run danos apply
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/pwned" ]
  [ ! -e "$BATS_TEST_TMPDIR/pwned2" ]
}

@test "T-APP-23: valores fora da lista ou do intervalo no arquivo sao ignorados" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'ACCENT=teal\nBLUR_STRENGTH=99\n' > "$CONF"
  run danos status --json
  [[ "$output" == *'"accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]]
  printf 'ACCENT=../../etc\nBLUR_STRENGTH=0\n' > "$CONF"
  run danos status --json
  [[ "$output" == *'"accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]]
}

@test "T-APP-23: valores validos no arquivo sao lidos" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'THEME=light\nBLUR=off\nACCENT=orange\nBLUR_STRENGTH=12\n' > "$CONF"
  [ "$(json)" = '{"version":1,"theme":"light","blur":"off","accent":"orange","blur_strength":12,"auto_blur_disabled":false}' ]
}

@test "T-APP-23: arquivo antigo, sem as chaves novas, usa os padroes" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'THEME=light\nBLUR=off\n' > "$CONF"
  [ "$(json)" = '{"version":1,"theme":"light","blur":"off","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' ]
}

@test "T-APP-23: AUTO_BLUR_DISABLED e preservado por accent e blur-strength" {
  mkdir -p "$XDG_CONFIG_HOME/danos"
  printf 'THEME=dark\nBLUR=off\nAUTO_BLUR_DISABLED=true\n' > "$CONF"
  run danos accent violet
  [ "$status" -eq 0 ]
  run danos blur-strength soft
  [ "$status" -eq 0 ]
  grep -qx 'AUTO_BLUR_DISABLED=true' "$CONF"
  grep -qx 'BLUR=off' "$CONF"
  run danos status
  [[ "$output" == *"desligado automaticamente"* ]]
}

@test "T-APP-23: apply repetido com destaque e intensidade e idempotente" {
  run danos accent orange
  run danos blur-strength intense
  : > "$STUB_LOG"
  run danos apply
  [ "$status" -eq 0 ]
  cp "$STUB_LOG" "$BATS_TEST_TMPDIR/primeira"
  cp "$CONF" "$BATS_TEST_TMPDIR/conf1"
  : > "$STUB_LOG"
  run danos apply
  diff "$BATS_TEST_TMPDIR/primeira" "$STUB_LOG"
  diff "$BATS_TEST_TMPDIR/conf1" "$CONF"
  chamou 'BlurStrength 12'
  chamou "--accent-color $(hex_do_token orange dark)"
}

@test "T-APP-23: com o destaque padrao e sem tokens.json, apply segue sem aviso" {
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/nao-existe.json"
  run danos apply
  [ "$status" -eq 0 ]
  [[ "$output" != *"destaque"* ]]
  chamou 'plasma-apply-colorscheme BreezeDark'
  nao_chamou '--accent-color'
}

@test "T-APP-23: destaque salvo e sem tokens.json, apply avisa em pt-BR e segue" {
  run danos accent pink
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/nao-existe.json"
  run danos apply
  [ "$status" -eq 0 ]
  [[ "$output" == *"a cor de destaque não foi aplicada"* ]]
}

# Revisao R7-2 (rodada 1)
@test "T-APP-21: plasma sem --accent-color: tema e aplicado sem destaque e avisa em pt-BR" {
  export STUB_SEM_ACCENT=1
  run danos accent pink
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível aplicar a cor de destaque"* ]]
  chamou 'plasma-apply-colorscheme --accent-color'
  chamou 'plasma-apply-colorscheme BreezeDark'
  chamou 'BlurStrength 8'
  grep -qx 'ACCENT=pink' "$CONF"
}

@test "T-APP-21: plasma sem --accent-color nao quebra dark e light com o destaque padrao" {
  export STUB_SEM_ACCENT=1
  run danos light
  [ "$status" -eq 0 ]
  run danos dark
  [ "$status" -eq 0 ]
}

@test "T-APP-20: status --json com argumento extra sai com codigo 2" {
  run danos status --json extra
  [ "$status" -eq 2 ]
  [[ "$output" == *"Uso: danos-appearance"* ]]
}

@test "T-APP-21: accent e blur-strength com argumento extra saem com codigo 2 e nao gravam" {
  run danos accent blue extra
  [ "$status" -eq 2 ]
  run danos blur-strength soft extra
  [ "$status" -eq 2 ]
  [ ! -e "$CONF" ]
  [ ! -s "$STUB_LOG" ]
}

@test "T-APP-21: accent com nome vazio sai com codigo 2" {
  run danos accent ''
  [ "$status" -eq 2 ]
  [ ! -e "$CONF" ]
}

@test "T-APP-21: build-iso.sh copia design/tokens.json para /usr/share/danos/tokens.json" {
  grep -qE 'install -D .*"\$ROOT/design/tokens\.json" rootfs/usr/share/danos/tokens\.json' \
    "$BATS_TEST_DIRNAME/../../scripts/build-iso.sh"
  grep -qF '/usr/share/danos/tokens.json' "$SCRIPT"
}

# R10-3: com --accent-color o plasma-apply-colorscheme ignora o nome do esquema (provado no
# Plasma 6.6.7, job appearance-plasma). A ordem exata das chamadas e o que garante o destaque.
@test "R10-3: accent troca o esquema e so depois aplica o destaque, em chamadas separadas (5 variantes, 2 modos)" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  local modo nome esquema hex rgb esperado
  for modo in dark light; do
    if [ "$modo" = dark ]; then esquema=DanOSDark; else esquema=DanOSLight; fi
    run danos "$modo"
    for nome in blue violet pink green orange; do
      hex=$(hex_do_token "$nome" "$modo")
      rgb=$(printf '%d,%d,%d' "0x${hex:1:2}" "0x${hex:3:2}" "0x${hex:5:2}")
      : > "$STUB_LOG"
      run danos accent "$nome"
      [ "$status" -eq 0 ]
      esperado=$(printf '%s\n' \
        "plasma-apply-colorscheme --list-schemes" \
        "plasma-apply-colorscheme $esquema" \
        "kwriteconfig6 --file kdeglobals --group General --key AccentColor $rgb" \
        "plasma-apply-colorscheme --accent-color $hex")
      [ "$(grep -e '^plasma-apply-colorscheme' -e 'kdeglobals' "$STUB_LOG")" = "$esperado" ]
    done
  done
}

@test "R10-3: nenhuma chamada junta o nome do esquema com --accent-color" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  run danos accent orange
  run danos light
  run danos apply
  run danos blur off
  run danos blur-strength 5
  run grep -E 'plasma-apply-colorscheme .*(Dark|Light).*--accent-color' "$STUB_LOG"
  [ "$status" -eq 1 ]
  run grep -E 'plasma-apply-colorscheme --accent-color.*(Dark|Light)' "$STUB_LOG"
  [ "$status" -eq 1 ]
}

@test "R10-3: o esquema e aplicado antes do destaque (ordem das chamadas)" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  run danos accent green
  local esquema destaque
  esquema=$(grep -n '^plasma-apply-colorscheme DanOSDark$' "$STUB_LOG" | tail -1 | cut -d: -f1)
  destaque=$(grep -n -e '--accent-color' "$STUB_LOG" | head -1 | cut -d: -f1)
  [ -n "$esquema" ] && [ -n "$destaque" ]
  [ "$esquema" -lt "$destaque" ]
}

@test "R10-3: com o destaque ativo, claro e escuro nao gravam AccentColor de outro modo" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  run danos accent violet
  : > "$STUB_LOG"
  run danos light
  local hex rgb
  hex=$(hex_do_token violet light)
  rgb=$(printf '%d,%d,%d' "0x${hex:1:2}" "0x${hex:3:2}" "0x${hex:5:2}")
  chamou "kwriteconfig6 --file kdeglobals --group General --key AccentColor $rgb"
  chamou "plasma-apply-colorscheme DanOSLight"
  chamou "plasma-apply-colorscheme --accent-color $hex"
}

@test "R10-3: sem tokens.json e destaque padrao, nao grava AccentColor" {
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/nao-existe.json"
  run danos apply
  [ "$status" -eq 0 ]
  nao_chamou 'AccentColor'
}

@test "R10-3: falha ao gravar AccentColor avisa em pt-BR, nao aborta e ainda aplica o destaque, o shell e o blur" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  export STUB_KWRITE_FALHA=1
  run danos accent pink
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível gravar AccentColor no kdeglobals"* ]]
  chamou "plasma-apply-colorscheme --accent-color $(hex_do_token pink dark)"
  chamou 'BlurStrength 8'
  chamou 'dbus-send'
  grep -qx 'ACCENT=pink' "$CONF"
}

@test "R10-3: sem kwriteconfig6, o kwriteconfig5 grava o AccentColor no kdeglobals" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  remover_stub kwriteconfig6
  run danos accent green
  [ "$status" -eq 0 ]
  local hex rgb
  hex=$(hex_do_token green dark)
  rgb=$(printf '%d,%d,%d' "0x${hex:1:2}" "0x${hex:3:2}" "0x${hex:5:2}")
  chamou "kwriteconfig5 --file kdeglobals --group General --key AccentColor $rgb"
  nao_chamou 'kwriteconfig6'
  chamou "plasma-apply-colorscheme --accent-color $hex"
}

@test "R10-3: Plasma sem --accent-color ainda grava o AccentColor e o tema segue aplicado" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  export STUB_SEM_ACCENT=1
  run danos accent orange
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível aplicar a cor de destaque"* ]]
  chamou 'plasma-apply-colorscheme DanOSDark'
  chamou 'AccentColor'
  chamou 'BlurStrength 8'
}

# R17-1 (D1): depois das 3 chamadas, avisa os apps abertos com o sinal que o KCM de Cores envia.
@test "R17-1: accent emite o sinal KGlobalSettings notifyChange (paleta, 0 0) depois das 3 chamadas" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  run danos accent pink
  [ "$status" -eq 0 ]
  local sinal="dbus-send --session --type=signal /KGlobalSettings org.kde.KGlobalSettings.notifyChange int32:0 int32:0"
  [ "$(grep -cxF "$sinal" "$STUB_LOG")" -eq 1 ]
  local l_esquema l_kw l_accent l_sinal
  l_esquema=$(grep -n '^plasma-apply-colorscheme DanOSDark$' "$STUB_LOG" | tail -1 | cut -d: -f1)
  l_kw=$(grep -n 'kwriteconfig6 --file kdeglobals --group General --key AccentColor' "$STUB_LOG" | cut -d: -f1)
  l_accent=$(grep -n '^plasma-apply-colorscheme --accent-color' "$STUB_LOG" | cut -d: -f1)
  l_sinal=$(grep -nxF "$sinal" "$STUB_LOG" | cut -d: -f1)
  [ "$l_esquema" -lt "$l_kw" ]
  [ "$l_kw" -lt "$l_accent" ]
  [ "$l_accent" -lt "$l_sinal" ]
}

@test "R17-1: sem destaque a aplicar (tokens ilegiveis) nao emite o sinal de paleta" {
  export DANOS_TOKENS="$BATS_TEST_TMPDIR/nao-existe.json"
  run danos apply
  [ "$status" -eq 0 ]
  nao_chamou 'org.kde.KGlobalSettings.notifyChange'
}

@test "R17-1: falha ao emitir o sinal avisa em pt-BR e o resto segue aplicado" {
  export STUB_AVAILABLE="DanOSDark DanOSLight"
  export STUB_DBUS_FALHA="KGlobalSettings"
  run danos accent green
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível avisar os aplicativos abertos"* ]]
  chamou 'BlurStrength 8'
  chamou 'org.kde.kwin.Effects.reconfigureEffect string:blur'
  grep -qx 'ACCENT=green' "$CONF"
}

# R17-1 (D2): o KWin 6.6.6 so aplica o blur depois de reconfigurar/carregar o efeito.
@test "R17-1: blur-strength grava o kwinrc e depois chama loadEffect e reconfigureEffect blur, nessa ordem" {
  run danos blur-strength 12
  [ "$status" -eq 0 ]
  local l_kw l_rec l_load l_reconf
  l_kw=$(grep -n 'kwriteconfig6 --file kwinrc --group Effect-blur --key BlurStrength 12' "$STUB_LOG" | cut -d: -f1)
  l_rec=$(grep -n 'org.kde.KWin.reconfigure$' "$STUB_LOG" | cut -d: -f1)
  l_load=$(grep -nxF 'dbus-send --session --dest=org.kde.KWin --type=method_call --print-reply /Effects org.kde.kwin.Effects.loadEffect string:blur' "$STUB_LOG" | cut -d: -f1)
  l_reconf=$(grep -nxF 'dbus-send --session --dest=org.kde.KWin --type=method_call --print-reply /Effects org.kde.kwin.Effects.reconfigureEffect string:blur' "$STUB_LOG" | cut -d: -f1)
  [ "$l_kw" -lt "$l_rec" ]
  [ "$l_rec" -lt "$l_load" ]
  [ "$l_load" -lt "$l_reconf" ]
  nao_chamou 'unloadEffect'
}

@test "R17-1: blur off grava o kwinrc e descarrega o efeito blur, sem reconfigurar" {
  run danos blur off
  [ "$status" -eq 0 ]
  local l_kw l_un
  l_kw=$(grep -n 'kwriteconfig6 --file kwinrc --group Plugins --key blurEnabled false' "$STUB_LOG" | cut -d: -f1)
  l_un=$(grep -nxF 'dbus-send --session --dest=org.kde.KWin --type=method_call --print-reply /Effects org.kde.kwin.Effects.unloadEffect string:blur' "$STUB_LOG" | cut -d: -f1)
  [ "$l_kw" -lt "$l_un" ]
  nao_chamou 'Effects.loadEffect'
  nao_chamou 'reconfigureEffect'
}

@test "R17-1: blur on carrega o efeito blur e reconfigura" {
  run danos blur off
  : > "$STUB_LOG"
  run danos blur on
  [ "$status" -eq 0 ]
  chamou 'org.kde.kwin.Effects.loadEffect string:blur'
  chamou 'org.kde.kwin.Effects.reconfigureEffect string:blur'
  nao_chamou 'unloadEffect'
}

@test "R17-1: sem KWin, as chamadas de efeito so avisam em pt-BR e o comando termina com 0" {
  export STUB_DBUS_FALHA="/Effects"
  run danos blur-strength 4
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível ligar o vidro fosco agora"* ]]
  [[ "$output" == *"não foi possível aplicar a intensidade do blur agora"* ]]
  [[ "$output" == *"vale no próximo login"* ]]
  grep -qx 'BLUR_STRENGTH=4' "$CONF"
  run danos blur off
  [ "$status" -eq 0 ]
  [[ "$output" == *"não foi possível desligar o vidro fosco agora"* ]]
  grep -qx 'BLUR=off' "$CONF"
}

@test "R17-1: o status --json segue com os mesmos 6 campos depois das mudancas" {
  run danos blur-strength 12
  [ "$(json | jq -c 'keys_unsorted')" = '["version","theme","blur","accent","blur_strength","auto_blur_disabled"]' ]
}
