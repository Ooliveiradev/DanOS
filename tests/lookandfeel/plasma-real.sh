#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Prova no Plasma REAL (sem KWin) o que o .deb danos-theme instala e o que o
# plasma-apply-lookandfeel e o danos-appearance gravam (C4, #32, RF11). Roda dentro de um
# conteiner ubuntu:26.04 com o danos-theme instalado (.github/workflows/danos-theme.yml).
# Nao prova nada que dependa de sessao grafica (KWin, plasmashell, painel). Sai com codigo
# diferente de zero se alguma conferencia falhar.
set -uo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
export HOME=${HOME:-/root}
export XDG_CONFIG_HOME="$HOME/.config"
export QT_QPA_PLATFORM=offscreen
export DANOS_TOKENS="$REPO/design/tokens.json"
DANOS="$REPO/iso/config/includes.chroot/usr/bin/danos-appearance"
KD="$XDG_CONFIG_HOME/kdedefaults"
FALHAS=0

mkdir -p "$XDG_CONFIG_HOME"
rm -f "$XDG_CONFIG_HOME/kdeglobals" "$XDG_CONFIG_HOME/plasmarc" "$XDG_CONFIG_HOME/danos/appearance.conf"
rm -rf "$KD"

secao() { printf '\n===== %s =====\n' "$*"; }
# Filtra o ruido de locale e de X11/systemd que o Qt imprime sem sessao grafica.
silencio() { grep -v -e 'Detected locale' -e 'Qt depends' -e 'If this causes' -e 'for more information' \
  -e 'xrdb' -e 'xcb_connect' -e 'org.freedesktop.systemd1' || true; }
confere() { # $1 = descricao, $2 = esperado, $3 = obtido
  if [ "$2" = "$3" ]; then printf 'OK    %s (%s)\n' "$1" "$3"
  else printf 'FALHA %s: esperado %s, obtido %s\n' "$1" "$2" "$3"; FALHAS=$((FALHAS + 1)); fi
}
ler() { kreadconfig6 --file "$1" --group "$2" --key "$3"; } # $1 = arquivo (nome ou caminho)
# Estado do tema em um arquivo so, linhas ordenadas (a ordem dos grupos no disco nao importa).
estado() {
  { cat "$XDG_CONFIG_HOME/kdeglobals" "$XDG_CONFIG_HOME/plasmarc" "$KD/package" "$KD"/kdeglobals "$KD"/plasmarc \
      "$KD"/kcminputrc "$KD"/kwinrc "$KD"/ksplashrc 2> /dev/null || true; } | sort
}
aplicar() { plasma-apply-lookandfeel --apply "org.danos.$1" 2>&1 | silencio; return "${PIPESTATUS[0]}"; }

secao "versao"
dpkg-query -W -f='${Package} ${Version}\n' plasma-workspace danos-theme

secao "Look and Feel instalados"
lista=$(plasma-apply-lookandfeel --list 2>&1 | silencio)
printf '%s\n' "$lista"
for modo in dark light; do
  if grep -qx "org.danos.$modo" <<<"$lista"; then confere "plasma-apply-lookandfeel --list tem org.danos.$modo" ok ok
  else confere "plasma-apply-lookandfeel --list tem org.danos.$modo" ok ausente; fi
done
temas=$(plasma-apply-desktoptheme --list-themes 2>&1 | silencio)
for t in danos-glass-dark danos-glass-light danos-solid-dark danos-solid-light; do
  if grep -qw "$t" <<<"$temas"; then confere "plasma-apply-desktoptheme lista $t" ok ok
  else confere "plasma-apply-desktoptheme lista $t" ok ausente; fi
done
esquemas=$(plasma-apply-colorscheme --list-schemes 2>&1 | silencio)
for e in DanOSDark DanOSLight; do
  if grep -qw "$e" <<<"$esquemas"; then confere "plasma-apply-colorscheme lista $e" ok ok
  else confere "plasma-apply-colorscheme lista $e" ok ausente; fi
done

# ---------------------------------------------------------------------------
for modo in dark light; do
  secao "plasma-apply-lookandfeel --apply org.danos.$modo"
  if [ "$modo" = dark ]; then esquema=DanOSDark; icones=breeze-dark; else esquema=DanOSLight; icones=breeze; fi
  aplicar "$modo"
  confere "codigo de saida ($modo)" 0 "$?"
  confere "[KDE] LookAndFeelPackage ($modo)" "org.danos.$modo" "$(ler kdeglobals KDE LookAndFeelPackage)"
  confere "kdedefaults/package ($modo)" "org.danos.$modo" "$(cat "$KD/package" 2> /dev/null)"
  confere "kdedefaults [General] ColorScheme ($modo)" "$esquema" "$(ler "$KD/kdeglobals" General ColorScheme)"
  confere "kdedefaults [Icons] Theme ($modo)" "$icones" "$(ler "$KD/kdeglobals" Icons Theme)"
  confere "kdedefaults [KDE] widgetStyle ($modo)" Breeze "$(ler "$KD/kdeglobals" KDE widgetStyle)"
  confere "kdedefaults plasmarc [Theme] name ($modo)" "danos-glass-$modo" "$(ler "$KD/plasmarc" Theme name)"
  confere "kdedefaults kcminputrc [Mouse] cursorTheme ($modo)" breeze_cursors "$(ler "$KD/kcminputrc" Mouse cursorTheme)"
  confere "kdedefaults [General] font ($modo)" "Inter,10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1" "$(ler "$KD/kdeglobals" General font)"
  confere "kdedefaults [General] fixed ($modo)" "JetBrains Mono,11,-1,5,400,0,0,0,1,0,0,0,0,0,0,1" "$(ler "$KD/kdeglobals" General fixed)"
  confere "kdedefaults [WM] activeFont ($modo)" "Inter,10,-1,5,600,0,0,0,0,0,0,0,0,0,0,1,SemiBold" "$(ler "$KD/kdeglobals" WM activeFont)"
  # O Plasma 6.6 sempre grava Engine=KSplashQML (sem opcao "nenhuma" no Look and Feel); o tema "None"\n  # nao existe, entao nenhuma tela de abertura aparece (a conferir em tela: docs/testes/look-and-feel.md).\n  confere "kdedefaults ksplashrc [KSplash] Theme ($modo)" None "$(ler "$KD/ksplashrc" KSplash Theme)"
  # O esquema foi aplicado de verdade: as cores entram no kdeglobals do usuario.
  confere "[Colors:Window] BackgroundNormal ($modo)" "$(python3 - "$DANOS_TOKENS" surface-base "$modo" <<'PY'
import json, sys
tokens, nome, modo = sys.argv[1:4]
h = json.load(open(tokens, encoding="utf-8"))["color"][nome][modo]["hex"].lstrip("#")
print(",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4)))
PY
)" "$(ler kdeglobals Colors:Window BackgroundNormal)"
done

# ---------------------------------------------------------------------------
secao "Voltar ao org.danos.dark restaura exatamente o estado anterior"
aplicar dark
estado > /tmp/lnf-dark-1.txt
aplicar light
estado > /tmp/lnf-light.txt
aplicar dark
estado > /tmp/lnf-dark-2.txt
if diff -u /tmp/lnf-dark-1.txt /tmp/lnf-dark-2.txt; then confere "dark, light, dark" igual igual
else confere "dark, light, dark" igual diferente; fi
if cmp -s /tmp/lnf-dark-1.txt /tmp/lnf-light.txt; then confere "light difere de dark" diferente igual
else confere "light difere de dark" diferente diferente; fi

# ---------------------------------------------------------------------------
secao "danos-appearance: dark e light aplicam o Look and Feel inteiro"
rm -f "$XDG_CONFIG_HOME/danos/appearance.conf"
saida=$(bash "$DANOS" light 2>&1 | silencio)
printf '%s\n' "$saida"
confere "light: kdedefaults/package" org.danos.light "$(cat "$KD/package" 2> /dev/null)"
confere "light: esquema" DanOSLight "$(ler "$KD/kdeglobals" General ColorScheme)"
confere "light: sem aviso do Look and Feel" 0 "$(grep -c 'Look and Feel' <<<"$saida")"
bash "$DANOS" blur off 2>&1 | silencio
confere "blur off: Plasma Style opaco do modo" danos-solid-light "$(ler plasmarc Theme name)"
saida=$(bash "$DANOS" dark 2>&1 | silencio)
confere "dark: kdedefaults/package" org.danos.dark "$(cat "$KD/package" 2> /dev/null)"
confere "dark com o vidro desligado: Plasma Style final" danos-solid-dark "$(ler plasmarc Theme name)"
confere "dark: sem aviso do Look and Feel" 0 "$(grep -c 'Look and Feel' <<<"$saida")"
confere "status --json" \
  '{"version":1,"theme":"dark","blur":"off","accent":"blue","blur_strength":8,"auto_blur_disabled":false}' \
  "$(bash "$DANOS" status --json)"
bash "$DANOS" blur on 2>&1 | silencio
confere "blur on: Plasma Style de vidro" danos-glass-dark "$(ler plasmarc Theme name)"

# O destaque sobrevive a troca de Look and Feel.
bash "$DANOS" accent pink 2>&1 | silencio
rosa=$(python3 - "$DANOS_TOKENS" <<'PY'
import json, sys
h = json.load(open(sys.argv[1], encoding="utf-8"))["accent-variants"]["pink"]["light"]["hex"].lstrip("#")
print(",".join(str(int(h[i:i + 2], 16)) for i in (0, 2, 4)))
PY
)
bash "$DANOS" light 2>&1 | silencio
confere "light com destaque rosa: AccentColor" "$rosa" "$(ler kdeglobals General AccentColor)"
confere "light com destaque rosa: kdedefaults/package" org.danos.light "$(cat "$KD/package" 2> /dev/null)"

if [ "$FALHAS" -ne 0 ]; then printf '\n%s conferencia(s) falharam\n' "$FALHAS"; fi
exit "$FALHAS"
