#!/usr/bin/env bash
# Funcoes comuns do spike da ferramenta de build da ISO (issue de decisao da ferramenta).
# Este arquivo e carregado com "source" pelos outros scripts do spike.
set -euo pipefail

WORK="${WORK:-/mnt/spike}"
BASE_URL="https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/kubuntu-26.04.1-desktop-amd64.iso"
# Hash publicado em SHA256SUMS na mesma pasta (conferido durante a especificacao).
BASE_SHA256="831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8"
export WORK BASE_URL BASE_SHA256

log() { printf '\n==== %s ====\n' "$*"; }

# Libera espaco no runner removendo ferramentas pre-instaladas que nao usamos.
free_space() {
  log "Espaco em disco antes"
  df -h / /mnt
  sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /opt/hostedtoolcache/CodeQL || true
  log "Espaco em disco depois"
  df -h / /mnt
  sudo mkdir -p "$WORK"
  sudo chown "$(id -u):$(id -g)" "$WORK"
}

install_deps() {
  log "Dependencias"
  sudo apt-get update -qq
  sudo apt-get install -y -qq --no-install-recommends \
    xorriso squashfs-tools qemu-system-x86 ovmf mtools curl ca-certificates
}

runner_facts() {
  log "Fatos do runner"
  echo "nproc: $(nproc)"
  free -g | head -n 2
  if [ -e /dev/kvm ]; then echo "/dev/kvm: presente"; ls -l /dev/kvm; else echo "/dev/kvm: AUSENTE (TCG, lento)"; fi
  qemu-system-x86_64 --version | head -n 1
  ls /usr/share/OVMF 2>/dev/null || echo "sem /usr/share/OVMF"
}

# Baixa a ISO base e confere o hash. Falha se nao bater.
fetch_base() {
  cd "$WORK"
  if [ ! -f base.iso ]; then
    log "Baixando a ISO base"
    local t0
    t0=$(date +%s)
    curl -fL --retry 5 --retry-delay 10 --retry-all-errors -o base.iso "$BASE_URL"
    echo "download: $(( $(date +%s) - t0 )) s"
  fi
  log "Conferindo SHA-256"
  echo "$BASE_SHA256  base.iso" | sha256sum -c -
  ls -l base.iso
}
