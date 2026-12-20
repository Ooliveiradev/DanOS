#!/usr/bin/env bash
# Confere as listas de pacotes da ISO contra o indice do Ubuntu da base (RF01, RNF05).
# Falha se algum pacote de iso/config/package-lists/*.list.chroot nao existir no
# arquivo da base (iso/base.conf) ou estiver na lista de pacotes proibidos.
#
# Uso: scripts/check-packages.sh
# Variaveis opcionais:
#   DANOS_INDEX_DIR  diretorio com arquivos `Packages` em texto puro. Quando definido,
#                    nada e baixado (usado nos testes).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LISTS_DIR="${DANOS_LISTS_DIR:-$ROOT/iso/config/package-lists}"
# shellcheck source=/dev/null
. "${DANOS_BASE_CONF:-$ROOT/iso/base.conf}"

# Pacotes que existem no arquivo, mas nao servem (nome=motivo). Nao dependem do indice.
declare -A PROIBIDOS=(
  [firefox]="o do Ubuntu instala o Snap (RF32). O Firefox vem do repositorio da Mozilla (hook 0105-firefox-mozilla, #22)"
  [snapd]="Snap e proibido (RF32)"
  [discover]="e outro pacote (deteccao de hardware). O Discover do KDE e plasma-discover"
  [calamares-settings-ubuntu]="nao existe na base. Use a configuracao propria do Calamares (#45, #46)"
  [calamares-settings-kubuntu]="traz a marca Kubuntu e licenca GPL-3+ (ADR 0002)"
)

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Indice: so os nomes dos pacotes (campo Package), um por linha.
if [ -n "${DANOS_INDEX_DIR:-}" ]; then
  echo ">> Usando indice local em $DANOS_INDEX_DIR"
  cat "$DANOS_INDEX_DIR"/* | awk '/^Package: /{print $2}' > "$tmp/indice.txt"
else
  echo ">> Baixando o indice de $UBUNTU_CODENAME ($UBUNTU_MIRROR)"
  : > "$tmp/indice.txt"
  for pocket in "$UBUNTU_CODENAME" "$UBUNTU_CODENAME-updates"; do
    for comp in main restricted universe multiverse; do
      url="$UBUNTU_MIRROR/dists/$pocket/$comp/binary-amd64/Packages.gz"
      curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors "$url" | gzip -dc \
        | awk '/^Package: /{print $2}' >> "$tmp/indice.txt" \
        || { echo "ERRO: nao foi possivel baixar $url" >&2; exit 2; }
    done
  done
fi
sort -u -o "$tmp/indice.txt" "$tmp/indice.txt"
if [ ! -s "$tmp/indice.txt" ]; then
  echo "ERRO: indice de pacotes vazio." >&2
  exit 2
fi
echo ">> $(wc -l < "$tmp/indice.txt") pacotes no indice"

shopt -s nullglob
listas=("$LISTS_DIR"/*.list.chroot)
if [ "${#listas[@]}" -eq 0 ]; then
  echo "ERRO: nenhuma lista *.list.chroot em $LISTS_DIR" >&2
  exit 2
fi

falhas=0
total=0
for lista in "${listas[@]}"; do
  nome="$(basename "$lista")"
  while IFS= read -r linha || [ -n "$linha" ]; do
    pacote="${linha%%#*}"
    pacote="$(echo "$pacote" | tr -d '[:space:]')"
    [ -n "$pacote" ] || continue
    total=$((total + 1))
    if [ -n "${PROIBIDOS[$pacote]+x}" ]; then
      echo "PROIBIDO: $pacote em $nome: ${PROIBIDOS[$pacote]}"
      falhas=$((falhas + 1))
    elif ! grep -qxF -- "$pacote" "$tmp/indice.txt"; then
      echo "AUSENTE: $pacote em $nome nao existe em $UBUNTU_CODENAME"
      falhas=$((falhas + 1))
    fi
  done < "$lista"
done

if [ "$falhas" -gt 0 ]; then
  echo "ERRO: $falhas problema(s) em $total pacote(s) das listas." >&2
  exit 1
fi
echo "OK: $total pacote(s) das listas existem em $UBUNTU_CODENAME."
