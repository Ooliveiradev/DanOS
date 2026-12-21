#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Guia de IDEs e atalho "Instalar uma IDE" (#58, RF24). Arquivos REAIS do repositorio: o atalho vai na ISO, sem IDE
# embutida, sem Snap, sem hook, sem pacote novo, e o guia traz o que a spec exige.

RAIZ="$BATS_TEST_DIRNAME/../.."
DESK="$RAIZ/iso/config/includes.chroot/usr/share/applications/danos-instalar-ide.desktop"
GUIA="$RAIZ/docs/guia-ides.md"

@test "T-DEV-06a: o atalho abre o Discover na categoria Desenvolvimento" {
  [ -f "$DESK" ]
  grep -qx 'Type=Application' "$DESK"
  grep -qx 'Exec=plasma-discover --category Development' "$DESK"
  grep -qx 'Terminal=false' "$DESK"
  grep -q '^Name=Instalar uma IDE$' "$DESK"
  grep -q '^Categories=.*Development;' "$DESK"
  # uma so categoria principal (desktop-file-validate avisa de duas: o app apareceria em dois menus)
  run grep -E '^Categories=.*(System|Utility|Office|Network);' "$DESK"
  [ "$status" -eq 1 ]
  grep -q '^Name\[pt_BR\]=' "$DESK"
  grep -q '^Name\[en\]=' "$DESK"
}

@test "T-DEV-06b: o atalho nao instala nada nem fala com a rede" {
  run grep -E '^Exec=.*(apt|flatpak|snap|curl|wget|sudo|pkexec|sh -c)' "$DESK"
  [ "$status" -eq 1 ]
}

@test "T-DEV-06c: a ISO nao embute IDE nem liga repositorio de terceiros" {
  run grep -rEi '^(code|codium|vscodium|sublime-text|idea|pycharm|jetbrains-toolbox)$' "$RAIZ/iso/config/package-lists"
  [ "$status" -eq 1 ]
  run grep -rEl 'packages\.microsoft\.com|download\.sublimetext\.com|download\.jetbrains\.com' "$RAIZ/iso/config/includes.chroot/etc/apt" "$RAIZ/iso/config/hooks"
  [ "$status" -eq 1 ]
}

@test "T-DEV-06d: o guia tem a data da verificacao e nenhum passo com Snap" {
  grep -Eq 'Última verificação dos canais: 20[0-9]{2}-[0-9]{2}-[0-9]{2}' "$GUIA"
  run grep -Ei 'snap (install|refresh)|snapcraft' "$GUIA"
  [ "$status" -eq 1 ]
}

@test "T-DEV-06e: o guia confere a chave da Microsoft por impressao digital e usa keyrings com Signed-By" {
  grep -q 'BC528686B50D79E339D3721CEB3E94ADBE1229CF' "$GUIA"
  grep -q 'Signed-By: /etc/apt/keyrings/microsoft.asc' "$GUIA"
  run grep -E 'apt-key add|trusted=yes' "$GUIA"
  [ "$status" -eq 1 ]
  run grep -E '(curl|wget).*\|[[:space:]]*(sudo )?(ba)?sh' "$GUIA"
  [ "$status" -eq 1 ]
}

@test "T-DEV-06f: o guia cobre cada ferramenta da spec" {
  for t in 'Visual Studio Code' VSCodium JetBrains Kate Neovim Zed 'Sublime Text' com.visualstudio.code com.vscodium.codium; do
    grep -q "$t" "$GUIA" || { echo "falta: $t"; return 1; }
  done
}

@test "T-DEV-06g: THIRD-PARTY.md diz que o DanOS nao distribui as IDEs" {
  grep -q 'guia-ides.md' "$RAIZ/THIRD-PARTY.md"
  grep -Eqi 'não distribui' "$RAIZ/THIRD-PARTY.md"
}

@test "T-DEV-06h: o guia esta no indice e no guia do usuario" {
  grep -q 'guia-ides.md' "$RAIZ/docs/README.md"
  grep -q 'guia-ides.md' "$RAIZ/docs/09-guia-usuario.md"
}