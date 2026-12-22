#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# SBOM (SPDX 2.3, JSON) e relatorio de licencas da ISO final (#67, RNF08). Roda no runner do CI, depois do build:
# extrai do squashfs da propria ISO so o banco do dpkg e os arquivos copyright (nada entra na ISO) e chama
# scripts/gen-sbom.py. Falha se o SBOM nao for gerado, estiver vazio ou nao listar todos os pacotes do dpkg.
#
# Uso: scripts/sbom-iso.sh <ISO> <versao> <diretorio-de-saida>
# Gera <saida>/danos-<versao>-sbom.spdx.json e <saida>/danos-<versao>-licencas.md.
# Variaveis opcionais: DANOS_WORK_DIR (onde extrair; padrao o temporario do sistema), DANOS_SBOM_REPO (padrao a raiz do repo).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-}"
VERSAO="${2:-}"
SAIDA="${3:-}"
if [ -z "$ISO" ] || [ -z "$VERSAO" ] || [ -z "$SAIDA" ]; then
  echo "uso: sbom-iso.sh <ISO> <versao> <diretorio-de-saida>" >&2
  exit 2
fi
[ -f "$ISO" ] || { echo "ERRO: ISO nao encontrada: $ISO" >&2; exit 2; }
for cmd in xorriso unsquashfs python3 dpkg-query sha256sum; do
  command -v "$cmd" > /dev/null || { echo "ERRO: falta a ferramenta $cmd (apt-get install xorriso squashfs-tools python3 dpkg)" >&2; exit 2; }
done

mkdir -p "$SAIDA"
TMP="$(mktemp -d "${DANOS_WORK_DIR:-${TMPDIR:-/tmp}}/sbom.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

echo "Extraindo o squashfs da ISO..."
xorriso -osirrox on -indev "$ISO" -extract /casper/filesystem.squashfs "$TMP/fs.squashfs" > /dev/null 2>&1 \
  || { echo "ERRO: nao achei /casper/filesystem.squashfs na ISO" >&2; exit 1; }
# So o que o SBOM precisa: banco do dpkg, copyright (e os links entre pacotes em usr/share/doc) e o os-release.
unsquashfs -no-progress -d "$TMP/rootfs" "$TMP/fs.squashfs" var/lib/dpkg usr/share/doc usr/lib/os-release etc/os-release > /dev/null \
  || { echo "ERRO: falha ao extrair o dpkg e os copyright do squashfs" >&2; exit 1; }
rm -f "$TMP/fs.squashfs"

SBOM="$SAIDA/danos-$VERSAO-sbom.spdx.json"
LICENCAS="$SAIDA/danos-$VERSAO-licencas.md"
python3 "$ROOT/scripts/gen-sbom.py" gerar --rootfs "$TMP/rootfs" --iso "$ISO" --versao "$VERSAO" \
  --repo "${DANOS_SBOM_REPO:-$ROOT}" --saida-sbom "$SBOM" --saida-licencas "$LICENCAS"

# Conferencia independente: a contagem do proprio dpkg e o SHA-256 do arquivo .sha256 da ISO (quando existir).
# shellcheck disable=SC2016  # ${db:Status-Abbrev} e campo do dpkg-query.
ESPERADO="$(dpkg-query --admindir="$TMP/rootfs/var/lib/dpkg" -W -f='${db:Status-Abbrev}\n' | grep -c '^ii' || true)"
args=(--esperado-pacotes "$ESPERADO")
if [ -f "$ISO.sha256" ]; then args+=(--sha256 "$(cut -d' ' -f1 "$ISO.sha256")"); fi
python3 "$ROOT/scripts/gen-sbom.py" verificar "$SBOM" "${args[@]}"
