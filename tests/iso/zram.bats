#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0161-zram (#27, RNF01): a ISO leva o systemd-zram-generator, o zram-generator.conf e o sysctl de memoria
# com os valores esperados, e nao tem swap em disco. Roda sobre um rootfs de mentira, sem root.
# Os testes T-ZRAM-01 e 10 a 12 conferem os arquivos REAIS do repositorio: reprovam o CI se sairem da ISO.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0161-zram.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/lib/systemd/system-generators" "$RF/etc/systemd" "$RF/etc/sysctl.d"
  printf '#!/bin/sh\n' > "$RF/usr/lib/systemd/system-generators/zram-generator"
  chmod 0755 "$RF/usr/lib/systemd/system-generators/zram-generator"
  cp "$INC/etc/systemd/zram-generator.conf" "$RF/etc/systemd/"
  cp "$INC/etc/sysctl.d/99-danos-memoria.conf" "$RF/etc/sysctl.d/"
}

aplicar() { DANOS_ZRAM_ROOT="$RF" sh "$HOOK"; }

@test "T-ZRAM-01: a configuracao do repositorio passa" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"zram0 zstd"* ]]
}

@test "T-ZRAM-02: sem o gerador (pacote nao instalado) reprova com a causa" {
  rm "$RF/usr/lib/systemd/system-generators/zram-generator"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"systemd-zram-generator"* ]]
}

@test "T-ZRAM-03: sem o zram-generator.conf reprova" {
  rm "$RF/etc/systemd/zram-generator.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"zram-generator.conf"* ]]
}

@test "T-ZRAM-04: sem o sysctl reprova" {
  rm "$RF/etc/sysctl.d/99-danos-memoria.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-ZRAM-05: algoritmo diferente de zstd reprova" {
  sed -i 's/^compression-algorithm.*/compression-algorithm = lzo/' "$RF/etc/systemd/zram-generator.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"zstd"* ]]
}

@test "T-ZRAM-06: tamanho diferente do combinado reprova" {
  sed -i 's/^zram-size.*/zram-size = ram/' "$RF/etc/systemd/zram-generator.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"zram-size"* ]]
}

@test "T-ZRAM-07: swappiness e page-cluster diferentes reprovam" {
  sed -i 's/^vm.swappiness.*/vm.swappiness = 60/' "$RF/etc/sysctl.d/99-danos-memoria.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"swappiness"* ]]
  cp "$INC/etc/sysctl.d/99-danos-memoria.conf" "$RF/etc/sysctl.d/"
  sed -i 's/^vm.page-cluster.*/vm.page-cluster = 3/' "$RF/etc/sysctl.d/99-danos-memoria.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"page-cluster"* ]]
}

@test "T-ZRAM-08: valor so em comentario nao conta" {
  sed -i '/^vm.swappiness/d' "$RF/etc/sysctl.d/99-danos-memoria.conf"
  printf '# vm.swappiness = 100\n' >> "$RF/etc/sysctl.d/99-danos-memoria.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-ZRAM-09: swap em disco no fstab reprova; fstab sem swap passa" {
  printf 'UUID=abc / ext4 defaults 0 1\n' > "$RF/etc/fstab"
  run aplicar
  [ "$status" -eq 0 ]
  printf '/swapfile none swap sw 0 0\n' >> "$RF/etc/fstab"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"swap em disco"* ]]
}

@test "T-ZRAM-10: o pacote systemd-zram-generator esta na lista de pacotes da ISO" {
  grep -Eq '^systemd-zram-generator[[:space:]]*(#.*)?$' "$RAIZ/iso/config/package-lists/desktop.list.chroot"
}

@test "T-ZRAM-11: o hook 0161-zram existe e e executavel" {
  [ -x "$HOOK" ]
}

@test "T-ZRAM-12: o pacote nao esta na lista de remocao (purge.list)" {
  ! grep -Eq 'zram' "$RAIZ/iso/config/purge.list"
}

@test "T-ZRAM-13: outro sysctl que redefine swappiness ou page-cluster reprova; comentario nao conta" {
  printf '# vm.swappiness = 10\n' > "$RF/etc/sysctl.d/99-zz.conf"
  run aplicar
  [ "$status" -eq 0 ]
  printf 'vm.swappiness=10\n' > "$RF/etc/sysctl.d/99-zz.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"99-zz.conf"* ]]
  rm "$RF/etc/sysctl.d/99-zz.conf"
  printf 'vm.page-cluster = 3\n' > "$RF/etc/sysctl.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"sysctl.conf"* ]]
}

@test "T-ZRAM-14: sysctl da base em /usr/lib que define swappiness reprova" {
  mkdir -p "$RF/usr/lib/sysctl.d"
  printf 'vm.swappiness = 60\n' > "$RF/usr/lib/sysctl.d/10-base.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"10-base.conf"* ]]
}

@test "T-ZRAM-15: drop-in de zram-generator.conf.d reprova" {
  mkdir -p "$RF/etc/systemd/zram-generator.conf.d"
  printf '[zram0]\nzram-size = ram\n' > "$RF/etc/systemd/zram-generator.conf.d/x.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"drop-in"* ]]
}