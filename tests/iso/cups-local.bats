#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0140-cups-so-local (CF29, #156): o CUPS da ISO so escuta na maquina, sem Browsing, e o cups-browsed
# (descoberta de impressoras na rede) fica mascarado. Roda sobre um rootfs de mentira, sem root.

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0140-cups-so-local.hook.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/cups"
}

# O padrao do cupsd.conf do Ubuntu (resumido): escuta em localhost e no soquete, Browsing No.
conf_padrao() {
  cat > "$RF/etc/cups/cupsd.conf" << 'EOF'
# Only listen for connections from the local machine.
Listen localhost:631
Listen /run/cups/cups.sock

# Show shared printers on the local network.
Browsing No
BrowseLocalProtocols none
DefaultAuthType Basic
EOF
}

aplicar() { DANOS_CUPS_ROOT="$RF" sh "$HOOK"; }

@test "T-CUPS-01: padrao do Ubuntu passa e o cups-browsed fica mascarado" {
  conf_padrao
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(readlink "$RF/etc/systemd/system/cups-browsed.service")" = "/dev/null" ]
}

@test "T-CUPS-02: Listen em todas as interfaces reprova e nomeia a linha" {
  conf_padrao
  printf 'Listen *:631\n' >> "$RF/etc/cups/cupsd.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"escuta fora da maquina"* ]]
  [[ "$output" == *"Listen *:631"* ]]
  [ ! -e "$RF/etc/systemd/system/cups-browsed.service" ]
}

@test "T-CUPS-03: Port (escuta em todas as interfaces) reprova" {
  conf_padrao
  printf 'Port 631\n' >> "$RF/etc/cups/cupsd.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-CUPS-04: Browsing ligado reprova" {
  conf_padrao
  sed -i 's/^Browsing No/Browsing Yes/' "$RF/etc/cups/cupsd.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"Browsing"* ]]
}

@test "T-CUPS-05: sem a linha Browsing (padrao do cupsd e ligado) reprova" {
  conf_padrao
  sed -i '/^Browsing/d' "$RF/etc/cups/cupsd.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-CUPS-06: linha comentada nao conta (Listen *:631 em comentario passa)" {
  conf_padrao
  printf '#Listen *:631\n  # Browsing Yes\n' >> "$RF/etc/cups/cupsd.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-CUPS-07: sem cupsd.conf reprova com a causa" {
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"cups-daemon"* ]]
}

@test "T-CUPS-08: o cups esta na lista de pacotes da ISO" {
  grep -Eq '^cups[[:space:]]*(#.*)?$' "$BATS_TEST_DIRNAME/../../iso/config/package-lists/desktop.list.chroot"
}