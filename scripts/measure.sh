#!/usr/bin/env bash
# Medicao de RAM em repouso, boot e tamanho da ISO no CI (#17, RNF01, RNF02, RNF03).
# Uso:
#   scripts/measure.sh collect <medicao.json> <iso ou bytes> <saida measure.json>
#   scripts/measure.sh compare <measure.json> <tests/limits.json> [base.json]
#
# collect: junta o que o scripts/boot-test.sh guardou da VM (medicao.json, com a linha DANOS-MEDICAO
#   escrita por danos-boot-measure dentro da VM) com o tamanho da ISO, o commit e a versao da base.
# compare: imprime em Markdown (e em $GITHUB_STEP_SUMMARY, se definido) a tabela com os valores e a
#   variacao em relacao a medicao da main (base.json, opcional). Sai com 1 se o tamanho da ISO passar do
#   limite ou se a RAM em repouso subir mais que ram_regression_pct. O tempo de boot so avisa.
# Os valores da VM do CI sao tendencia, nao as metas de #75 e #76 (veja docs/medicao.md).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
die() { echo "measure: $*" >&2; exit 1; }
command -v jq > /dev/null || die "jq nao encontrado"

collect() {
  local med="${1:?uso: measure.sh collect <medicao.json> <iso> <saida>}"
  local iso="${2:?informe a ISO}" out="${3:?informe o arquivo de saida}"
  [ -s "$med" ] || die "medicao da VM ausente: $med (a sonda DANOS-MEDICAO nao respondeu)"
  # O tamanho pode vir direto em bytes (o job measure nao baixa a ISO de 3 GiB; o job build informa o valor).
  if [[ ! "$iso" =~ ^[0-9]+$ ]] && [ ! -f "$iso" ]; then die "ISO nao encontrada: $iso"; fi
  jq -e '.vm.ram_used_mib | numbers' "$med" > /dev/null || die "a medicao da VM nao traz ram_used_mib: $med"
  local base_version commit bytes
  # shellcheck source=/dev/null disable=SC2153
  base_version="$(. "$ROOT/iso/base.conf" && printf '%s' "$BASE_VERSION")"
  commit="${GITHUB_SHA:-$(git -C "$ROOT" rev-parse HEAD 2> /dev/null || echo desconhecido)}"
  if [[ "$iso" =~ ^[0-9]+$ ]]; then bytes="$iso"; else bytes="$(stat -c %s "$iso")"; fi
  jq --arg commit "$commit" --arg base "$base_version" --argjson bytes "$bytes" \
    '{commit: $commit, base_version: $base, iso_bytes: $bytes,
      mode: .mode, accel: .accel, boot_wall_s: .boot_wall_s,
      ram_used_mib: .vm.ram_used_mib, ram_total_mib: .vm.ram_total_mib,
      ram_samples_mib: .vm.ram_samples_mib, idle_s: .vm.idle_s,
      graphical_s: (if .vm.graphical_ms == null then null else (.vm.graphical_ms / 1000) end),
      blame: (.vm.blame // []), top_rss: .vm.top_rss}' "$med" > "$out"
  echo "measure: $out gravado (RAM $(jq -r .ram_used_mib "$out") MiB, ISO $bytes bytes)"
}

compare() {
  local cur="${1:?uso: measure.sh compare <measure.json> <limits.json> [base.json]}"
  local lim="${2:?informe tests/limits.json}" base="${3:-}"
  [ -f "$cur" ] || die "measure.json ausente: $cur"
  [ -f "$lim" ] || die "limites ausentes: $lim"
  if [ -n "$base" ] && [ ! -s "$base" ]; then base=""; fi
  local b='null'
  if [ -n "$base" ]; then b="$(cat "$base")"; fi
  local resumo falhou
  resumo="$(jq -r --argjson b "$b" --slurpfile l "$lim" '
    def mib: . / 1048576;
    def gib: . / 1073741824;
    def r1: (. * 10 | round) / 10;
    def pct($a; $c): if ($a == null or $c == null or $c == 0) then null else (($a - $c) / $c * 100) end;
    def fmt($p): if $p == null then "sem base" else ((if $p > 0 then "+" else "" end) + ($p | r1 | tostring) + "%") end;
    . as $c | $l[0] as $L
    | pct($c.ram_used_mib; $b.ram_used_mib) as $dram
    | pct($c.graphical_s; $b.graphical_s) as $dboot
    | pct($c.iso_bytes; $b.iso_bytes) as $diso
    | ($c.iso_bytes >= $L.iso_max_bytes) as $iso_falha
    | ($dram != null and $dram > $L.ram_regression_pct) as $ram_falha
    | ($dboot != null and $dboot > $L.boot_warn_pct and $c.accel == "kvm" and $b.accel == "kvm") as $boot_aviso
    | [
        "## Medição (#17)",
        "",
        "Commit `\($c.commit[0:12])`, base Kubuntu \($c.base_version), modo \($c.mode), aceleração `\($c.accel)`, repouso de \($c.idle_s) s.",
        "",
        "| Medida | Valor | Base (main) | Variação | Limite | Estado |",
        "|---|---|---|---|---|---|",
        "| ISO | \($c.iso_bytes | gib * 100 | round / 100) GiB | \(if $b == null then "sem base" else "\($b.iso_bytes | gib * 100 | round / 100) GiB" end) | \(fmt($diso)) | < \($L.iso_max_bytes | gib) GiB | \(if $iso_falha then "FALHOU" else "ok" end) |",
        "| RAM em repouso (`used`) | \($c.ram_used_mib) MiB | \(if $b == null then "sem base" else "\($b.ram_used_mib) MiB" end) | \(fmt($dram)) | alta de até \($L.ram_regression_pct)% | \(if $ram_falha then "FALHOU" else "ok" end) |",
        "| Boot até graphical.target | \($c.graphical_s // "n/d") s | \(if $b == null or $b.graphical_s == null then "sem base" else "\($b.graphical_s) s" end) | \(fmt($dboot)) | só avisa (> \($L.boot_warn_pct)%) | \(if $boot_aviso then "AVISO" elif $c.accel == "tcg" then "indicativo (sem KVM)" else "ok" end) |",
        "",
        "Metas em hardware real, fora do CI: RAM em repouso < \($L.goal_ram_mib) MiB (#75), boot até o login < \($L.goal_boot_s) s (#76), ISO < \($L.goal_iso_gib) GiB (#78). A VM do CI não representa um desktop real: use os valores como tendência (docs/medicao.md).",
        "",
        "Amostras de RAM (MiB): \($c.ram_samples_mib | map(tostring) | join(", ")). Unidades mais lentas no boot (`systemd-analyze blame`): \(if ($c.blame // []) == [] then "n/d" else ($c.blame | map("`" + . + "`") | join(", ")) end).",
        "",
        "### Top 10 processos por RSS",
        "",
        "| Processo | RSS (MiB) | Base (MiB) |",
        "|---|---|---|",
        ($c.top_rss[] as $p | "| `\($p.comm)` | \($p.rss_kib / 1024 | r1) | \(if $b == null then "sem base" else (([$b.top_rss[]? | select(.comm == $p.comm) | .rss_kib] | first) as $x | if $x == null then "fora do top 10" else ($x / 1024 | r1 | tostring) end) end) |"),
        "",
        (if $iso_falha then "FALHA: a ISO passou do limite (RNF02)." else empty end),
        (if $ram_falha then "FALHA: a RAM em repouso subiu mais de \($L.ram_regression_pct)% em relação à main (RNF01)." else empty end),
        (if $boot_aviso then "AVISO: o boot ficou mais de \($L.boot_warn_pct)% mais lento que a main (RNF03)." else empty end),
        (if $b == null then "Sem medição da main para comparar: só o limite absoluto de tamanho foi aplicado." else empty end)
      ] | join("\n")' "$cur")"
  falhou="$(grep -c '^FALHA:' <<< "$resumo" || true)"
  printf '%s\n' "$resumo"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%s\n' "$resumo" >> "$GITHUB_STEP_SUMMARY"; fi
  [ "$falhou" -eq 0 ]
}

case "${1:-}" in
  collect) shift; collect "$@" ;;
  compare) shift; compare "$@" ;;
  *) echo "uso: measure.sh collect|compare ..." >&2; exit 2 ;;
esac
