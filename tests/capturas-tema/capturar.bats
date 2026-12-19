#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Testes de scripts/capturar-tema.sh com dublês (sem Plasma, sem spectacle real).

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../../scripts/capturar-tema.sh"
  BIN="$BATS_TEST_TMPDIR/bin"
  export STUB_LOG="$BATS_TEST_TMPDIR/chamadas.log"
  export DANOS_CAPTURAS_DIR="$BATS_TEST_TMPDIR/capturas"
  export DANOS_ESPERA=0
  export DANOS_ESPERA_PAINEL=2
  export HOME="$BATS_TEST_TMPDIR/home"
  export XDG_SESSION_TYPE=wayland
  mkdir -p "$BIN" "$HOME"
  : > "$STUB_LOG"
  # Aplicativos e utilitários: só registram a chamada.
  local c
  for c in plasma-apply-desktoptheme plasma-apply-colorscheme dolphin kate systemsettings konsole danos-appearance; do
    printf '#!/usr/bin/env bash\nprintf "%%s" "%s" >> "$STUB_LOG"; printf " %%s" "$@" >> "$STUB_LOG"; printf "\\n" >> "$STUB_LOG"\n' "$c" > "$BIN/$c"
  done
  # spectacle grava o PNG pedido em -o, a não ser que STUB_SPECTACLE_FALHA esteja definido.
  cat > "$BIN/spectacle" <<'EOF'
#!/usr/bin/env bash
printf 'spectacle %s\n' "$*" >> "$STUB_LOG"
[ -z "${STUB_SPECTACLE_FALHA:-}" ] || exit 1
while [ "$#" -gt 0 ]; do
  if [ "$1" = -o ]; then printf 'png' > "$2"; fi
  shift
done
EOF
  # qdbus para o menu e para a sonda do painel (evaluateScript devolve STUB_PAINEL, padrao 1).
  cat > "$BIN/qdbus6" <<'EOF'
#!/usr/bin/env bash
printf 'qdbus6 %s\n' "$*" >> "$STUB_LOG"
case "$*" in
  *evaluateScript*) echo "${STUB_PAINEL:-1}" ;;
esac
EOF
  # Sem pgrep (Git Bash no Windows) o script so roda com um dublê que nao acha processos.
  if ! command -v pgrep >/dev/null 2>&1; then
    printf '#!/usr/bin/env bash\nexit 1\n' > "$BIN/pgrep"
    SEM_PGREP=1
  fi
  chmod +x "$BIN"/*
  PATH="$BIN:$PATH"
}

teardown() {
  # Processos de janela que os testes deixaram de proposito.
  if [ -n "${JANELA_PREEXISTENTE:-}" ]; then kill "$JANELA_PREEXISTENTE" 2>/dev/null || true; fi
}

# Dublê de aplicativo que delega a janela a outro processo e sai, como o kate e o dolphin:
# o PID de "$!" do script nao e o da janela. O shebang e /bin/bash (nao env) para que o nome do
# processo (comm), usado pelo pgrep -x, seja o do arquivo, como no kate e no dolphin reais.
aplicativo_que_delega() {
  cat > "$BIN/$1" <<'EOF'
#!/bin/bash
if [ "${1:-}" = --janela ]; then sleep 30; exit 0; fi
setsid "$0" --janela >/dev/null 2>&1 &
sleep 0.3
exit 0
EOF
  chmod +x "$BIN/$1"
}

@test "captura as 4 combinações com spectacle -b -n -o e escreve os índices em Markdown" {
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  for c in claro-vidro claro-solido escuro-vidro escuro-solido; do
    for f in 01-dolphin 02-kate 03-systemsettings 04-konsole 05-menu 06-painel; do
      [ -s "$DANOS_CAPTURAS_DIR/$c/$f.png" ]
    done
    grep -q '^| Arquivo | O que mostra | Estado |$' "$DANOS_CAPTURAS_DIR/$c/indice.md"
    ! grep -q FALHOU "$DANOS_CAPTURAS_DIR/$c/indice.md"
    grep -q "($c/indice.md)" "$DANOS_CAPTURAS_DIR/indice.md"
  done
  grep -q 'spectacle -b -n -o ' "$STUB_LOG"
  ! grep -q 'spectacle.* -f' "$STUB_LOG"
}

@test "usa o danos-appearance com o tema e o blur de cada combinação" {
  run bash "$SCRIPT" --combinacao claro-solido
  [ "$status" -eq 0 ]
  grep -qx 'danos-appearance light' "$STUB_LOG"
  grep -qx 'danos-appearance blur off' "$STUB_LOG"
}

@test "sem danos-appearance aplica o esquema e o tema de shell do modo" {
  rm "$BIN/danos-appearance"
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 0 ]
  grep -qx 'plasma-apply-colorscheme DanOSDark' "$STUB_LOG"
  grep -qx 'plasma-apply-desktoptheme danos-glass-dark' "$STUB_LOG"
}

@test "fecha a janela do kate mesmo quando o PID lançado não é o da janela, e nenhuma sobra" {
  [ -z "${SEM_PGREP:-}" ] || skip "sem pgrep nesta máquina"
  for c in dolphin kate systemsettings konsole; do aplicativo_que_delega "$c"; done
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 0 ]
  for c in dolphin kate systemsettings konsole; do
    [ -z "$(pgrep -u "$(id -u)" -x "$c")" ]
  done
}

@test "não fecha janelas que já estavam abertas antes do script" {
  [ -z "${SEM_PGREP:-}" ] || skip "sem pgrep nesta máquina"
  aplicativo_que_delega dolphin
  "$BIN/dolphin" --janela &
  JANELA_PREEXISTENTE=$!
  sleep 0.5
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 0 ]
  kill -0 "$JANELA_PREEXISTENTE"
}

@test "espera o painel do plasmashell aparecer antes de capturar" {
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 0 ]
  grep -q 'evaluateScript print(panelIds.length)' "$STUB_LOG"
}

@test "painel que não aparece dentro do limite é erro em pt-BR" {
  STUB_PAINEL=0 run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 1 ]
  [[ "$output" == *"o painel do plasmashell não apareceu em 2s"* ]]
}

@test "recusa sessão que não é Wayland" {
  XDG_SESSION_TYPE=x11 run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"não é Wayland"* ]]
  [ ! -d "$DANOS_CAPTURAS_DIR" ]
}

@test "captura que falha vira FALHOU no índice e código de saída 1" {
  STUB_SPECTACLE_FALHA=1 run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 1 ]
  grep -q FALHOU "$DANOS_CAPTURAS_DIR/escuro-vidro/indice.md"
}

@test "aplicativo ausente é avisado em pt-BR e a captura é pulada" {
  rm "$BIN/kate"
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 1 ]
  [[ "$output" == *"kate não encontrado; captura pulada."* ]]
  [ -s "$DANOS_CAPTURAS_DIR/escuro-vidro/01-dolphin.png" ]
}

@test "ao terminar devolve o tema e o blur de antes" {
  printf '#!/usr/bin/env bash\nprintf "danos-appearance %%s\\n" "$*" >> "$STUB_LOG"\n[ "$1" = status ] && echo "{\\"version\\":1,\\"theme\\":\\"light\\",\\"blur\\":\\"off\\",\\"accent\\":\\"blue\\",\\"blur_strength\\":8}"\nexit 0\n' > "$BIN/danos-appearance"
  chmod +x "$BIN/danos-appearance"
  run bash "$SCRIPT" --combinacao escuro-vidro
  [ "$status" -eq 0 ]
  [ "$(grep -c '^danos-appearance' "$STUB_LOG" | head -1)" -ge 4 ]
  tail -n 3 "$STUB_LOG" | grep -qx 'danos-appearance light'
  tail -n 1 "$STUB_LOG" | grep -qx 'danos-appearance blur off'
}

@test "--dry-run não altera nada" {
  run bash "$SCRIPT" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"[dry-run]"* ]]
  # Só a leitura do estado (status --json) é permitida.
  [ "$(grep -vc '^danos-appearance status' "$STUB_LOG")" -eq 0 ]
  [ ! -d "$DANOS_CAPTURAS_DIR" ]
}

@test "opção e combinação desconhecidas saem com código 2" {
  run bash "$SCRIPT" --foo
  [ "$status" -eq 2 ]
  run bash "$SCRIPT" --combinacao nada
  [ "$status" -eq 2 ]
  DANOS_ESPERA=x run bash "$SCRIPT" --dry-run
  [ "$status" -eq 2 ]
}
