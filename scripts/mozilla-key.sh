#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Baixa a chave de assinatura do repositorio APT da Mozilla e SO a aceita se a impressao digital
# for a publicada pela Mozilla (RF31, RF32, #22). Roda no host do build (scripts/build-iso.sh), nao no chroot.
#
# Uso: scripts/mozilla-key.sh <destino>      (ex.: rootfs/etc/apt/keyrings/packages.mozilla.org.asc)
#
# A impressao digital abaixo e a da pagina oficial "Install Firefox on Linux"
# (https://support.mozilla.org/kb/install-firefox-linux), conferida em 2026-12-20 contra a chave de
# https://packages.mozilla.org/apt/repo-signing-key.gpg (gpg --show-keys). Se a Mozilla trocar a chave, a build
# FALHA aqui, de proposito: confira a nova impressao digital na pagina da Mozilla antes de atualizar este valor.
#
# Variaveis (so para os testes, tests/iso/mozilla-key.bats):
#   DANOS_MOZILLA_KEY_URL  URL da chave (padrao: a da Mozilla; aceita file://)
#   DANOS_MOZILLA_FPR      impressao digital esperada (padrao: a da Mozilla)
#   DANOS_MOZILLA_RETRY    tentativas extras do download (padrao: 5)
set -euo pipefail

MOZILLA_KEY_URL="${DANOS_MOZILLA_KEY_URL:-https://packages.mozilla.org/apt/repo-signing-key.gpg}"
MOZILLA_FPR="${DANOS_MOZILLA_FPR:-35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3}"

DESTINO="${1:-}"
if [ -z "$DESTINO" ]; then
  echo "uso: mozilla-key.sh <destino>" >&2
  exit 2
fi
for cmd in curl gpg; do
  command -v "$cmd" > /dev/null 2>&1 || { echo "ERRO: falta o comando $cmd (apt-get install curl gnupg)" >&2; exit 2; }
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GNUPGHOME="$tmp/gnupg"
mkdir "$GNUPGHOME"
chmod 0700 "$GNUPGHOME"

curl -fsSL --retry "${DANOS_MOZILLA_RETRY:-5}" --retry-delay 5 --retry-all-errors -o "$tmp/chave.asc" "$MOZILLA_KEY_URL" \
  || { echo "ERRO: nao foi possivel baixar a chave da Mozilla em $MOZILLA_KEY_URL (a URL mudou?)" >&2; exit 1; }

# --show-keys so le o arquivo, nao importa nada. Lista: uma linha "pub" por chave primaria, e a primeira "fpr"
# depois de cada uma e a impressao digital dela. O arquivo precisa ter UMA chave primaria, e ela e a esperada.
if ! saida="$(gpg --batch --show-keys --with-colons --fingerprint "$tmp/chave.asc" 2> /dev/null)"; then
  echo "ERRO: o arquivo baixado de $MOZILLA_KEY_URL nao e uma chave OpenPGP valida" >&2
  exit 1
fi
publicas="$(printf '%s\n' "$saida" | grep -c '^pub:' || true)"
if [ "$publicas" -ne 1 ]; then
  echo "ERRO: a chave baixada tem $publicas chaves primarias; esperava 1" >&2
  exit 1
fi
obtida="$(printf '%s\n' "$saida" | awk -F: '/^fpr:/ {print $10; exit}')"
if [ "$obtida" != "$MOZILLA_FPR" ]; then
  echo "ERRO: impressao digital da chave da Mozilla NAO confere." >&2
  echo "  esperada: $MOZILLA_FPR" >&2
  echo "  recebida: $obtida" >&2
  exit 1
fi

install -D -m 0644 "$tmp/chave.asc" "$DESTINO"
echo "chave da Mozilla aceita (impressao digital $obtida) em $DESTINO"
