#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Gera os pacotes .deb de packages/<nome>/debian (#19). Cada pacote e copiado para uma pasta
# temporaria e construido com `dpkg-buildpackage -us -uc -b`, para a arvore do repositorio nao
# receber arquivos de build. Os .deb ficam em DANOS_DEBS_DIR (padrao .build/debs).
# Uso: scripts/build-debs.sh [pacote...]   (sem argumentos: todos os que tem debian/)
# Precisa de build-essential, debhelper e dpkg-dev (sudo apt-get install build-essential debhelper dpkg-dev).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${DANOS_DEBS_DIR:-$ROOT/.build/debs}"

command -v dpkg-buildpackage > /dev/null 2>&1 || {
  echo "build-debs: faltam dpkg-dev e debhelper (sudo apt-get install build-essential dpkg-dev debhelper)" >&2
  exit 1
}

if [ "$#" -gt 0 ]; then
  pacotes=("$@")
else
  pacotes=()
  for d in "$ROOT"/packages/*/debian; do
    [ -d "$d" ] && pacotes+=("$(basename "$(dirname "$d")")")
  done
fi
[ "${#pacotes[@]}" -gt 0 ] || { echo "build-debs: nenhum pacote com debian/ em packages/" >&2; exit 1; }

mkdir -p "$OUT"
rm -f "$OUT"/*.deb
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

for nome in "${pacotes[@]}"; do
  src="$ROOT/packages/$nome"
  [ -d "$src/debian" ] || { echo "build-debs: packages/$nome/debian nao existe" >&2; exit 1; }
  echo "==== $nome ===="
  mkdir -p "$tmp/$nome"
  cp -a "$src" "$tmp/$nome/$nome"
  # O modo de execucao do rules pode se perder em checkouts sem permissao de arquivo.
  chmod +x "$tmp/$nome/$nome/debian/rules"
  (cd "$tmp/$nome/$nome" && dpkg-buildpackage -us -uc -b)
  cp "$tmp/$nome"/*.deb "$OUT/"
done

ls -l "$OUT"/*.deb
