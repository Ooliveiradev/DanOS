#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Prova no plasma-apply-colorscheme REAL (sem KWin) o que o danos-appearance grava no
# kdeglobals. Roda dentro de um contentor ubuntu:26.04 com plasma-workspace
# (ver .github/workflows/appearance-plasma.yml). Sai com codigo diferente de zero
# se alguma conferencia falhar.
set -uo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export HOME=${HOME:-/root}
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_DATA_HOME="$HOME/.local/share"
export QT_QPA_PLATFORM=offscreen
export DANOS_TOKENS="$REPO/design/tokens.json"
KG="$XDG_CONFIG_HOME/kdeglobals"
FALHAS=0

mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
python3 "$REPO/tools/gen-colorscheme.py" --out "$XDG_DATA_HOME/color-schemes" >/dev/null

secao() { printf '\n===== %s =====\n' "$*"; }
mostrar() { printf -- '--- %s ---\n' "$KG"; cat "$KG" 2>/dev/null || echo '(nao existe)'; }

secao "versao"
dpkg-query -W -f='${Package} ${Version}\n' plasma-workspace
secao "esquemas visiveis"
plasma-apply-colorscheme --list-schemes

secao "R1: esquema SEM --accent-color"
plasma-apply-colorscheme DanOSDark; echo "RC=$?"
mostrar

secao "R2: esquema E --accent-color juntos (forma antiga do danos-appearance), kdeglobals limpo"
rm -f "$KG"
plasma-apply-colorscheme DanOSLight --accent-color '#E0457B'; echo "RC=$?"
mostrar

secao "R3: esquema, depois --accent-color sozinho"
rm -f "$KG"
plasma-apply-colorscheme DanOSDark; echo "RC=$?"
plasma-apply-colorscheme --accent-color '#E0457B'; echo "RC=$?"
mostrar

exit "$FALHAS"
