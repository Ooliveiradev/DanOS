#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0160-configuracoes-painel (#138, RF13): o atalho do app de Configuracoes no painel padrao.
# Seguro nos dois estados da main: sem o Look and Feel do DanOS (#189) acrescenta o trecho ao layout do
# Kubuntu; com ele, nao altera layout nenhum. Roda sobre um rootfs de mentira, sem root.

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0160-configuracoes-painel.hook.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  LAF="$RF/usr/share/plasma/look-and-feel"
  KUBUNTU="$LAF/org.kubuntu.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
  DANOS="$LAF/org.danos.dark/contents/layouts/org.kde.plasma.desktop-layout.js"
  mkdir -p "$RF/usr/share/applications" "$BATS_TEST_TMPDIR/bin" "$(dirname "$KUBUNTU")"
  printf '[Desktop Entry]\nName=Teste\nExec=danos-settings\n' > "$RF/usr/share/applications/org.danos.settings.desktop"
  printf '#!/bin/sh\n' > "$BATS_TEST_TMPDIR/bin/danos-settings"
  chmod +x "$BATS_TEST_TMPDIR/bin/danos-settings"
  printf '// layout do Kubuntu\n' > "$KUBUNTU"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  export DANOS_PAINEL_ROOT="$RF"
}

@test "T-PAINEL-01: sem Look and Feel do DanOS, o layout do Kubuntu recebe o atalho uma vez so" {
  run sh "$HOOK"
  [ "$status" -eq 0 ]
  grep -q 'DANOS-CF14' "$KUBUNTU"
  grep -q 'applications:org.danos.settings.desktop' "$KUBUNTU"
  # Segunda execucao: nao duplica o trecho e nao falha.
  run sh "$HOOK"
  [ "$status" -eq 0 ]
  [ "$(grep -c 'DANOS-CF14 (#138)' "$KUBUNTU")" -eq 1 ]
}

@test "T-PAINEL-02: com o Look and Feel do DanOS, nenhum layout e alterado" {
  mkdir -p "$(dirname "$DANOS")"
  printf '// layout do DanOS\n' > "$DANOS"
  cp "$KUBUNTU" "$BATS_TEST_TMPDIR/kubuntu.antes"
  cp "$DANOS" "$BATS_TEST_TMPDIR/danos.antes"
  run sh "$HOOK"
  [ "$status" -eq 0 ]
  cmp "$KUBUNTU" "$BATS_TEST_TMPDIR/kubuntu.antes"
  cmp "$DANOS" "$BATS_TEST_TMPDIR/danos.antes"
}

@test "T-PAINEL-03: com o Look and Feel do DanOS o hook passa mesmo sem layout do Kubuntu" {
  rm -rf "$LAF/org.kubuntu.desktop"
  mkdir -p "$(dirname "$DANOS")"
  printf '// layout do DanOS\n' > "$DANOS"
  run sh "$HOOK"
  [ "$status" -eq 0 ]
}

@test "T-PAINEL-04: sem nenhum layout (nem Kubuntu nem DanOS) a build falha" {
  rm -rf "$LAF/org.kubuntu.desktop"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nenhum layout"* ]]
}

@test "T-PAINEL-05: .desktop ausente reprova" {
  rm "$RF/usr/share/applications/org.danos.settings.desktop"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao esta instalado"* ]]
}

@test "T-PAINEL-06: .desktop que aponta para executavel inexistente reprova" {
  rm "$BATS_TEST_TMPDIR/bin/danos-settings"
  run sh "$HOOK"
  [ "$status" -eq 1 ]
  [[ "$output" == *"que nao existe"* ]]
}
