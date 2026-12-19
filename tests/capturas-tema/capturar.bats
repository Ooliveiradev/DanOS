#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Testes de scripts/capturar-tema.sh com dublês (sem Plasma, sem spectacle real).

setup() {
  SCRIPT="$BATS_TEST_DIRNAME/../../scripts/capturar-tema.sh"
  BIN="$BATS_TEST_TMPDIR/bin"
  export STUB_LOG="$BATS_TEST_TMPDIR/chamadas.log"
  export DANOS_CAPTURAS_DIR="$BATS_TEST_TMPDIR/capturas"
  export DANOS_ESPERA=0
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
  # qdbus para o menu.
  printf '#!/usr/bin/env bash\nprintf "qdbus6 %%s\\n" "$*" >> "$STUB_LOG"\n' > "$BIN/qdbus6"
  chmod +x "$BIN"/*
  PATH="$BIN:$PATH"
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
