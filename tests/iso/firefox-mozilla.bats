#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0105-firefox-mozilla (#22, RF31, RF32): instala o Firefox do repositorio da Mozilla, confere a origem, as politicas
# sem telemetria e fixa o navegador padrao. Roda sobre um rootfs de mentira, com apt-get, apt-cache e kwriteconfig6 de
# mentira no PATH (sem rede, sem root).

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0105-firefox-mozilla.hook.chroot"
POLITICAS_REAIS="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/etc/firefox/policies/policies.json"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$RF/etc/apt/keyrings" "$RF/etc/apt/sources.list.d" "$RF/etc/apt/preferences.d" "$RF/etc/firefox/policies" \
    "$RF/usr/bin" "$RF/usr/share/applications" "$BIN"
  echo chave > "$RF/etc/apt/keyrings/packages.mozilla.org.asc"
  touch "$RF/etc/apt/sources.list.d/mozilla.sources" "$RF/etc/apt/preferences.d/mozilla.pref"
  printf '#!/bin/sh\n' > "$RF/usr/bin/firefox"
  chmod +x "$RF/usr/bin/firefox"
  touch "$RF/usr/share/applications/firefox.desktop"
  cp "$POLITICAS_REAIS" "$RF/etc/firefox/policies/policies.json"

  # apt-get de mentira: registra os argumentos. apt-cache de mentira: responde com os arquivos do teste.
  printf '#!/bin/sh\necho "$@" >> "%s/apt-get.log"\n' "$BATS_TEST_TMPDIR" > "$BIN/apt-get"
  printf '#!/bin/sh\ncase "$1" in\n  policy) cat "%s/policy.txt" ;;\n  madison) cat "%s/madison.txt" ;;\nesac\n' \
    "$BATS_TEST_TMPDIR" "$BATS_TEST_TMPDIR" > "$BIN/apt-cache"
  printf '#!/bin/sh\necho "$@" >> "%s/kwriteconfig6.log"\n' "$BATS_TEST_TMPDIR" > "$BIN/kwriteconfig6"
  chmod +x "$BIN"/*
  PATH="$BIN:$PATH"
  export DANOS_FIREFOX_ROOT="$RF"
  politica_da_mozilla 162.0.1~build1
}

# Saida do apt como com o Firefox da Mozilla instalado e candidato.
politica_da_mozilla() {
  cat > "$BATS_TEST_TMPDIR/policy.txt" << EOF
firefox:
  Installed: $1
  Candidate: $1
  Version table:
 *** $1 1000
       1000 https://packages.mozilla.org/apt mozilla/main amd64 Packages
        100 /var/lib/dpkg/status
EOF
  cat > "$BATS_TEST_TMPDIR/madison.txt" << EOF
   firefox | $1 | https://packages.mozilla.org/apt mozilla/main amd64 Packages
   firefox | $1 | /var/lib/dpkg/status
EOF
}

@test "T-FFMOZ-01: Firefox da Mozilla instalado, politicas e navegador padrao gravados" {
  run sh "$HOOK"
  [ "$status" -eq 0 ]
  [[ "$output" == *"firefox 162.0.1~build1, origem packages.mozilla.org"* ]]
  grep -qx 'install -y --no-install-recommends firefox firefox-l10n-pt-br' "$BATS_TEST_TMPDIR/apt-get.log"
  grep -qx -- "--file $RF/etc/xdg/mimeapps.list --group Default Applications --key x-scheme-handler/https firefox.desktop" "$BATS_TEST_TMPDIR/kwriteconfig6.log"
  grep -qx -- "--file $RF/etc/xdg/mimeapps.list --group Default Applications --key x-scheme-handler/http firefox.desktop" "$BATS_TEST_TMPDIR/kwriteconfig6.log"
  grep -qx -- "--file $RF/etc/xdg/kdeglobals --group General --key BrowserApplication firefox.desktop" "$BATS_TEST_TMPDIR/kwriteconfig6.log"
}

@test "T-FFMOZ-02: firefox vindo do Ubuntu (pacote de transicao do Snap) reprova" {
  cat > "$BATS_TEST_TMPDIR/policy.txt" << 'EOF'
firefox:
  Installed: 1:1snap1-0ubuntu1
  Candidate: 1:1snap1-0ubuntu1
EOF
  printf '   firefox | 1:1snap1-0ubuntu1 | http://archive.ubuntu.com/ubuntu resolute/main amd64 Packages\n   firefox | 162.0.1~build1 | https://packages.mozilla.org/apt mozilla/main amd64 Packages\n' > "$BATS_TEST_TMPDIR/madison.txt"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao vem de packages.mozilla.org"* ]]
}

@test "T-FFMOZ-03: apt que prefere outra versao a instalada reprova" {
  sed -i 's/Candidate: .*/Candidate: 163.0~build1/' "$BATS_TEST_TMPDIR/policy.txt"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"o apt prefere 163.0~build1"* ]]
}

@test "T-FFMOZ-04: firefox nao instalado reprova" {
  printf 'firefox:\n  Installed: (none)\n  Candidate: 162.0.1~build1\n' > "$BATS_TEST_TMPDIR/policy.txt"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"o firefox nao ficou instalado"* ]]
}

@test "T-FFMOZ-05: sem a chave da Mozilla no rootfs reprova antes de instalar" {
  rm "$RF/etc/apt/keyrings/packages.mozilla.org.asc"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"packages.mozilla.org.asc"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/apt-get.log" ]
}

@test "T-FFMOZ-06: politica DisableTelemetry desligada reprova" {
  printf '{"policies": {"DisableTelemetry": false, "DisableFirefoxStudies": true, "DisableAppUpdate": true}}\n' > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"DisableTelemetry nao esta ligada"* ]]
}

@test "T-FFMOZ-07: politica DisableFirefoxStudies ausente reprova" {
  printf '{"policies": {"DisableTelemetry": true, "DisableAppUpdate": true}}\n' > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"DisableFirefoxStudies nao esta ligada"* ]]
}

@test "T-FFMOZ-13: politica DisableAppUpdate ausente (atualizador interno ligado) reprova" {
  printf '{"policies": {"DisableTelemetry": true, "DisableFirefoxStudies": true}}\n' > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"DisableAppUpdate nao esta ligada"* ]]
}

@test "T-FFMOZ-14: sem o indice da Mozilla (rede ou chave falhou no apt-get update) reprova antes de instalar, com motivo" {
  printf '   firefox | 1:1snap1-0ubuntu1 | http://archive.ubuntu.com/ubuntu resolute/main amd64 Packages\n' > "$BATS_TEST_TMPDIR/madison.txt"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"indice de packages.mozilla.org nao foi carregado"* ]]
  [[ "$output" == *"rede"* && "$output" == *"chave"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/apt-get.log" ]
}

@test "T-FFMOZ-08: comando snap no sistema reprova" {
  printf '#!/bin/sh\n' > "$RF/usr/bin/snap"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ha Snap no sistema"* ]]
}

@test "T-FFMOZ-09: /snap vazio (sobra do snapd) nao reprova" {
  mkdir -p "$RF/snap"
  run sh "$HOOK"
  [ "$status" -eq 0 ]
}

@test "T-FFMOZ-10: sem o firefox.desktop reprova" {
  rm "$RF/usr/share/applications/firefox.desktop"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta /usr/share/applications/firefox.desktop"* ]]
}

@test "T-FFMOZ-11: as politicas reais do repositorio ligam telemetria e estudos desligados e sao JSON valido" {
  grep -Eq '"DisableTelemetry"[[:space:]]*:[[:space:]]*true' "$POLITICAS_REAIS"
  grep -Eq '"DisableFirefoxStudies"[[:space:]]*:[[:space:]]*true' "$POLITICAS_REAIS"
  grep -Eq '"DisableAppUpdate"[[:space:]]*:[[:space:]]*true' "$POLITICAS_REAIS"
  if command -v jq > /dev/null 2>&1; then jq -e . "$POLITICAS_REAIS" > /dev/null; fi
}

@test "T-FFMOZ-15: as politicas reais desligam e travam a geolocalizacao (geo.enabled)" {
  run jq -e '.policies.Preferences["geo.enabled"] | .Value == false and .Status == "locked"' "$POLITICAS_REAIS"
  [ "$status" -eq 0 ]
}

@test "T-FFMOZ-16: sem a politica geo.enabled a build reprova" {
  printf '{"policies": {"DisableTelemetry": true, "DisableFirefoxStudies": true, "DisableAppUpdate": true}}\n' > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"geo.enabled nao esta desligada e travada"* ]]
}

@test "T-FFMOZ-17: geo.enabled ligada ou sem trava reprova" {
  local base='"DisableTelemetry": true, "DisableFirefoxStudies": true, "DisableAppUpdate": true'
  printf '{"policies": {%s, "Preferences": {"geo.enabled": {"Value": true, "Status": "locked"}}}}\n' "$base" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"geo.enabled nao esta desligada e travada"* ]]
  printf '{"policies": {%s, "Preferences": {"geo.enabled": {"Value": false, "Status": "default"}}}}\n' "$base" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"geo.enabled nao esta desligada e travada"* ]]
}

@test "T-FFMOZ-18: a sonda do boot so diz politicas=ok com geo.enabled travada" {
  local sonda="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  grep -Fq '"geo\.enabled"' "$sonda"
  grep -Fq 'Status"[[:space:]]*:[[:space:]]*"locked"' "$sonda"
}

@test "T-FFMOZ-19: as politicas reais travam a deteccao de regiao (browser.region.*)" {
  run jq -e '.policies.Preferences | (.["browser.region.network.url"] | .Value == "" and .Status == "locked") and (.["browser.region.update.enabled"] | .Value == false and .Status == "locked") and (.["browser.region.network.scan"] | .Value == false and .Status == "locked")' "$POLITICAS_REAIS"
  [ "$status" -eq 0 ]
}

@test "T-FFMOZ-20: sem cada preferencia browser.region.* travada a build reprova, e as outras politicas seguem intactas" {
  local base='"DisableTelemetry": true, "DisableFirefoxStudies": true, "DisableAppUpdate": true'
  local geo='"geo.enabled": {"Value": false, "Status": "locked"}'
  local url='"browser.region.network.url": {"Value": "", "Status": "locked"}'
  local upd='"browser.region.update.enabled": {"Value": false, "Status": "locked"}'
  local scan='"browser.region.network.scan": {"Value": false, "Status": "locked"}'
  # conjunto completo passa
  printf '{"policies": {%s, "Preferences": {%s,\n%s,\n%s,\n%s}}}\n' "$base" "$geo" "$url" "$upd" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 0 ]
  # sem a url
  printf '{"policies": {%s, "Preferences": {%s,\n%s,\n%s}}}\n' "$base" "$geo" "$upd" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.network.url nao esta vazia e travada"* ]]
  # sem o update.enabled
  printf '{"policies": {%s, "Preferences": {%s,\n%s,\n%s}}}\n' "$base" "$geo" "$url" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.update.enabled nao esta desligada e travada"* ]]
  # sem o network.scan
  printf '{"policies": {%s, "Preferences": {%s,\n%s,\n%s}}}\n' "$base" "$geo" "$url" "$upd" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.network.scan nao esta desligada e travada"* ]]
}

@test "T-FFMOZ-21: url de regiao preenchida ou update ligado ou sem trava reprova" {
  local base='"DisableTelemetry": true, "DisableFirefoxStudies": true, "DisableAppUpdate": true'
  local geo='"geo.enabled": {"Value": false, "Status": "locked"}'
  local scan='"browser.region.network.scan": {"Value": false, "Status": "locked"}'
  printf '{"policies": {%s, "Preferences": {%s,\n"browser.region.network.url": {"Value": "https://location.services.mozilla.com/v1/country", "Status": "locked"},\n"browser.region.update.enabled": {"Value": false, "Status": "locked"},\n%s}}}\n' "$base" "$geo" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.network.url nao esta vazia e travada"* ]]
  printf '{"policies": {%s, "Preferences": {%s,\n"browser.region.network.url": {"Value": "", "Status": "locked"},\n"browser.region.update.enabled": {"Value": true, "Status": "locked"},\n%s}}}\n' "$base" "$geo" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.update.enabled nao esta desligada e travada"* ]]
  printf '{"policies": {%s, "Preferences": {%s,\n"browser.region.network.url": {"Value": "", "Status": "default"},\n"browser.region.update.enabled": {"Value": false, "Status": "locked"},\n%s}}}\n' "$base" "$geo" "$scan" > "$RF/etc/firefox/policies/policies.json"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"browser.region.network.url nao esta vazia e travada"* ]]
}

@test "T-FFMOZ-22: a sonda do boot so diz politicas=ok com as tres preferencias de regiao travadas" {
  local sonda="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  grep -Fq '"browser\.region\.network\.url"' "$sonda"
  grep -Fq '"browser\.region\.update\.enabled"' "$sonda"
  grep -Fq '"browser\.region\.network\.scan"' "$sonda"
}

@test "T-FFMOZ-12: listas de pacotes do Ubuntu seguem sem firefox e sem snapd" {
  run grep -rxE 'firefox|snapd' "$BATS_TEST_DIRNAME/../../iso/config/package-lists"
  [ "$status" -eq 1 ]
  grep -qx 'snapd' "$BATS_TEST_DIRNAME/../../iso/config/purge.list"
  grep -qx 'firefox' "$BATS_TEST_DIRNAME/../../iso/config/purge.list"
}

@test "T-FFMOZ-20: versao fixada (#20): instala firefox=VERSAO e firefox-l10n-pt-br=VERSAO" {
  DANOS_FIREFOX_VERSION=162.0.1~build1 run sh "$HOOK"
  [ "$status" -eq 0 ]
  grep -qx 'install -y --no-install-recommends firefox=162.0.1~build1 firefox-l10n-pt-br=162.0.1~build1' "$BATS_TEST_TMPDIR/apt-get.log"
}

@test "T-FFMOZ-21: versao fixada que saiu do repositorio da Mozilla reprova com instrucao" {
  DANOS_FIREFOX_VERSION=161.0~build1 run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"firefox 161.0~build1 fixado em iso/base.conf"* ]]
  [[ "$output" == *"MOZILLA_FIREFOX_VERSION"* ]]
  [ ! -e "$BATS_TEST_TMPDIR/apt-get.log" ]
}

@test "T-FFMOZ-22: versao instalada diferente da fixada reprova" {
  # O apt-get de mentira nao instala nada: o apt-cache responde com a 162.0.1, mas a fixada e outra que esta no madison.
  printf '   firefox | 162.0.1~build1 | https://packages.mozilla.org/apt mozilla/main amd64 Packages\n   firefox | 162.0.2~build1 | https://packages.mozilla.org/apt mozilla/main amd64 Packages\n' > "$BATS_TEST_TMPDIR/madison.txt"
  DANOS_FIREFOX_VERSION=162.0.2~build1 run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao e o fixado"* ]]
}
