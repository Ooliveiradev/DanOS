#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/gate-debs-proprios.sh (#138): a build da ISO reprova se os .deb proprios puxarem pacote -dev (RNF02)
# ou unidade de sistema .socket que abra porta de rede. dpkg-query e dpkg de mentira no PATH, sem root.

GATE="$BATS_TEST_DIRNAME/../../scripts/gate-debs-proprios.sh"

setup() {
  BIN="$BATS_TEST_TMPDIR/bin"
  PKGS="$BATS_TEST_TMPDIR/pacotes.txt" # estado atual: "<status> <pacote>" por linha
  UNIDADES="$BATS_TEST_TMPDIR/unidades"
  ANTES="$BATS_TEST_TMPDIR/antes.txt"
  mkdir -p "$BIN" "$UNIDADES"
  cat > "$BIN/dpkg-query" << EOF
#!/bin/sh
cat "$PKGS"
EOF
  # dpkg -L <pacote>: os arquivos .socket/.service do pacote em \$UNIDADES/<pacote>/.
  cat > "$BIN/dpkg" << EOF
#!/bin/sh
[ "\$1" = "-L" ] || exit 2
find "$UNIDADES/\$2" -type f 2> /dev/null || true
EOF
  chmod +x "$BIN/dpkg-query" "$BIN/dpkg"
  PATH="$BIN:$PATH"
  printf 'ii  base-files\nii  qml6-module-org-kde-kirigami\nri  pacote-removido\n' > "$PKGS"
  bash "$GATE" antes "$ANTES"
}

# Cria uma unidade em $UNIDADES/<pacote>/systemd/system/<nome> com o conteudo dado e a lista como arquivo do pacote.
unidade() {
  local pacote="$1" nome="$2" conteudo="$3"
  mkdir -p "$UNIDADES/$pacote/systemd/system"
  printf '%s\n' "$conteudo" > "$UNIDADES/$pacote/systemd/system/$nome"
}

novo() { printf 'ii  %s\n' "$1" >> "$PKGS"; }

@test "T-GATE-01: pacote novo comum passa" {
  novo danos-settings
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pacotes novos pelos .deb proprios: 1"* ]]
}

@test "T-GATE-02: nada novo passa" {
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
  [[ "$output" == *"pacotes novos pelos .deb proprios: 0"* ]]
}

@test "T-GATE-03: pacote -dev novo reprova e e nomeado" {
  novo danos-settings
  novo libkf6coreaddons-dev
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 1 ]
  [[ "$output" == *"pacote -dev"* ]]
  [[ "$output" == *"libkf6coreaddons-dev"* ]]
}

@test "T-GATE-04: pacote -dev que ja estava na base nao reprova" {
  printf 'ii  libfoo-dev\n' >> "$PKGS"
  bash "$GATE" antes "$ANTES"
  novo danos-settings
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
}

@test "T-GATE-05: .socket com porta reprova (numero, IPv4 e IPv6)" {
  novo daemon-novo
  local linha
  for linha in 'ListenStream=631' 'ListenStream=0.0.0.0:80' 'ListenDatagram=127.0.0.1:5353' 'ListenStream=[::]:631' 'ListenStream=[::1]:8080' 'ListenSequentialPacket=9000'; do
    rm -rf "$UNIDADES/daemon-novo"
    unidade daemon-novo daemon.socket "$(printf '[Socket]\n%s' "$linha")"
    run bash "$GATE" conferir "$ANTES"
    [ "$status" -eq 1 ] || { echo "nao reprovou: $linha"; return 1; }
    [[ "$output" == *"abre porta de rede"* ]]
  done
}

@test "T-GATE-06: .socket Unix (caminho e abstrato) passa" {
  novo daemon-novo
  unidade daemon-novo daemon.socket "$(printf '[Socket]\nListenStream=/run/daemon.sock\nListenStream=@daemon')"
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
  [[ "$output" == *"unidade de sistema nova (daemon-novo)"* ]]
}

@test "T-GATE-07: .service sem Listen passa e Listen comentado nao conta" {
  novo daemon-novo
  unidade daemon-novo daemon.service "$(printf '[Service]\nExecStart=/usr/bin/daemon')"
  unidade daemon-novo outra.socket "$(printf '[Socket]\n# ListenStream=631')"
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
}

@test "T-GATE-08: unidade de pacote que ja estava instalado nao e olhada" {
  unidade base-files base.socket "$(printf '[Socket]\nListenStream=631')"
  novo danos-settings
  run bash "$GATE" conferir "$ANTES"
  [ "$status" -eq 0 ]
}

@test "T-GATE-09: sem a lista de antes e modo invalido falham com saida 2" {
  run bash "$GATE" conferir "$BATS_TEST_TMPDIR/nao-existe.txt"
  [ "$status" -eq 2 ]
  run bash "$GATE" xyz "$ANTES"
  [ "$status" -eq 2 ]
}
