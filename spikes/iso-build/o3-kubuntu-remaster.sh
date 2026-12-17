#!/usr/bin/env bash
# Opcao O3 do spike: remasterizar a ISO oficial do Kubuntu.
# Uso: o3-kubuntu-remaster.sh <estagio>
#   inspect    baixa, confere o hash e imprime o layout da ISO (nao modifica nada)
#   baseline   ISO original com so o grub.cfg ajustado, iniciada em BIOS, UEFI e UEFI+Secure Boot
#   remaster   remove pacotes, adiciona pacotes, remonta o squashfs e a ISO, e inicia nos 3 modos
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HERE/common.sh"

summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "$*" >> "$GITHUB_STEP_SUMMARY"; fi; }

# Gera um grub.cfg de teste: GRUB no console serial (diagnostico), timeout curto e
# console serial do kernel na primeira entrada.
make_test_grub_cfg() {
  {
    printf 'serial --unit=0 --speed=115200\n'
    printf 'terminal_input serial console\n'
    printf 'terminal_output serial console\n'
    sed -e 's/^set timeout=30/set timeout=1/' \
        -e '0,/quiet splash/s//console=tty0 console=ttyS0,115200n8 systemd.show_status=1 loglevel=6/' \
        grub.cfg
  } > grub.test.cfg
  log "grub.test.cfg (diferencas)"
  diff grub.cfg grub.test.cfg || true
}

extract_grub_cfg() {
  cd "$WORK"
  xorriso -osirrox on -indev base.iso -extract /boot/grub/grub.cfg grub.cfg 2>&1 | tail -n 2
}

# Monta a ISO de saida a partir de base.iso, trocando o grub.cfg e, opcionalmente, o squashfs.
# METHOD=keep     modifica a ISO original preservando a area de boot (-boot_image any keep)
# METHOD=mkisofs  extrai a arvore e recria a ISO com as opcoes de boot da original
build_iso() {
  local out="$1" sq="${2:-}"
  cd "$WORK"
  rm -f "$out"
  log "Montando $out (metodo: ${METHOD:-keep})"
  case "${METHOD:-keep}" in
    keep)
      local args=(-indev base.iso -outdev "$out" -boot_image any keep -overwrite on
                  -map grub.test.cfg /boot/grub/grub.cfg)
      if [ -n "$sq" ]; then args+=(-map "$sq" /casper/filesystem.squashfs); fi
      args+=(-commit)
      local rc=0
      xorriso "${args[@]}" > xorriso.log 2>&1 || rc=$?
      echo "xorriso (keep) saiu com codigo $rc. Saida completa:"
      cat xorriso.log
      ;;
    mkisofs)
      rm -rf tree
      mkdir tree
      xorriso -osirrox on -indev base.iso -extract / tree > xorriso-extract.log 2>&1
      chmod -R u+w tree
      cp grub.test.cfg tree/boot/grub/grub.cfg
      if [ -n "$sq" ]; then cp "$sq" tree/casper/filesystem.squashfs; fi
      # Opcoes copiadas do relatorio El Torito da ISO original (estaveis: a base e fixada por SHA-256).
      local rc=0
      xorriso -as mkisofs -r -iso-level 3 -V 'Kubuntu 26.04.1 LTS amd64' -o "$out" \
        --grub2-mbr --interval:local_fs:0s-15s:zero_mbrpt,zero_gpt:base.iso \
        --protective-msdos-label -partition_cyl_align off -partition_offset 16 --mbr-force-bootable \
        -append_partition 2 28732ac11ff8d211ba4b00a0c93ec93b --interval:local_fs:9897224d-9907519d::base.iso \
        -appended_part_as_gpt -iso_mbr_part_type a2a0d0ebe5b9334487c068b6b72699c7 \
        -c '/boot.catalog' -b '/boot/grub/i386-pc/eltorito.img' -no-emul-boot -boot-load-size 4 \
        -boot-info-table --grub2-boot-info \
        -eltorito-alt-boot -e '--interval:appended_partition_2:::' -no-emul-boot \
        tree > xorriso.log 2>&1 || rc=$?
      echo "xorriso (mkisofs) saiu com codigo $rc. Saida (ultimas 40 linhas):"
      tail -n 40 xorriso.log
      rm -rf tree
      ;;
    *) echo "METHOD invalido: ${METHOD}" >&2; exit 2 ;;
  esac
  if [ ! -s "$out" ]; then echo "ISO de saida nao foi criada" >&2; exit 1; fi
  stat -c '%n %s' "$out" | awk '{printf "%s %.2f GiB\n", $1, $2/1073741824}'
}

cmd_inspect() {
  free_space
  install_deps
  runner_facts
  fetch_base
  cd "$WORK"

  log "Layout de boot da ISO (El Torito)"
  xorriso -indev base.iso -report_el_torito as_mkisofs 2>&1 | tail -n 40
  log "Area do sistema (MBR/GPT)"
  xorriso -indev base.iso -report_system_area as_mkisofs 2>&1 | tail -n 20

  log "Extraindo arquivos de configuracao e o squashfs"
  xorriso -osirrox on -indev base.iso \
    -extract /.disk/info info.txt \
    -extract /boot/grub/grub.cfg grub.cfg \
    -extract /casper/filesystem.squashfs fs.squashfs 2>&1 | tail -n 3

  log "Os 30 maiores pacotes (Installed-Size em KiB)"
  unsquashfs -cat fs.squashfs var/lib/dpkg/status > dpkg-status.txt
  awk '/^Package:/{p=$2} /^Installed-Size:/{print $2, p}' dpkg-status.txt | sort -rn | sed -n '1,30p'
  echo "soma de Installed-Size: $(awk '/^Installed-Size:/{s+=$2} END{printf "%.0f MiB", s/1024}' dpkg-status.txt)"
  stat -c '%n %s' base.iso fs.squashfs | awk '{printf "%s %.2f GiB\n", $1, $2/1073741824}'
}

cmd_baseline() {
  free_space
  install_deps
  runner_facts
  fetch_base
  extract_grub_cfg
  cd "$WORK"
  make_test_grub_cfg

  log "Criando ISO de teste (original com grub.cfg ajustado)"
  build_iso baseline.iso
  summary "### Baseline (ISO oficial do Kubuntu com grub.cfg de teste), metodo ${METHOD:-keep}"
  local rc=0
  for mode in bios uefi uefi-sb; do
    "$HERE/boot-test.sh" "$WORK/baseline.iso" "$mode" 900 || rc=1
  done
  exit "$rc"
}

# Executado DENTRO do chroot do rootfs. Mantido como funcao para o shellcheck analisar.
chroot_customize() {
  export DEBIAN_FRONTEND=noninteractive
  echo "pacotes antes: $(dpkg-query -W | wc -l)"

  apt-get update -qq
  apt-get purge -y 'libreoffice*' snapd
  apt-get autoremove -y --purge
  apt-get install -y --no-install-recommends htop jq fonts-inter

  # Marca visivel do spike e identidade do sistema (apenas PRETTY_NAME, o ID continua compativel).
  sed -i 's/^PRETTY_NAME=.*/PRETTY_NAME="DanOS (spike)"/' /etc/os-release
  printf '#!/bin/sh\necho "DanOS spike: remaster ok"\n' > /usr/bin/danos-spike
  chmod 0755 /usr/bin/danos-spike
  # Marcador de boot: prova, no log serial, que o rootfs remasterizado foi o que iniciou.
  printf '[Unit]\nDescription=Marcador do spike\nAfter=multi-user.target\n[Service]\nType=oneshot\nExecStart=/bin/sh -c "echo DANOS-SPIKE-MARKER > /dev/ttyS0"\n[Install]\nWantedBy=graphical.target\n' \
    > /etc/systemd/system/danos-spike-marker.service
  systemctl enable danos-spike-marker.service

  apt-get clean
  echo "pacotes depois: $(dpkg-query -W | wc -l)"
  dpkg-query -W -f='${Package} ${Version}\n' > /tmp/manifest.txt
}

mount_chroot() {
  local r="$1"
  sudo mount --bind /dev "$r/dev"
  sudo mount --bind /dev/pts "$r/dev/pts"
  sudo mount -t proc proc "$r/proc"
  sudo mount -t sysfs sys "$r/sys"
  sudo mount -t tmpfs tmpfs "$r/run"
}

umount_chroot() {
  local r="$1"
  for m in run sys proc dev/pts dev; do
    sudo umount -lf "$r/$m" 2>/dev/null || true
  done
}

cmd_remaster() {
  free_space
  install_deps
  runner_facts
  fetch_base
  extract_grub_cfg
  cd "$WORK"
  make_test_grub_cfg

  local t0 t1
  log "Extraindo o squashfs original"
  xorriso -osirrox on -indev base.iso -extract /casper/filesystem.squashfs fs.squashfs 2>&1 | tail -n 2
  t0=$(date +%s)
  sudo rm -rf rootfs
  sudo unsquashfs -no-progress -d rootfs fs.squashfs > /dev/null
  t1=$(date +%s)
  echo "unsquashfs: $((t1 - t0)) s"
  sudo du -sh rootfs | tail -n 1

  log "Personalizando no chroot"
  trap 'umount_chroot "$WORK/rootfs"' EXIT
  # /etc/resolv.conf no rootfs costuma ser um link simbolico absoluto. Move (preserva o link)
  # e restaura no fim, para a ISO nao levar o resolvedor do runner.
  if [ -e rootfs/etc/resolv.conf ] || [ -L rootfs/etc/resolv.conf ]; then
    sudo mv rootfs/etc/resolv.conf rootfs/etc/resolv.conf.spike-bak
  fi
  sudo cp /etc/resolv.conf rootfs/etc/resolv.conf
  printf '#!/bin/sh\nexit 101\n' | sudo tee rootfs/usr/sbin/policy-rc.d > /dev/null
  sudo chmod 0755 rootfs/usr/sbin/policy-rc.d
  mount_chroot "$WORK/rootfs"

  # Executa a funcao chroot_customize dentro do chroot.
  local fn
  fn="$(declare -f chroot_customize)"
  t0=$(date +%s)
  sudo chroot rootfs /bin/bash -c "$fn; chroot_customize"
  t1=$(date +%s)
  echo "personalizacao: $((t1 - t0)) s"

  umount_chroot "$WORK/rootfs"
  trap - EXIT
  sudo rm -f rootfs/usr/sbin/policy-rc.d
  sudo rm -f rootfs/etc/resolv.conf
  if [ -e rootfs/etc/resolv.conf.spike-bak ] || [ -L rootfs/etc/resolv.conf.spike-bak ]; then
    sudo mv rootfs/etc/resolv.conf.spike-bak rootfs/etc/resolv.conf
  fi
  sudo cp rootfs/tmp/manifest.txt "$WORK/manifest.txt"
  sudo rm -rf rootfs/tmp/* rootfs/var/cache/apt/archives/*.deb || true

  log "Recomprimindo o squashfs (xz, bloco 128 KiB, igual ao original)"
  t0=$(date +%s)
  sudo rm -f new.squashfs
  sudo mksquashfs rootfs new.squashfs -comp xz -b 131072 -noappend -no-progress > /dev/null
  t1=$(date +%s)
  echo "mksquashfs: $((t1 - t0)) s"
  sudo chown "$(id -u):$(id -g)" new.squashfs

  log "Montando a nova ISO"
  t0=$(date +%s)
  build_iso remaster.iso new.squashfs
  t1=$(date +%s)
  echo "montagem da ISO: $((t1 - t0)) s"

  log "Tamanhos"
  stat -c '%n %s' base.iso remaster.iso fs.squashfs new.squashfs | awk '{printf "%-16s %.2f GiB\n", $1, $2/1073741824}'
  summary "### Remaster"
  summary "- ISO original: $(stat -c %s base.iso | awk '{printf "%.2f GiB", $1/1073741824}')"
  summary "- ISO remasterizada: $(stat -c %s remaster.iso | awk '{printf "%.2f GiB", $1/1073741824}')"
  summary "- squashfs: $(stat -c %s fs.squashfs | awk '{printf "%.2f", $1/1073741824}') GiB para $(stat -c %s new.squashfs | awk '{printf "%.2f", $1/1073741824}') GiB"

  local rc=0
  for mode in bios uefi uefi-sb; do
    MARKER=DANOS-SPIKE-MARKER "$HERE/boot-test.sh" "$WORK/remaster.iso" "$mode" 900 || rc=1
  done
  exit "$rc"
}

main() {
  case "${1:-}" in
    inspect) cmd_inspect ;;
    baseline) cmd_baseline ;;
    remaster) cmd_remaster ;;
    *) echo "Estagio invalido: '${1:-}'. Use: inspect, baseline ou remaster" >&2; exit 2 ;;
  esac
}

main "$@"
