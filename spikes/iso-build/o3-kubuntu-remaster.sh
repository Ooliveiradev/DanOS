#!/usr/bin/env bash
# Opcao O3 do spike: remasterizar a ISO oficial do Kubuntu.
# Uso: o3-kubuntu-remaster.sh <estagio>
#   inspect   baixa, confere o hash e imprime o layout da ISO (sem modificar nada)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HERE/common.sh"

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

  log "Arquivos de /casper e /EFI na ISO"
  xorriso -indev base.iso -lsl /casper /EFI/boot 2>&1 | grep -v '^xorriso' | head -n 30

  log "Extraindo arquivos de configuracao e o squashfs"
  xorriso -osirrox on -indev base.iso \
    -extract /.disk/info info.txt \
    -extract /boot/grub/grub.cfg grub.cfg \
    -extract /boot/grub/loopback.cfg loopback.cfg \
    -extract /casper/filesystem.squashfs fs.squashfs 2>&1 | tail -n 3
  ls -l fs.squashfs

  log ".disk/info"; cat info.txt
  log "boot/grub/grub.cfg"; cat grub.cfg
  log "boot/grub/loopback.cfg"; cat loopback.cfg

  log "Superbloco do squashfs (compressao, bloco)"
  unsquashfs -s fs.squashfs | head -n 25

  log "os-release dentro do squashfs"
  unsquashfs -cat fs.squashfs etc/os-release || true

  log "Fontes do apt dentro do squashfs"
  unsquashfs -cat fs.squashfs etc/apt/sources.list.d/ubuntu.sources 2>/dev/null || true
  unsquashfs -cat fs.squashfs etc/apt/sources.list 2>/dev/null || true

  log "Pacotes no dpkg (status)"
  unsquashfs -cat fs.squashfs var/lib/dpkg/status > dpkg-status.txt
  echo "pacotes instalados: $(grep -c '^Package:' dpkg-status.txt)"
  echo "Pacotes de interesse presentes:"
  grep -E '^Package: (snapd|libreoffice-core|firefox|calamares|casper|thunderbird|plasma-desktop|shim-signed|grub-efi-amd64-signed|ubuntu-drivers-common|plasma-welcome|discover|plasma-discover|kubuntu-desktop|kubuntu-settings-desktop|calamares-settings-kubuntu)$' dpkg-status.txt || true

  log "Os 30 maiores pacotes (Installed-Size em KiB)"
  awk '/^Package:/{p=$2} /^Installed-Size:/{print $2, p}' dpkg-status.txt | sort -rn | head -n 30
  echo "soma de Installed-Size: $(awk '/^Installed-Size:/{s+=$2} END{printf "%.0f MiB", s/1024}' dpkg-status.txt)"

  log "Tamanhos: ISO e squashfs"
  stat -c '%n %s' base.iso fs.squashfs | awk '{printf "%s %.2f GiB\n", $1, $2/1073741824}'
}

main() {
  case "${1:-}" in
    inspect) cmd_inspect ;;
    *) echo "Estagio invalido: '${1:-}'. Use: inspect" >&2; exit 2 ;;
  esac
}

main "$@"
