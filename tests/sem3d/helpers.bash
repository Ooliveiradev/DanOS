# Ambiente isolado para os testes do danos-detect-3d.
SCRIPT="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/bin/danos-detect-3d"

setup() {
  TMPD=$(mktemp -d)
  export XDG_CONFIG_HOME="$TMPD/config"
  export NOTIFY_LOG="$TMPD/notify.log"
  export APPEARANCE_LOG="$TMPD/appearance.log"
  export DANOS_APPEARANCE="$BATS_TEST_DIRNAME/stubs/danos-appearance"
  export DANOS_DRI_DIR="$TMPD/dri"
  mkdir -p "$DANOS_DRI_DIR" "$TMPD/bin"
  touch "$NOTIFY_LOG" "$APPEARANCE_LOG"
  # Stubs na frente do PATH; eglinfo e glxinfo reais nunca sao usados.
  for t in glxinfo eglinfo notify-send; do cp "$BATS_TEST_DIRNAME/stubs/$t" "$TMPD/bin/$t"; done
  export PATH="$TMPD/bin:$PATH"
  CONF="$XDG_CONFIG_HOME/danos"
}

teardown() { rm -rf "$TMPD"; }

use() { export FIXTURE="$BATS_TEST_DIRNAME/fixtures/glxinfo-$1.txt"; }
