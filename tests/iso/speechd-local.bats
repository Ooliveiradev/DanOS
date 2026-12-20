#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0150-speechd-so-local (CF33, #160): o speech-dispatcher que o Orca puxa nao abre porta de rede.
# Roda sobre um rootfs de mentira, sem root.

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0150-speechd-so-local.hook.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/speech-dispatcher" "$BATS_TEST_TMPDIR/bin"
  # dpkg-query de mentira: o pacote nao esta instalado (cada teste muda isso se precisar).
  printf '#!/bin/sh\nprintf "%%s" "${FAKE_DPKG:-un}"\n' > "$BATS_TEST_TMPDIR/bin/dpkg-query"
  chmod +x "$BATS_TEST_TMPDIR/bin/dpkg-query"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

aplicar() { DANOS_SPEECHD_ROOT="$RF" sh "$HOOK"; }

@test "T-SPEECHD-01: padrao do pacote (soquete Unix) passa" {
  printf '# CommunicationMethod "inet_socket"\nCommunicationMethod "unix_socket"\nSocketPath "%s"\n' '$XDG_RUNTIME_DIR/speech-dispatcher/speechd.sock' > "$RF/etc/speech-dispatcher/speechd.conf"
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"sem porta de rede"* ]]
}

@test "T-SPEECHD-02: sem a linha, vale o padrao (soquete Unix) e passa" {
  printf '# so comentarios\n\n' > "$RF/etc/speech-dispatcher/speechd.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-SPEECHD-03: inet_socket reprova e mostra a linha" {
  printf 'CommunicationMethod "inet_socket"\nPort 6560\n' > "$RF/etc/speech-dispatcher/speechd.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"inet_socket"* ]]
  [[ "$output" == *"Port 6560"* ]]
}

@test "T-SPEECHD-04: inet_socket sem aspas tambem reprova" {
  printf 'CommunicationMethod inet_socket\n' > "$RF/etc/speech-dispatcher/speechd.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-SPEECHD-05: sem o speechd.conf e sem o pacote nao ha o que conferir" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"nada a conferir"* ]]
}

@test "T-SPEECHD-06: pacote instalado e speechd.conf ausente reprova" {
  FAKE_DPKG=ii run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta"* ]]
}

@test "T-SPEECHD-07: inet_socket em speechd.conf.d tambem reprova" {
  printf '# CommunicationMethod "unix_socket"\n' > "$RF/etc/speech-dispatcher/speechd.conf"
  mkdir -p "$RF/etc/speech-dispatcher/speechd.conf.d"
  printf 'CommunicationMethod "inet_socket"\nPort 6560\n' > "$RF/etc/speech-dispatcher/speechd.conf.d/50-rede.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"Port 6560"* ]]
}

@test "T-SPEECHD-08: speechd.conf.d sem inet_socket passa" {
  printf '# nada\n' > "$RF/etc/speech-dispatcher/speechd.conf"
  mkdir -p "$RF/etc/speech-dispatcher/speechd.conf.d"
  printf 'Timeout 30\n' > "$RF/etc/speech-dispatcher/speechd.conf.d/10-tempo.conf"
  run aplicar
  [ "$status" -eq 0 ]
}