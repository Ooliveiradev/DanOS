#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0180-plasma-leve (#23, RNF01): a imagem sai com o Baloo desligado e sem KDE Connect, Akonadi nem e-mail/agenda do KDE.
# Roda sobre um rootfs de mentira, sem root. Tambem confere os arquivos reais de includes.chroot e o purge.list.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0180-plasma-leve.hook.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/xdg" "$RF/etc/skel/.config" "$RF/var/lib/dpkg" "$BATS_TEST_TMPDIR/bin"
  : > "$RF/var/lib/dpkg/status"
  # dpkg-query de mentira: lista com o estado de FAKE_ESTADO (padrao "ii") cada nome de FAKE_PKGS que casa com o padrao pedido (ultimo argumento).
  cat > "$BATS_TEST_TMPDIR/bin/dpkg-query" << 'EOF'
#!/bin/sh
for a; do p="$a"; done
for n in ${FAKE_PKGS:-}; do
  case "$n" in $p) printf '%s  %s\n' "${FAKE_ESTADO:-ii}" "$n" ;; esac
done
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/dpkg-query"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  baloo_ok
}

baloo_ok() {
  printf '[Basic Settings]\nIndexing-Enabled=false\n' | tee "$RF/etc/xdg/baloofilerc" > "$RF/etc/skel/.config/baloofilerc"
}

aplicar() { DANOS_LEVE_ROOT="$RF" sh "$HOOK"; }

@test "T-LEVE-01: Baloo desligado nos dois lugares e sem os pacotes passa" {
  FAKE_PKGS="baloo6 dolphin kate" run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"Baloo desligado"* ]]
}

@test "T-LEVE-02: kdeconnect instalado reprova" {
  FAKE_PKGS="kdeconnect dolphin" run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kdeconnect"* ]]
}

@test "T-LEVE-03: pacote do Akonadi (padrao akonadi*) reprova" {
  FAKE_PKGS="akonadi-server" run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"akonadi-server"* ]]
}

@test "T-LEVE-04: kmail, korganizer, kaddressbook e kontact reprovam, um a um" {
  for p in kmail korganizer kaddressbook kontact; do
    FAKE_PKGS="$p" run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"($p)"* ]]
  done
}

@test "T-LEVE-05: sem baloofilerc no padrao do sistema reprova" {
  rm "$RF/etc/xdg/baloofilerc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/xdg/baloofilerc"* ]]
}

@test "T-LEVE-06: sem baloofilerc no skel reprova" {
  rm "$RF/etc/skel/.config/baloofilerc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/skel/.config/baloofilerc"* ]]
}

@test "T-LEVE-07: Indexing-Enabled=true reprova" {
  printf '[Basic Settings]\nIndexing-Enabled=true\n' > "$RF/etc/skel/.config/baloofilerc"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-LEVE-08: a chave so vale em [Basic Settings]; em outra secao reprova" {
  printf '[General]\nIndexing-Enabled=false\n' > "$RF/etc/xdg/baloofilerc"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-LEVE-09: comentario nao conta, e o ultimo valor vale" {
  printf '[Basic Settings]\n# Indexing-Enabled=false\n' > "$RF/etc/xdg/baloofilerc"
  run aplicar
  [ "$status" -eq 1 ]
  printf '[Basic Settings]\nIndexing-Enabled=true\nIndexing-Enabled=false\n' > "$RF/etc/xdg/baloofilerc"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-LEVE-10: lancador do kdeconnectd no autostart reprova mesmo sem o pacote conhecido" {
  mkdir -p "$RF/etc/xdg/autostart"
  : > "$RF/etc/xdg/autostart/org.kde.kdeconnect.daemon.desktop"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"org.kde.kdeconnect.daemon.desktop"* ]]
}

@test "T-LEVE-11: servico D-Bus do Akonadi reprova" {
  mkdir -p "$RF/usr/share/dbus-1/services"
  : > "$RF/usr/share/dbus-1/services/org.freedesktop.Akonadi.Control.service"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-LEVE-12: o baloofilerc entregue pela ISO passa no proprio hook" {
  cp "$RAIZ/iso/config/includes.chroot/etc/xdg/baloofilerc" "$RF/etc/xdg/baloofilerc"
  cp "$RAIZ/iso/config/includes.chroot/etc/skel/.config/baloofilerc" "$RF/etc/skel/.config/baloofilerc"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-LEVE-13: purge.list lista os pacotes que nao entram" {
  for p in kdeconnect 'akonadi*' kmail korganizer kaddressbook kontact; do
    grep -qxF "$p" "$RAIZ/iso/config/purge.list"
  done
}

@test "T-LEVE-14: o Baloo nao sai da ISO (Dolphin e a busca usam as bibliotecas)" {
  run grep -Eq '^[[:space:]]*(baloo|libkf6baloo)' "$RAIZ/iso/config/purge.list"
  [ "$status" -eq 1 ]
}

@test "T-LEVE-15: sem o banco do dpkg a conferencia reprova em vez de passar em branco" {
  rm "$RF/var/lib/dpkg/status"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"banco do dpkg"* ]]
}

@test "T-LEVE-16: pacote instalado com hold (hi) reprova; so desejado e nao instalado (in) e removido com config (rc) passam" {
  FAKE_ESTADO=hi FAKE_PKGS="kdeconnect" run aplicar
  [ "$status" -eq 1 ]
  FAKE_ESTADO=in FAKE_PKGS="kdeconnect" run aplicar
  [ "$status" -eq 0 ]
  FAKE_ESTADO=rc FAKE_PKGS="kdeconnect" run aplicar
  [ "$status" -eq 0 ]
}