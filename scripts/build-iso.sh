#!/usr/bin/env bash
# Gera a ISO do DanOS dentro de um contêiner Ubuntu (RF01). Requer Docker ou Podman.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman)"
BASE_IMAGE="ubuntu:24.04"   # fixada (RNF05)

mkdir -p "$ROOT/.build"
"$ENGINE" run --rm --privileged \
  -v "$ROOT/iso:/src:ro" -v "$ROOT/.build:/out" \
  "$BASE_IMAGE" bash -euxc '
    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y live-build debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools syslinux syslinux-common isolinux
    rm -rf /work && mkdir /work && cp -a /src/. /work/ && cd /work
    chmod +x auto/config config/includes.chroot/usr/bin/danos-appearance config/hooks/normal/*.hook.chroot
    lb config
    lb build
    cp -v /work/*.iso /out/
  '
echo ">> ISO em $ROOT/.build/"
