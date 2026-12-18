#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
# Captura de tela do tema do DanOS (C2/C3). Roda DENTRO da sessao Plasma Wayland
# (VM com 3D do dono). Para cada combinacao claro/escuro x vidro/solido: aplica o tema,
# abre Dolphin, Kate, Configuracoes do Sistema e Konsole, um menu e um painel, e salva
# PNGs numerados com spectacle. Ver docs/testes/capturas-tema.md.
#
# Uso: scripts/capturar-tema.sh [--instalar] [--dry-run] [--combinacao NOME] [-h]
#   --instalar          copia os temas e esquemas do repositorio para ~/.local/share
#   --dry-run           so mostra o que faria, sem alterar nada
#   --combinacao NOME   uma so: claro-vidro, claro-solido, escuro-vidro ou escuro-solido
# Variaveis: DANOS_CAPTURAS_DIR (padrao ~/capturas-danos), DANOS_ESPERA (padrao 4, em s).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SAIDA="${DANOS_CAPTURAS_DIR:-$HOME/capturas-danos}"
ESPERA="${DANOS_ESPERA:-4}"
COMBINACOES=(claro-vidro claro-solido escuro-vidro escuro-solido)
APPS=("dolphin|Dolphin" "kate|Kate" "systemsettings|Configuracoes do Sistema" "konsole|Konsole")
DRY=0
INSTALAR=0
SO=""

erro() { printf 'capturar-tema: %s\n' "$*" >&2; }
info() { printf '%s\n' "$*"; }

uso() { sed -n '4,13p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

while [ "$#" -gt 0 ]; do
  case "$1" in
    --instalar) INSTALAR=1 ;;
    --dry-run) DRY=1 ;;
    --combinacao)
      [ "$#" -ge 2 ] || { erro "--combinacao exige um nome."; exit 2; }
      SO="$2"; shift ;;
    -h|--help) uso; exit 0 ;;
    *) erro "opcao desconhecida: $1"; uso >&2; exit 2 ;;
  esac
  shift
done

if [ -n "$SO" ]; then
  achou=0
  for c in "${COMBINACOES[@]}"; do [ "$c" = "$SO" ] && achou=1; done
  [ "$achou" -eq 1 ] || { erro "combinacao desconhecida: $SO. Use: ${COMBINACOES[*]}."; exit 2; }
  COMBINACOES=("$SO")
fi

# Em --dry-run os comandos so sao mostrados.
rodar() {
  if [ "$DRY" -eq 1 ]; then info "[dry-run] $*"; else "$@"; fi
}

if [ "$DRY" -eq 0 ]; then
  faltam=0
  for cmd in spectacle plasma-apply-desktoptheme plasma-apply-colorscheme; do
    command -v "$cmd" >/dev/null 2>&1 || { erro "$cmd nao encontrado. Rode dentro da sessao Plasma."; faltam=1; }
  done
  [ "$faltam" -eq 0 ] || exit 1
  if [ "${XDG_SESSION_TYPE:-}" != wayland ]; then
    erro "aviso: a sessao nao e Wayland (XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-vazio}); o resultado pode diferir do alvo."
  fi
fi

if [ "$INSTALAR" -eq 1 ]; then
  info "Instalando temas e esquemas de cores em ~/.local/share"
  rodar mkdir -p "$HOME/.local/share/plasma/desktoptheme" "$HOME/.local/share/color-schemes"
  for tema in "$ROOT"/packages/danos-theme/danos-*; do
    [ -d "$tema" ] || continue
    rodar cp -a "$tema" "$HOME/.local/share/plasma/desktoptheme/"
  done
  for esquema in "$ROOT"/iso/config/includes.chroot/usr/share/color-schemes/DanOS*.colors; do
    [ -f "$esquema" ] || continue
    rodar cp -a "$esquema" "$HOME/.local/share/color-schemes/"
  done
fi

# Estado inicial, para devolver no fim. status --json e uma linha com chaves fixas.
TEMA_ORIGINAL=""
BLUR_ORIGINAL=""
if command -v danos-appearance >/dev/null 2>&1; then
  estado="$(danos-appearance status --json 2>/dev/null || true)"
  [[ $estado =~ \"theme\":\"(dark|light)\" ]] && TEMA_ORIGINAL="${BASH_REMATCH[1]}"
  [[ $estado =~ \"blur\":\"(on|off)\" ]] && BLUR_ORIGINAL="${BASH_REMATCH[1]}"
fi

# $1 = claro|escuro, $2 = vidro|solido. Usa o danos-appearance (motor oficial); sem ele,
# aplica direto o esquema e o tema do shell.
aplicar() {
  local modo="$1" efeito="$2" tema blur esquema shell
  if [ "$modo" = claro ]; then tema=light; esquema=DanOSLight; else tema=dark; esquema=DanOSDark; fi
  if [ "$efeito" = vidro ]; then blur=on; shell=danos-glass; else blur=off; shell=danos-solid; fi
  if command -v danos-appearance >/dev/null 2>&1; then
    rodar danos-appearance "$tema"
    rodar danos-appearance blur "$blur"
  else
    erro "danos-appearance ausente: aplicando esquema e tema do shell direto; o blur do KWin NAO muda."
    rodar plasma-apply-colorscheme "$esquema"
    rodar plasma-apply-desktoptheme "$shell"
  fi
}

# $1 = arquivo PNG de destino.
capturar() {
  rodar spectacle -b -n -f -o "$1"
}

# $1 = comando do aplicativo, $2 = arquivo PNG. Abre, espera, captura e fecha.
capturar_app() {
  local cmd="$1" arquivo="$2" pid
  if [ "$DRY" -eq 1 ]; then
    info "[dry-run] abrir $cmd, esperar ${ESPERA}s, capturar $arquivo, fechar"
    return 0
  fi
  if ! command -v "$cmd" >/dev/null 2>&1; then
    erro "$cmd nao encontrado; captura pulada."
    return 1
  fi
  "$cmd" >/dev/null 2>&1 &
  pid=$!
  sleep "$ESPERA"
  capturar "$arquivo"
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
}

# Menu de aplicativos: o plasmashell abre o lancador por D-Bus.
capturar_menu() {
  local arquivo="$1" qdbus
  if [ "$DRY" -eq 1 ]; then
    info "[dry-run] abrir o menu de aplicativos, capturar $arquivo, fechar"
    return 0
  fi
  qdbus="$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus || true)"
  if [ -z "$qdbus" ]; then
    erro "qdbus nao encontrado; captura do menu pulada."
    return 1
  fi
  "$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu >/dev/null
  sleep "$ESPERA"
  capturar "$arquivo"
  "$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu >/dev/null || true
  sleep 1
}

# Painel: area de trabalho limpa, com o painel inteiro visivel.
capturar_painel() {
  local arquivo="$1"
  sleep "$ESPERA"
  capturar "$arquivo"
}

indice_combinacao() {
  local bt='`'
  local dir="$1" combinacao="$2"
  [ "$DRY" -eq 0 ] || return 0
  {
    printf '# Capturas: %s\n\n' "$combinacao"
    printf 'Data: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'Plasma: %s\n\n' "$(plasmashell --version 2>/dev/null || echo 'nao informado')"
    printf 'danos-appearance: %s%s%s\n\n' "$bt" "$(danos-appearance status --json 2>/dev/null || echo indisponivel)" "$bt"
    printf '| Arquivo | O que mostra |\n|---|---|\n'
    local f
    for f in "$dir"/*.png; do
      [ -e "$f" ] || continue
      printf '| %s%s%s | %s |\n' "$bt" "$(basename "$f")" "$bt" "$(basename "$f" .png | sed 's/^[0-9]*-//; s/-/ /g')"
    done
  } > "$dir/indice.md"
}

indice_geral() {
  [ "$DRY" -eq 0 ] || return 0
  {
    printf '# Capturas do tema do DanOS\n\nGeradas por scripts/capturar-tema.sh.\n\n'
    local c
    for c in "${COMBINACOES[@]}"; do
      printf -- '- [%s](%s/indice.md)\n' "$c" "$c"
    done
  } > "$SAIDA/indice.md"
}

restaurar() {
  [ "$DRY" -eq 0 ] || return 0
  command -v danos-appearance >/dev/null 2>&1 || return 0
  if [ -n "$TEMA_ORIGINAL" ]; then danos-appearance "$TEMA_ORIGINAL" || true; fi
  if [ -n "$BLUR_ORIGINAL" ]; then danos-appearance blur "$BLUR_ORIGINAL" || true; fi
}
trap restaurar EXIT

rodar mkdir -p "$SAIDA"
falhas=0
for combinacao in "${COMBINACOES[@]}"; do
  modo="${combinacao%%-*}"
  efeito="${combinacao#*-}"
  dir="$SAIDA/$combinacao"
  info "== $combinacao =="
  aplicar "$modo" "$efeito"
  rodar mkdir -p "$dir"
  if [ "$DRY" -eq 0 ]; then sleep "$ESPERA"; fi
  n=0
  for item in "${APPS[@]}"; do
    cmd="${item%%|*}"
    rotulo="${item#*|}"
    n=$((n + 1))
    arquivo="$(printf '%s/%02d-%s.png' "$dir" "$n" "${cmd}")"
    info "- $rotulo -> $arquivo"
    capturar_app "$cmd" "$arquivo" || falhas=$((falhas + 1))
  done
  n=$((n + 1))
  arquivo="$(printf '%s/%02d-menu.png' "$dir" "$n")"
  info "- Menu -> $arquivo"
  capturar_menu "$arquivo" || falhas=$((falhas + 1))
  n=$((n + 1))
  arquivo="$(printf '%s/%02d-painel.png' "$dir" "$n")"
  info "- Painel -> $arquivo"
  capturar_painel "$arquivo" || falhas=$((falhas + 1))
  indice_combinacao "$dir" "$combinacao"
done
indice_geral

info "Pronto: $SAIDA (falhas: $falhas)"
[ "$falhas" -eq 0 ] || exit 1
