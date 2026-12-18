# SPDX-License-Identifier: MIT
# Funcoes comuns dos testes do danos-appearance.

SCRIPT="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/bin/danos-appearance"
STUBS="$BATS_TEST_DIRNAME/stubs"

# Ambiente isolado por teste: HOME, XDG_CONFIG_HOME e PATH proprios.
# O PATH do script contem so os stubs e as ferramentas basicas, para que um KDE real
# na maquina de quem roda os testes nunca seja chamado.
preparar_ambiente() {
  export HOME="$BATS_TEST_TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config"
  mkdir -p "$HOME"
  export STUB_LOG="$BATS_TEST_TMPDIR/chamadas.log"
  : > "$STUB_LOG"
  unset STUB_AVAILABLE
  # Cores de destaque vem do tokens.json do repositorio (na ISO fica em /usr/share/danos/).
  export DANOS_TOKENS="$BATS_TEST_DIRNAME/../../design/tokens.json"

  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN"
  local f t
  for f in "$STUBS"/*; do
    cp "$f" "$BIN/"
    chmod +x "$BIN/${f##*/}"
  done
  for t in bash env mkdir cat grep; do
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$(command -v "$t")" > "$BIN/$t"
    chmod +x "$BIN/$t"
  done
  # shellcheck disable=SC2034 # usada pelos arquivos .bats
  CONF="$XDG_CONFIG_HOME/danos/appearance.conf"
}

# Executa o script sob teste com os argumentos dados.
danos() { PATH="$BIN" "$BASH" "$SCRIPT" "$@"; }

# Remove um stub do PATH, simulando comando nao instalado.
remover_stub() { rm -f "$BIN/$1"; }

# Verdadeiro se alguma chamada registrada contem o texto dado.
chamou() { grep -qF -- "$1" "$STUB_LOG"; }

# Verdadeiro se nenhuma chamada registrada contem o texto dado.
nao_chamou() { ! chamou "$1"; }

# Marca teste que falha hoje por defeito conhecido do script (issue #35).
falha_conhecida() { skip "falha conhecida, vira requisito de #35: $1"; }
