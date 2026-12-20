#!/usr/bin/env bash
# SPDX-FileCopyrightText: 2026 DanOS contributors
# SPDX-License-Identifier: MIT
# Captura de tela do tema do DanOS (C2/C3). Roda DENTRO da sessão Plasma Wayland
# (VM com 3D do dono). Para cada combinação claro/escuro x vidro/sólido: aplica o tema,
# abre Dolphin, Kate, Configurações do Sistema e Konsole, um menu e um painel, e salva
# PNGs numerados com o spectacle (spectacle -b -n -o). Não usa X11. Ver docs/testes/capturas-tema.md.
#
# Uso: scripts/capturar-tema.sh [--instalar] [--dry-run] [--combinacao NOME] [-h]
#   --instalar          copia os temas e esquemas do repositório para ~/.local/share
#   --dry-run           só mostra o que faria, sem alterar nada
#   --combinacao NOME   uma só: claro-vidro, claro-solido, escuro-vidro ou escuro-solido
# Variáveis: DANOS_CAPTURAS_DIR (padrão ~/capturas-danos), DANOS_ESPERA (padrão 4, em s),
#            DANOS_ESPERA_PAINEL (padrão 60: tempo máximo para o painel aparecer, em s).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SAIDA="${DANOS_CAPTURAS_DIR:-$HOME/capturas-danos}"
ESPERA="${DANOS_ESPERA:-4}"
ESPERA_PAINEL="${DANOS_ESPERA_PAINEL:-60}"
COMBINACOES=(claro-vidro claro-solido escuro-vidro escuro-solido)
# Comando (com opções que abrem uma janela nova) | nome do arquivo | rótulo.
# O konsole usa --separate: um processo próprio, que o script pode fechar sem fechar o terminal dele.
APPS=("dolphin --new-window|dolphin|Dolphin" "kate --new|kate|Kate"
  "systemsettings|systemsettings|Configurações do Sistema" "konsole --separate|konsole|Konsole")
DRY=0
INSTALAR=0
SO=""
PIDS=()
# Processos de cada aplicativo que já existiam ao começar (não são do script e nunca são fechados).
declare -A INICIAIS=()
INICIAIS_OK=0
PRIMEIRA=1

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
    *) erro "opção desconhecida: $1"; uso >&2; exit 2 ;;
  esac
  shift
done

[[ $ESPERA =~ ^[0-9]{1,3}$ ]] || { erro "DANOS_ESPERA deve ser um número de segundos (0 a 999): $ESPERA"; exit 2; }
[[ $ESPERA_PAINEL =~ ^[0-9]{1,3}$ ]] || { erro "DANOS_ESPERA_PAINEL deve ser um número de segundos (0 a 999): $ESPERA_PAINEL"; exit 2; }

if [ -n "$SO" ]; then
  achou=0
  for c in "${COMBINACOES[@]}"; do [ "$c" = "$SO" ] && achou=1; done
  [ "$achou" -eq 1 ] || { erro "combinação desconhecida: $SO. Use: ${COMBINACOES[*]}."; exit 2; }
  COMBINACOES=("$SO")
fi

# Em --dry-run os comandos só são mostrados.
rodar() {
  if [ "$DRY" -eq 1 ]; then info "[dry-run] $*"; else "$@"; fi
}

if [ "$DRY" -eq 0 ]; then
  faltam=0
  for cmd in spectacle plasma-apply-desktoptheme plasma-apply-colorscheme pgrep; do
    command -v "$cmd" >/dev/null 2>&1 || { erro "$cmd não encontrado. Rode dentro da sessão Plasma."; faltam=1; }
  done
  [ "$faltam" -eq 0 ] || exit 1
  # O alvo é só Wayland: o spectacle em X11 capturaria outra pilha gráfica.
  if [ "${XDG_SESSION_TYPE:-}" != wayland ]; then
    erro "a sessão não é Wayland (XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-vazio}). Entre na sessão Plasma (Wayland) e rode de novo."
    exit 1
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

# Estado inicial, para devolver no fim. status --json é uma linha com chaves fixas.
TEMA_ORIGINAL=""
BLUR_ORIGINAL=""
if command -v danos-appearance >/dev/null 2>&1; then
  estado="$(danos-appearance status --json 2>/dev/null || true)"
  [[ $estado =~ \"theme\":\"(dark|light)\" ]] && TEMA_ORIGINAL="${BASH_REMATCH[1]}"
  [[ $estado =~ \"blur\":\"(on|off)\" ]] && BLUR_ORIGINAL="${BASH_REMATCH[1]}"
fi

# $1 = claro|escuro, $2 = vidro|solido. Usa o danos-appearance (motor oficial: tema do
# shell, esquema de cores e blur). Sem ele, aplica direto o esquema e o tema do shell.
aplicar() {
  local modo="$1" efeito="$2" tema blur esquema shell
  if [ "$modo" = claro ]; then tema=light; esquema=DanOSLight; else tema=dark; esquema=DanOSDark; fi
  if [ "$efeito" = vidro ]; then blur=on; shell="danos-glass-$tema"; else blur=off; shell="danos-solid-$tema"; fi
  if command -v danos-appearance >/dev/null 2>&1; then
    rodar danos-appearance "$tema"
    rodar danos-appearance blur "$blur"
  else
    erro "danos-appearance ausente: aplicando esquema e tema do shell direto; o blur do KWin NÃO muda."
    rodar plasma-apply-colorscheme "$esquema"
    rodar plasma-apply-desktoptheme "$shell"
  fi
}

# $1 = nome do processo. Lista os PIDs do usuário atual com esse nome exato.
pids_de() { pgrep -u "$(id -u)" -x "$1" 2>/dev/null || true; }

# Guarda os processos que já existiam, para nunca fechar o que não é do script.
# Sem este registro, fechar_novos não fecha nada.
registrar_iniciais() {
  local item cmd
  INICIAIS_OK=1
  for item in "${APPS[@]}"; do
    cmd="${item%%|*}"; cmd="${cmd%% *}"
    INICIAIS["$cmd"]=" $(pids_de "$cmd" | tr '\n' ' ')"
  done
}

# $1 = nome do processo. Fecha os processos desse nome que o script abriu (os que não estavam
# em INICIAIS), por SIGTERM e, se resistirem, SIGKILL. O PID de "$!" não basta: aplicativos
# como o kate e o dolphin delegam a janela a outro processo. Falha se algum sobrar.
fechar_novos() {
  local nome="$1" pid tentativas=0 sobrou
  [ "$INICIAIS_OK" -eq 1 ] || return 0
  while [ "$tentativas" -lt 10 ]; do
    sobrou=0
    for pid in $(pids_de "$nome"); do
      case "${INICIAIS[$nome]:-}" in *" $pid "*) continue ;; esac
      sobrou=1
      if [ "$tentativas" -lt 6 ]; then kill "$pid" 2>/dev/null || true; else kill -9 "$pid" 2>/dev/null || true; fi
    done
    [ "$sobrou" -eq 1 ] || return 0
    sleep 0.5
    tentativas=$((tentativas + 1))
  done
  erro "não foi possível fechar a janela de $nome; ela aparece nas capturas seguintes."
  return 1
}

# Fecha qualquer janela de aplicativo que o script tenha deixado aberta. Retorna o número de falhas.
fechar_todos() {
  local item cmd n=0
  for item in "${APPS[@]}"; do
    cmd="${item%%|*}"; cmd="${cmd%% *}"
    fechar_novos "$cmd" || n=$((n + 1))
  done
  return "$n"
}

# Espera o plasmashell redesenhar depois da troca de tema: até o painel existir (D-Bus) e mais
# ESPERA s. Sem como perguntar, espera um tempo fixo, maior na primeira combinação (logo
# depois do login o papel de parede e o painel ainda não estavam desenhados).
esperar_painel() {
  local qdbus saida fim
  if [ "$DRY" -eq 1 ]; then info "[dry-run] esperar o painel do plasmashell aparecer"; return 0; fi
  qdbus="$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus || true)"
  if [ -n "$qdbus" ] && saida="$("$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(panelIds.length)' 2>/dev/null)"; then
    fim=$((SECONDS + ESPERA_PAINEL))
    while :; do
      if [[ $saida =~ ^[[:space:]]*[1-9][0-9]*[[:space:]]*$ ]]; then sleep "$ESPERA"; return 0; fi
      if [ "$SECONDS" -ge "$fim" ]; then
        erro "o painel do plasmashell não apareceu em ${ESPERA_PAINEL}s; as capturas podem sair sem painel."
        return 1
      fi
      sleep 1
      saida="$("$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'print(panelIds.length)' 2>/dev/null || true)"
    done
  fi
  erro "não foi possível perguntar ao plasmashell pelo painel; esperando um tempo fixo."
  if [ "$PRIMEIRA" -eq 1 ] && [ "$ESPERA" -lt 15 ]; then sleep 15; else sleep "$ESPERA"; fi
}

# $1 = arquivo PNG de destino. Falha se o spectacle falhar ou não gravar o arquivo.
capturar() {
  if [ "$DRY" -eq 1 ]; then info "[dry-run] spectacle -b -n -o $1"; return 0; fi
  if ! spectacle -b -n -o "$1" >/dev/null 2>&1 || [ ! -s "$1" ]; then
    erro "o spectacle não gravou $1."
    return 1
  fi
}

# $1 = comando do aplicativo com opções, $2 = arquivo PNG. Abre, espera, captura e fecha.
capturar_app() {
  local linha="$1" arquivo="$2" cmd pid rc=0
  local -a argv
  read -ra argv <<< "$linha"
  cmd="${argv[0]}"
  if [ "$DRY" -eq 1 ]; then
    info "[dry-run] abrir $linha, esperar ${ESPERA}s, capturar $arquivo, fechar"
    return 0
  fi
  if ! command -v "$cmd" >/dev/null 2>&1; then
    erro "$cmd não encontrado; captura pulada."
    return 1
  fi
  "${argv[@]}" >/dev/null 2>&1 &
  pid=$!
  PIDS+=("$pid")
  sleep "$ESPERA"
  capturar "$arquivo" || rc=1
  kill "$pid" 2>/dev/null || true
  wait "$pid" 2>/dev/null || true
  fechar_novos "$cmd" || rc=1
  return "$rc"
}

# Menu de aplicativos: o plasmashell abre o lançador por D-Bus.
capturar_menu() {
  local arquivo="$1" qdbus rc=0
  if [ "$DRY" -eq 1 ]; then
    info "[dry-run] abrir o menu de aplicativos, capturar $arquivo, fechar"
    return 0
  fi
  qdbus="$(command -v qdbus6 || command -v qdbus-qt6 || command -v qdbus || true)"
  if [ -z "$qdbus" ]; then
    erro "qdbus não encontrado; captura do menu pulada."
    return 1
  fi
  fechar_todos || rc=1
  "$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu >/dev/null \
    || { erro "não foi possível abrir o menu de aplicativos."; return 1; }
  sleep "$ESPERA"
  capturar "$arquivo" || rc=1
  "$qdbus" org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.activateLauncherMenu >/dev/null || true
  sleep 1
  return "$rc"
}

# Painel: área de trabalho limpa, com o painel inteiro visível.
capturar_painel() {
  local rc=0
  if [ "$DRY" -eq 0 ]; then fechar_todos || rc=1; sleep "$ESPERA"; fi
  capturar "$1" || rc=1
  return "$rc"
}

# $1 = pasta da combinação, $2 = nome. Escreve indice.md em Markdown com uma linha por
# captura esperada: o arquivo, ou FALHOU quando não foi gravado.
indice_combinacao() {
  local dir="$1" combinacao="$2" bt='`' linha f
  [ "$DRY" -eq 0 ] || return 0
  {
    printf '# Capturas: %s\n\n' "$combinacao"
    printf 'Data: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'Plasma: %s\n\n' "$(plasmashell --version 2>/dev/null || echo 'não informado')"
    printf 'danos-appearance: %s%s%s\n\n' "$bt" "$(danos-appearance status --json 2>/dev/null || echo indisponível)" "$bt"
    printf '| Arquivo | O que mostra | Estado |\n|---|---|---|\n'
    for linha in "${ESPERADAS[@]}"; do
      f="${linha%%|*}"
      if [ -s "$dir/$f" ]; then
        printf '| %s%s%s | %s | gravado |\n' "$bt" "$f" "$bt" "${linha#*|}"
      else
        printf '| %s%s%s | %s | FALHOU |\n' "$bt" "$f" "$bt" "${linha#*|}"
      fi
    done
  } > "$dir/indice.md"
}

# Índice geral: uma linha por pasta de combinação que existe em $SAIDA.
indice_geral() {
  local d n
  [ "$DRY" -eq 0 ] || return 0
  {
    printf '# Capturas do tema do DanOS\n\nGeradas por scripts/capturar-tema.sh.\n\n'
    for n in claro-vidro claro-solido escuro-vidro escuro-solido; do
      d="$SAIDA/$n"
      [ -f "$d/indice.md" ] || continue
      printf -- '- [%s](%s/indice.md)\n' "$n" "$n"
    done
  } > "$SAIDA/indice.md"
}

restaurar() {
  local pid
  for pid in "${PIDS[@]}"; do kill "$pid" 2>/dev/null || true; done
  if [ "$DRY" -eq 0 ] && command -v pgrep >/dev/null 2>&1; then fechar_todos || true; fi
  [ "$DRY" -eq 0 ] || return 0
  command -v danos-appearance >/dev/null 2>&1 || return 0
  if [ -n "$TEMA_ORIGINAL" ]; then danos-appearance "$TEMA_ORIGINAL" || true; fi
  if [ -n "$BLUR_ORIGINAL" ]; then danos-appearance blur "$BLUR_ORIGINAL" || true; fi
}
trap restaurar EXIT

rodar mkdir -p "$SAIDA"
if [ "$DRY" -eq 0 ]; then registrar_iniciais; fi
falhas=0
for combinacao in "${COMBINACOES[@]}"; do
  modo="${combinacao%%-*}"
  efeito="${combinacao#*-}"
  dir="$SAIDA/$combinacao"
  info "== $combinacao =="
  aplicar "$modo" "$efeito"
  rodar mkdir -p "$dir"
  esperar_painel || falhas=$((falhas + 1))
  PRIMEIRA=0
  ESPERADAS=()
  n=0
  for item in "${APPS[@]}"; do
    linha="${item%%|*}"
    resto="${item#*|}"
    nome="${resto%%|*}"
    rotulo="${resto#*|}"
    n=$((n + 1))
    arquivo="$(printf '%02d-%s.png' "$n" "$nome")"
    ESPERADAS+=("$arquivo|$rotulo")
    info "- $rotulo -> $dir/$arquivo"
    capturar_app "$linha" "$dir/$arquivo" || falhas=$((falhas + 1))
  done
  n=$((n + 1))
  arquivo="$(printf '%02d-menu.png' "$n")"
  ESPERADAS+=("$arquivo|Menu de aplicativos")
  info "- Menu -> $dir/$arquivo"
  capturar_menu "$dir/$arquivo" || falhas=$((falhas + 1))
  n=$((n + 1))
  arquivo="$(printf '%02d-painel.png' "$n")"
  ESPERADAS+=("$arquivo|Painel")
  info "- Painel -> $dir/$arquivo"
  capturar_painel "$dir/$arquivo" || falhas=$((falhas + 1))
  indice_combinacao "$dir" "$combinacao"
done
indice_geral

info "Pronto: $SAIDA (falhas: $falhas)"
[ "$falhas" -eq 0 ] || exit 1
