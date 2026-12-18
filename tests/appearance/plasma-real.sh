#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Prova no plasma-apply-colorscheme REAL (sem KWin) o que o danos-appearance grava no
# kdeglobals. Roda dentro de um contentor ubuntu:26.04 com plasma-workspace e
# libkf6config-bin (ver .github/workflows/appearance-plasma.yml). Sai com codigo
# diferente de zero se alguma conferencia falhar.
set -uo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export HOME=${HOME:-/root}
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export QT_QPA_PLATFORM=offscreen
export DANOS_TOKENS="$REPO/design/tokens.json"
DANOS="$REPO/iso/config/includes.chroot/usr/bin/danos-appearance"
KG="$XDG_CONFIG_HOME/kdeglobals"
FALHAS=0

mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
python3 "$REPO/tools/gen-colorscheme.py" --out "$XDG_DATA_HOME/color-schemes" >/dev/null

secao() { printf '\n===== %s =====\n' "$*"; }
mostrar() { printf -- '--- %s ---\n' "$KG"; cat "$KG" 2>/dev/null || echo '(nao existe)'; }
ler() { kreadconfig6 --file kdeglobals --group "$1" --key "$2"; }
# Filtra o ruido de locale e de X11/systemd que o Qt imprime sem sessao grafica.
silencio() { grep -v -e 'Detected locale' -e 'Qt depends' -e 'If this causes' -e 'for more information' \
  -e 'xrdb' -e 'xcb_connect' -e 'org.freedesktop.systemd1' || true; }

confere() { # $1 = descricao, $2 = esperado, $3 = obtido
  if [ "$2" = "$3" ]; then printf 'OK    %s (%s)\n' "$1" "$3"
  else printf 'FALHA %s: esperado %s, obtido %s\n' "$1" "$2" "$3"; FALHAS=$((FALHAS + 1)); fi
}

# $1 = variante, $2 = modo -> "r,g,b" do tokens.json
rgb_do_token() {
  python3 - "$DANOS_TOKENS" "$1" "$2" <<'PY'
import json, sys
tokens, nome, modo = sys.argv[1:4]
h = json.load(open(tokens, encoding="utf-8"))["accent-variants"][nome][modo]["hex"].lstrip("#")
print(",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4)))
PY
}
# $1 = token de cor, $2 = modo -> "r,g,b"
rgb_da_superficie() {
  python3 - "$DANOS_TOKENS" "$1" "$2" <<'PY'
import json, sys
tokens, nome, modo = sys.argv[1:4]
h = json.load(open(tokens, encoding="utf-8"))["color"][nome][modo]["hex"].lstrip("#")
print(",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4)))
PY
}

secao "versao"
dpkg-query -W -f='${Package} ${Version}\n' plasma-workspace
plasma-apply-colorscheme --list-schemes 2>&1 | silencio

# ---------------------------------------------------------------------------
secao "Antes da correcao: esquema E --accent-color na mesma chamada"
rm -f "$KG"
plasma-apply-colorscheme DanOSDark 2>&1 | silencio
plasma-apply-colorscheme DanOSLight --accent-color '#E0457B' 2>&1 | silencio
echo "RC=${PIPESTATUS[0]}"
echo "INFO  [General] ColorScheme depois de pedir DanOSLight + --accent-color: $(ler General ColorScheme)"
echo "INFO  (DanOSDark = o esquema nao foi trocado: o plasma-apply-colorscheme ignora o nome do esquema com --accent-color)"
mostrar

# ---------------------------------------------------------------------------
secao "Depois da correcao: danos-appearance com as 5 variantes nos dois modos"
rm -f "$KG" "$XDG_CONFIG_HOME/danos/appearance.conf"
for modo in dark light; do
  if [ "$modo" = dark ]; then esquema=DanOSDark; else esquema=DanOSLight; fi
  for nome in blue violet pink green orange; do
    secao "$modo + $nome"
    bash "$DANOS" "$modo" 2>&1 | silencio
    bash "$DANOS" accent "$nome" 2>&1 | silencio
    rgb=$(rgb_do_token "$nome" "$modo")
    confere "esquema aplicado ($modo $nome)" "$esquema" "$(ler General ColorScheme)"
    confere "[General] AccentColor ($modo $nome)" "$rgb" "$(ler General AccentColor)"
    for grupo in Colors:View Colors:Window Colors:Button Colors:Selection; do
      confere "[$grupo] DecorationFocus ($modo $nome)" "$rgb" "$(ler "$grupo" DecorationFocus)"
    done
    # A cor de fundo do esquema nao muda com o destaque.
    confere "[Colors:Window] BackgroundNormal ($modo $nome)" \
      "$(rgb_da_superficie surface-base "$modo")" "$(ler Colors:Window BackgroundNormal)"
  done
done

secao "Trocar o tema reaplica o destaque salvo (accent pink; dark depois light)"
bash "$DANOS" accent pink 2>&1 | silencio
bash "$DANOS" dark 2>&1 | silencio
confere "escuro: esquema" DanOSDark "$(ler General ColorScheme)"
confere "escuro: destaque" "$(rgb_do_token pink dark)" "$(ler Colors:View DecorationFocus)"
bash "$DANOS" light 2>&1 | silencio
confere "claro: esquema" DanOSLight "$(ler General ColorScheme)"
confere "claro: destaque" "$(rgb_do_token pink light)" "$(ler Colors:View DecorationFocus)"
mostrar

if [ "$FALHAS" -ne 0 ]; then printf '\n%s conferencia(s) falharam\n' "$FALHAS"; fi
exit "$FALHAS"
