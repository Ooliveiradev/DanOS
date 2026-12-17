#!/usr/bin/env bats
# Testes do danos-detect-3d (RF14, T-APP-05).

load helpers

@test "classify: llvmpipe e software" {
  use llvmpipe
  run bash "$SCRIPT" classify
  [ "$status" -eq 0 ]; [ "$output" = software ]
}

@test "classify: softpipe e software" {
  use softpipe
  run bash "$SCRIPT" classify
  [ "$output" = software ]
}

@test "classify: GPU Intel e hardware" {
  use intel
  run bash "$SCRIPT" classify
  [ "$output" = hardware ]
}

@test "classify: virtio-gpu (virgl) e hardware" {
  use virgl
  run bash "$SCRIPT" classify
  [ "$output" = hardware ]
}

@test "classify: sem ferramenta e sem /dev/dri e software" {
  run bash "$SCRIPT" classify
  [ "$output" = software ]
}

@test "classify: sem ferramenta e com no DRI e desconhecido" {
  touch "$DANOS_DRI_DIR/renderD128"
  run bash "$SCRIPT" classify
  [ "$output" = desconhecido ]
}

@test "software no primeiro login: desliga blur, marca, avisa" {
  use llvmpipe
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q '^blur off$' "$APPEARANCE_LOG"
  grep -q '^BLUR=off$' "$CONF/appearance.conf"
  grep -q '^AUTO_BLUR_DISABLED=true$' "$CONF/appearance.conf"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 1 ]
  grep -q 'vidro fosco foi desligado' "$NOTIFY_LOG"
}

@test "aviso aparece uma vez so em logins seguintes" {
  use llvmpipe
  bash "$SCRIPT"; bash "$SCRIPT"; bash "$SCRIPT"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 1 ]
  [ "$(wc -l < "$APPEARANCE_LOG")" -eq 1 ]
}

@test "hardware no primeiro login: blur fica ligado, sem aviso" {
  use intel
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  [ ! -s "$APPEARANCE_LOG" ]
  [ ! -s "$NOTIFY_LOG" ]
  grep -q '^CLASS=hardware$' "$CONF/graphics.state"
}

@test "respeita o usuario: blur religado nao e desligado de novo" {
  use llvmpipe
  bash "$SCRIPT"
  printf 'THEME=dark\nBLUR=on\n' > "$CONF/appearance.conf"
  bash "$SCRIPT"
  grep -q '^BLUR=on$' "$CONF/appearance.conf"
  [ "$(wc -l < "$APPEARANCE_LOG")" -eq 1 ]
}

@test "blur ja desligado pelo usuario: nao marca automatico nem avisa" {
  use llvmpipe
  mkdir -p "$CONF"; printf 'THEME=dark\nBLUR=off\n' > "$CONF/appearance.conf"
  bash "$SCRIPT"
  [ ! -s "$APPEARANCE_LOG" ]
  [ ! -s "$NOTIFY_LOG" ]
  ! grep -q AUTO_BLUR_DISABLED "$CONF/appearance.conf"
}

@test "troca para hardware depois de desligar automatico: sugere, nao liga" {
  use llvmpipe
  bash "$SCRIPT"
  use intel
  bash "$SCRIPT"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 2 ]
  tail -n1 "$NOTIFY_LOG" | grep -q 'agora tem aceleração'
  grep -q '^BLUR=off$' "$CONF/appearance.conf"
  [ "$(wc -l < "$APPEARANCE_LOG")" -eq 1 ]
}

@test "sugestao nao se repete" {
  use llvmpipe; bash "$SCRIPT"
  use intel; bash "$SCRIPT"; bash "$SCRIPT"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 2 ]
}

@test "troca para hardware com blur ja ligado pelo usuario: sem sugestao" {
  use llvmpipe; bash "$SCRIPT"
  printf 'THEME=dark\nBLUR=on\n' > "$CONF/appearance.conf"
  use intel; bash "$SCRIPT"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 1 ]
}

@test "software de novo apos hardware: desliga e avisa outra vez" {
  use intel; bash "$SCRIPT"
  use llvmpipe; bash "$SCRIPT"
  [ "$(wc -l < "$NOTIFY_LOG")" -eq 1 ]
  grep -q '^BLUR=off$' "$CONF/appearance.conf"
}

@test "falha do danos-appearance: erro e tenta de novo no proximo login" {
  use llvmpipe
  APPEARANCE_FAIL=1 run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [ ! -e "$CONF/graphics.state" ]
  run bash "$SCRIPT"
  [ "$status" -eq 0 ]
  grep -q '^BLUR=off$' "$CONF/appearance.conf"
}

@test "arquivo de estado malicioso nao executa comandos" {
  use llvmpipe
  mkdir -p "$CONF"
  printf 'CLASS=hardware\n$(touch %s/pwned)\nAUTO_DISABLED=true\n' "$TMPD" > "$CONF/graphics.state"
  printf 'BLUR=on\n`touch %s/pwned2`\n' "$TMPD" > "$CONF/appearance.conf"
  run bash "$SCRIPT"
  [ ! -e "$TMPD/pwned" ]; [ ! -e "$TMPD/pwned2" ]
}

@test "autostart: detector roda antes do apply na mesma entrada (sem corrida)" {
  d="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/etc/skel/.config/autostart"
  [ ! -e "$d/danos-detect-3d.desktop" ]
  run grep -E '^Exec=.*danos-detect-3d;[[:space:]]*danos-appearance apply' "$d/danos-appearance.desktop"
  [ "$status" -eq 0 ]
}