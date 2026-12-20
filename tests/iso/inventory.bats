#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/inventory.sh (#23): relatorio dos maiores pacotes e do que sobe no login. Sem root: rootfs de mentira e dpkg-query de mentira.

INV="$BATS_TEST_DIRNAME/../../scripts/inventory.sh"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/var/lib/dpkg" "$RF/etc/xdg/autostart" "$RF/usr/lib/systemd/user/default.target.wants" "$BATS_TEST_TMPDIR/bin"
  # dpkg-query de mentira: tamanho (KiB) e nome por linha, ou o estado, conforme o formato pedido.
  cat > "$BATS_TEST_TMPDIR/bin/dpkg-query" << 'EOF'
#!/bin/sh
case "$*" in
  *Installed-Size*) printf '2048\tpequeno\n10240\tgrande\n4096\tmedio\n' ;;
  *) printf 'ii \nii \nrc \n' ;;
esac
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/dpkg-query"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
}

@test "T-INV-01: lista os maiores primeiro, em MiB" {
  run "$INV" rootfs "$RF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"| 1 | \`grande\` | 10.0 |"* ]]
  [[ "$output" == *"| 3 | \`pequeno\` | 2.0 |"* ]]
  [[ "$output" == *"Pacotes instalados: 2"* ]]
}

@test "T-INV-02: DANOS_INVENTARIO_TOP limita a lista" {
  DANOS_INVENTARIO_TOP=1 run "$INV" rootfs "$RF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"\`grande\`"* ]]
  [[ "$output" != *"\`medio\`"* ]]
}

@test "T-INV-03: mostra autostart (marcando oculto) e unidades de usuario habilitadas" {
  : > "$RF/etc/xdg/autostart/org.kde.discover.notifier.desktop"
  printf '[Desktop Entry]\nHidden=true\n' > "$RF/etc/xdg/autostart/escondido.desktop"
  : > "$RF/usr/lib/systemd/user/default.target.wants/kde-baloo.service"
  run "$INV" rootfs "$RF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"\`org.kde.discover.notifier.desktop\`"* ]]
  [[ "$output" == *"\`escondido.desktop\` (oculto)"* ]]
  [[ "$output" == *"\`kde-baloo.service\` (em \`default.target.wants\`)"* ]]
}

@test "T-INV-04: diretorio que nao e rootfs e uso errado reprovam com codigo 2" {
  run "$INV" rootfs "$BATS_TEST_TMPDIR/nada"
  [ "$status" -eq 2 ]
  run "$INV"
  [ "$status" -eq 2 ]
}