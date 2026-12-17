#!/usr/bin/env bash
# Gera a ISO do DanOS dentro de um contêiner Ubuntu (RF01). Requer Docker ou Podman.
#
# Variáveis opcionais:
#   DANOS_CACHE_DIR  diretório de cache persistente (pacotes .deb e bootstrap).
#                    Sem ele, tudo é baixado a cada execução.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$(command -v docker || command -v podman)"
BASE_IMAGE="ubuntu:24.04"   # fixada (RNF05)

mkdir -p "$ROOT/.build"
cache_args=()
if [ -n "${DANOS_CACHE_DIR:-}" ]; then
  mkdir -p "$DANOS_CACHE_DIR/apt" "$DANOS_CACHE_DIR/packages" "$DANOS_CACHE_DIR/bootstrap"
  DANOS_CACHE_DIR="$(cd "$DANOS_CACHE_DIR" && pwd)"
  cache_args=(
    -v "$DANOS_CACHE_DIR/apt:/var/cache/apt/archives"
    -v "$DANOS_CACHE_DIR/packages:/cache/packages"
    -v "$DANOS_CACHE_DIR/bootstrap:/cache/bootstrap"
  )
  echo ">> Cache em $DANOS_CACHE_DIR"
fi

# $d e $(stat ...) expandem dentro do contêiner, de propósito.
# shellcheck disable=SC2016
"$ENGINE" run --rm --privileged \
  -v "$ROOT/iso:/src:ro" -v "$ROOT/.build:/out" \
  "${cache_args[@]}" \
  "$BASE_IMAGE" bash -euxc '
    export DEBIAN_FRONTEND=noninteractive
    # A imagem apaga os .deb após cada instalação; manter para o cache funcionar.
    rm -f /etc/apt/apt.conf.d/docker-clean
    apt-get update
    apt-get install -y live-build debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools syslinux syslinux-common isolinux
    rm -rf /work && mkdir /work && cp -a /src/. /work/ && cd /work
    chmod +x auto/config config/includes.chroot/usr/bin/danos-appearance config/hooks/normal/*.hook.chroot
    if [ -d /cache ]; then
      mkdir -p /work/cache
      ln -s /cache/packages /work/cache/packages.chroot
      ln -s /cache/bootstrap /work/cache/bootstrap
    fi
    lb config
    lb build
    cp -v /work/*.iso /out/
    # Arquivos criados como root não podem ficar no workspace do usuário.
    # Devolve a posse ao dono do diretório montado (o usuário do host no Docker
    # rootful; root no Podman/Docker rootless, onde root do contêiner já é o usuário).
    chown -R "$(stat -c %u:%g /out)" /out
    if [ -d /cache ]; then
      for d in /cache/packages /cache/bootstrap /var/cache/apt/archives; do
        chown -R "$(stat -c %u:%g "$d")" "$d"
      done
    fi
  '
echo ">> ISO em $ROOT/.build/"
