#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Confere a documentacao de um pacote .deb ja instalado ou extraido (R13-2): copyright em DEP-5,
# changelog.Debian.gz com a entrada da versao e, se pedido, a pagina de manual em man1. Roda
# nos conteineres limpos do CI (scripts/build-settings.sh e scripts/build-kcm.sh).
# Uso: scripts/check-package-docs.sh <raiz> <pacote> [<executavel-com-manual>]
#   <raiz>  "/" para um pacote instalado, ou a pasta de um `dpkg-deb -x`.
set -euo pipefail

ROOT="${1:?uso: check-package-docs.sh <raiz> <pacote> [<executavel-com-manual>]}"
PACKAGE="${2:?uso: check-package-docs.sh <raiz> <pacote> [<executavel-com-manual>]}"
MAN_EXE="${3:-}"

DOC="${ROOT%/}/usr/share/doc/${PACKAGE}"

fail() {
  echo "check-package-docs: ${PACKAGE}: $*" >&2
  exit 1
}

# O cabecalho do gzip (bytes 5 a 8) guarda a data do arquivo; -n a deixa em zero.
gzip_header_clean() {
  [ "$(head -c 8 "$1" | tail -c 4 | od -An -tx1 | tr -d ' \n')" = "00000000" ]
}

# Copyright: formato DEP-5 e as licencas do REUSE.toml.
copyright="${DOC}/copyright"
[ -f "$copyright" ] || fail "falta ${copyright}"
first_line="$(head -n 1 "$copyright")"
grep -q '^Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/$' <<<"$first_line" ||
  fail "o copyright nao esta no formato DEP-5"
grep -q '^Files: \*$' "$copyright" || fail "o copyright nao tem o paragrafo Files: *"
grep -q '^Copyright: 2026 DanOS contributors$' "$copyright" || fail "o copyright nao cita os autores"
grep -q '^License: Expat$' "$copyright" || fail "o copyright nao declara a licenca MIT (Expat)"
grep -q 'Permission is hereby granted' "$copyright" || fail "o copyright nao traz o texto da licenca"

# Changelog Debian: o nome certo, comprimido sem data, e a entrada da versao do pacote.
changelog="${DOC}/changelog.Debian.gz"
[ -f "$changelog" ] || fail "falta ${changelog}"
[ ! -e "${DOC}/changelog.gz" ] || fail "changelog.gz no lugar de changelog.Debian.gz"
gzip_header_clean "$changelog" || fail "o changelog.Debian.gz tem data no cabecalho do gzip (use gzip -n)"
changelog_text="$(zcat "$changelog")"
first="$(head -n 1 <<<"$changelog_text")"
grep -Eq "^${PACKAGE} \([0-9][^ ()]*-[0-9]+\) unstable; urgency=low$" <<<"$first" ||
  fail "primeira linha do changelog inesperada: ${first}"
grep -Eq '^ -- .+ <.+>  [A-Z][a-z]{2}, [0-9]{2} [A-Z][a-z]{2} [0-9]{4} [0-9:]{8} \+0000$' <<<"$changelog_text" ||
  fail "linha de assinatura do changelog inesperada"

# Pagina de manual (so de pacote com executavel).
if [ -n "$MAN_EXE" ]; then
  man="${ROOT%/}/usr/share/man/man1/${MAN_EXE}.1.gz"
  [ -f "$man" ] || fail "falta ${man}"
  gzip_header_clean "$man" || fail "a pagina de manual tem data no cabecalho do gzip"
  text="$(zcat "$man")"
  grep -q '^\.TH ' <<<"$text" || fail "a pagina de manual nao tem .TH"
  for needle in '\-\-page' '\-\-help' '\-\-version' 'recentes.json' 'ENGLISH SUMMARY' "$MAN_EXE"; do
    grep -qF -- "$needle" <<<"$text" || fail "a pagina de manual nao cita ${needle}"
  done
  if grep -q '@[A-Z_]*@' <<<"$text"; then
    fail "a pagina de manual tem marcador do CMake sem substituir"
  fi
else
  [ ! -d "${ROOT%/}/usr/share/man" ] || fail "pacote sem executavel nao deve levar pagina de manual"
fi
echo "check-package-docs: ${PACKAGE}: ok"
