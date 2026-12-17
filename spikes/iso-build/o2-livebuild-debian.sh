#!/usr/bin/env bash
# Opcao O2 do spike: live-build moderno do Debian, gerando uma ISO a partir do arquivo do Ubuntu 26.04.
# Roda o live-build dentro de um conteiner debian:trixie (privilegiado, como o live-build exige)
# e testa a ISO gerada com o mesmo boot-test.sh da opcao O3.
# Uso: o2-livebuild-debian.sh build
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HERE/common.sh"

summary() { if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "$*" >> "$GITHUB_STEP_SUMMARY"; fi; }

# Executado DENTRO do conteiner Debian, via `declare -f` (chamada indireta).
# shellcheck disable=SC2317,SC2329
inside_container() {
  set -euxo pipefail
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq --no-install-recommends \
    live-build debootstrap ubuntu-keyring xorriso squashfs-tools mtools dosfstools \
    grub-efi-amd64-bin grub-pc-bin cpio ca-certificates
  dpkg-query -W live-build debootstrap ubuntu-keyring

  # debootstrap do Debian pode nao conhecer o codinome mais novo do Ubuntu.
  if [ ! -e /usr/share/debootstrap/scripts/resolute ]; then
    ln -s gutsy /usr/share/debootstrap/scripts/resolute
    echo "debootstrap: criado o script resolute -> gutsy"
  fi

  mkdir -p /build && cd /build
  lb config \
    --mode ubuntu \
    --distribution resolute \
    --architectures amd64 \
    --archive-areas "main restricted universe" \
    --mirror-bootstrap http://archive.ubuntu.com/ubuntu/ \
    --mirror-chroot http://archive.ubuntu.com/ubuntu/ \
    --mirror-binary http://archive.ubuntu.com/ubuntu/ \
    --mirror-chroot-security http://security.ubuntu.com/ubuntu/ \
    --mirror-binary-security http://security.ubuntu.com/ubuntu/ \
    --parent-mirror-bootstrap http://archive.ubuntu.com/ubuntu/ \
    --parent-mirror-chroot http://archive.ubuntu.com/ubuntu/ \
    --parent-mirror-chroot-security http://security.ubuntu.com/ubuntu/ \
    --parent-mirror-binary http://archive.ubuntu.com/ubuntu/ \
    --parent-mirror-binary-security http://security.ubuntu.com/ubuntu/ \
    --keyring-packages ubuntu-keyring \
    --linux-flavours generic \
    --linux-packages linux-image \
    --initsystem systemd \
    --binary-images iso-hybrid \
    --bootloaders "grub-efi grub-pc" \
    --uefi-secure-boot enable \
    --apt-recommends false \
    --security true \
    --updates true \
    --iso-volume "DanOS O2" \
    --bootappend-live "boot=live components console=tty0 console=ttyS0,115200n8 systemd.show_status=1"

  # Conjunto minimo para comparar com a O3: live-boot, desktop Plasma e a cadeia assinada.
  mkdir -p config/package-lists
  printf '%s\n' live-boot live-config live-config-systemd systemd-sysv \
    kde-plasma-desktop sddm shim-signed grub-efi-amd64-signed \
    > config/package-lists/danos.list.chroot

  if ! lb build > lb-build.log 2>&1; then
    tail -n 80 lb-build.log
    echo '--- sources.list gerado:'
    cat chroot/etc/apt/sources.list 2>/dev/null || true
    cat config/archives/* 2>/dev/null || true
    exit 1
  fi
  tail -n 60 lb-build.log
  ls -l /build/*.iso
  cp /build/*.iso /out/o2.iso
}

cmd_build() {
  free_space
  install_deps
  runner_facts
  sudo apt-get install -y -qq --no-install-recommends docker.io > /dev/null 2>&1 || true
  docker --version

  local fn t0 t1 rc=0
  fn="$(declare -f inside_container)"
  t0=$(date +%s)
  docker run --rm --privileged -v "$WORK:/out" debian:trixie \
    bash -c "$fn; inside_container" > "$WORK/o2-build.log" 2>&1 || rc=$?
  t1=$(date +%s)
  echo "build O2: $((t1 - t0)) s, codigo $rc"
  log "Log do build (ultimas 120 linhas)"
  tail -n 120 "$WORK/o2-build.log"
  summary "### O2 (live-build do Debian gerando Ubuntu 26.04)"
  summary "- build: $((t1 - t0)) s, codigo $rc"
  if [ "$rc" -ne 0 ] || [ ! -s "$WORK/o2.iso" ]; then
    echo "O2: build falhou" >&2
    exit 1
  fi
  stat -c '%n %s' "$WORK/o2.iso" | awk '{printf "%s %.2f GiB\n", $1, $2/1073741824}'
  summary "- ISO: $(stat -c %s "$WORK/o2.iso" | awk '{printf "%.2f GiB", $1/1073741824}')"

  rc=0
  for mode in bios uefi uefi-sb; do
    "$HERE/boot-test.sh" "$WORK/o2.iso" "$mode" 900 || rc=1
  done
  exit "$rc"
}

case "${1:-}" in
  build) cmd_build ;;
  *) echo "Estagio invalido: '${1:-}'. Use: build" >&2; exit 2 ;;
esac
