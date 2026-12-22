#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Ferramentas da build reproduzivel (#20, RNF05). Nao baixa nem monta ISO: so confere e compara arquivos.
#
#   repro.sh conferir <manifesto> [lockfile]   compara o manifesto da build (pacote e versao) com iso/packages.lock;
#                                              sai com 1 e mostra a diferenca se nao forem iguais
#   repro.sh atualizar <manifesto> [lockfile]  grava o manifesto como novo lockfile (depois de revisar a diferenca)
#   repro.sh comparar <isoA> <isoB> <saida.md> compara duas ISOs: iguais bit a bit ou relatorio do diffoscope
#   repro.sh firefox-novo [versao-fixada]      diz se ha Firefox mais novo que o fixado em iso/base.conf (nunca reprova)
#
# Variaveis opcionais (testes): DANOS_MOZILLA_PACKAGES (arquivo `Packages` da Mozilla, evita a rede),
# DANOS_DIFFOSCOPE_TIMEOUT (segundos, padrao 7200), DANOS_DIFFOSCOPE_LINHAS (linhas do relatorio no .md, padrao 400).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCK_PADRAO="$ROOT/iso/packages.lock"
tmp=""

die() { echo "ERRO: $*" >&2; exit 1; }
uso() { sed -n '5,9p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

# Normaliza: sem comentarios nem linhas em branco, ordem fixa (LC_ALL=C).
normalizar() { grep -v -e '^[[:space:]]*#' -e '^[[:space:]]*$' "$1" | LC_ALL=C sort; }

conferir() {
  local manifesto="${1:-}" lock="${2:-$LOCK_PADRAO}"
  [ -n "$manifesto" ] || uso
  [ -s "$manifesto" ] || die "manifesto nao encontrado ou vazio: $manifesto"
  [ -s "$lock" ] || die "falta o lockfile $lock. Gere-o com: scripts/repro.sh atualizar <manifesto do artefato danos-iso> (docs/reproducibilidade.md)"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/repro.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  normalizar "$lock" > "$tmp/lock"
  normalizar "$manifesto" > "$tmp/manifesto"
  if cmp -s "$tmp/lock" "$tmp/manifesto"; then
    echo "OK: o manifesto da build ($(wc -l < "$tmp/manifesto") pacotes) e igual a $(basename "$lock")"
    return 0
  fi
  {
    echo "ERRO: o conjunto de pacotes da ISO mudou em relacao a $lock (< fixado, > desta build):"
    diff "$tmp/lock" "$tmp/manifesto" | head -n 80 || true
    echo "Se a mudanca e intencional (lista de pacotes, SNAPSHOT_ID ou MOZILLA_FIREFOX_VERSION em iso/base.conf), baixe o artefato"
    echo "danos-iso desta build e rode: scripts/repro.sh atualizar danos-<versao>-manifest.txt (docs/reproducibilidade.md)."
    echo "Se nao e, algo fora do instantaneo mudou: investigue antes de atualizar."
  } >&2
  return 1
}

atualizar() {
  local manifesto="${1:-}" lock="${2:-$LOCK_PADRAO}"
  [ -n "$manifesto" ] || uso
  [ -s "$manifesto" ] || die "manifesto nao encontrado ou vazio: $manifesto"
  tmp="$(mktemp "${TMPDIR:-/tmp}/repro-lock.XXXXXX")"
  {
    echo "# Pacotes e versoes da ISO do DanOS (gerado por scripts/repro.sh atualizar; nao edite a mao)."
    echo "# Conferido pelo CI contra o manifesto de cada build (#20, docs/reproducibilidade.md)."
    normalizar "$manifesto"
  } > "$tmp"
  mv -f "$tmp" "$lock"
  echo "gravado $lock ($(grep -vc '^#' "$lock") pacotes)"
}

comparar() {
  local a="${1:-}" b="${2:-}" saida="${3:-}" sha_a sha_b limite status=0 tempo
  if [ -z "$a" ] || [ -z "$b" ] || [ -z "$saida" ]; then uso; fi
  [ -f "$a" ] || die "ISO nao encontrada: $a"
  [ -f "$b" ] || die "ISO nao encontrada: $b"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/repro-cmp.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  sha_a="$(sha256sum "$a" | cut -d' ' -f1)"
  sha_b="$(sha256sum "$b" | cut -d' ' -f1)"
  if [ "$sha_a" != "$sha_b" ] && ! command -v diffoscope > /dev/null 2>&1; then die "falta o diffoscope (apt-get install diffoscope-minimal)"; fi
  mkdir -p "$(dirname "$saida")"
  {
    echo "## Reprodutibilidade: duas builds do mesmo commit"
    echo
    echo "| ISO | Tamanho (bytes) | SHA-256 |"
    echo "|---|---|---|"
    echo "| A | $(stat -c %s "$a") | \`$sha_a\` |"
    echo "| B | $(stat -c %s "$b") | \`$sha_b\` |"
    echo
  } > "$saida"
  if [ "$sha_a" = "$sha_b" ]; then
    echo "**Resultado: as duas ISOs sao identicas bit a bit.**" >> "$saida"
    cat "$saida"
    return 0
  fi
  echo "**Resultado: as ISOs diferem.** Diferencas do \`diffoscope\` (primeiras linhas; o relatorio completo vai no artefato):" >> "$saida"
  tempo="${DANOS_DIFFOSCOPE_TIMEOUT:-7200}"
  limite="${DANOS_DIFFOSCOPE_LINHAS:-400}"
  # diffoscope sai com 1 quando ha diferenca e 124 (timeout) se passar do prazo; so outros codigos sao erro dele.
  timeout "$tempo" diffoscope --text "$tmp/diffoscope.txt" "$a" "$b" > /dev/null 2> "$tmp/erros.txt" || status=$?
  case "$status" in
    0 | 1) ;;
    124) echo "(o diffoscope passou de ${tempo} s e foi interrompido; o relatorio abaixo e parcial)" >> "$saida" ;;
    *) { echo "ERRO: o diffoscope falhou (codigo $status):"; tail -n 20 "$tmp/erros.txt"; } >&2; return 1 ;;
  esac
  cp "$tmp/diffoscope.txt" "$(dirname "$saida")/diffoscope.txt" 2> /dev/null || true
  {
    echo
    echo '```'
    head -n "$limite" "$tmp/diffoscope.txt" 2> /dev/null || true
    echo '```'
  } >> "$saida"
  cat "$saida"
}

firefox_novo() {
  local fixada="${1:-}" pacotes maior="" v
  if [ -z "$fixada" ]; then
    # shellcheck source=/dev/null
    fixada="$(. "$ROOT/iso/base.conf" && printf '%s' "$MOZILLA_FIREFOX_VERSION")"
  fi
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/repro-ff.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  pacotes="${DANOS_MOZILLA_PACKAGES:-}"
  if [ -z "$pacotes" ]; then
    pacotes="$tmp/Packages"
    if ! curl -fsSL --retry 3 --retry-all-errors https://packages.mozilla.org/apt/dists/mozilla/main/binary-amd64/Packages.gz \
      | gzip -dc > "$pacotes" 2> /dev/null; then
      echo "Aviso: nao foi possivel ler o indice da Mozilla; Firefox mais novo nao verificado (fixado: $fixada)."
      return 0
    fi
  fi
  while IFS= read -r v; do
    if [ -z "$maior" ] || dpkg --compare-versions "$v" gt "$maior"; then maior="$v"; fi
  done < <(awk '/^Package: firefox$/ {p = 1; next} /^Package: / {p = 0} p && /^Version: / {print $2}' "$pacotes")
  if [ -z "$maior" ]; then
    echo "Aviso: o indice da Mozilla nao lista o firefox; nada a comparar (fixado: $fixada)."
  elif dpkg --compare-versions "$maior" gt "$fixada"; then
    echo "**Ha Firefox mais novo que o fixado:** fixado \`$fixada\`, mais novo no repositorio \`$maior\`. Atualize MOZILLA_FIREFOX_VERSION em iso/base.conf e iso/packages.lock (docs/reproducibilidade.md)."
  else
    echo "Firefox fixado \`$fixada\` e o mais novo do repositorio da Mozilla."
  fi
}

cmd="${1:-}"
[ "$#" -gt 0 ] && shift
case "$cmd" in
  conferir) conferir "$@" ;;
  atualizar) atualizar "$@" ;;
  comparar) comparar "$@" ;;
  firefox-novo) firefox_novo "$@" ;;
  *) uso ;;
esac
