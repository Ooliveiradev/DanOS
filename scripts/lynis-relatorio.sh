#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Linha de base de seguranca com o lynis (#64, F3): mede a imagem recem-instalada e compara antes e depois dos ajustes,
# sem afirmar mais do que se prova. O lynis NAO vem na ISO (peso e superficie); instale so na VM de teste:
#   sudo apt install lynis
# Uso:
#   scripts/lynis-relatorio.sh coletar <pasta>             roda `lynis audit system` (precisa de sudo) e guarda na pasta o
#                                                          relatorio, o log, as portas ouvindo e os servicos ativos
#   scripts/lynis-relatorio.sh resumo <pasta|report.dat>   indice, avisos e sugestoes de uma medicao
#   scripts/lynis-relatorio.sh comparar <antes> <depois>   o que mudou entre duas medicoes (indice, avisos, sugestoes)
# Saida em Markdown, para colar na issue #64. Roteiro completo em docs/hardening.md.
set -euo pipefail

uso() { sed -n '3,12p' "$0" >&2; exit 2; }

# Arquivo do relatorio: a pasta de uma coleta ou o proprio report.dat.
relatorio() {
  if [ -d "$1" ]; then echo "$1/lynis-report.dat"; else echo "$1"; fi
}
ler() {
  [ -r "$1" ] || { echo "ERRO: sem $1 (rode a coleta antes)" >&2; exit 1; }
}

# Primeiro valor de uma chave do report.dat (chave=valor).
campo() { awk -F= -v k="$2" '$1 == k { sub(/^[^=]*=/, ""); print; exit }' "$1"; }

# Itens de warning[] ou suggestion[]: so o ID do teste e o texto curto (campos 1 e 2 separados por |), um por linha, ordenados.
itens() { awk -F'|' -v t="$2" 'index($0, t "[]=") == 1 { sub(/^[^=]*=/, "", $1); print $1 " " $2 }' "$1" | sort -u; }

resumo() {
  local rel idx
  rel="$(relatorio "$1")"
  ler "$rel"
  idx="$(campo "$rel" hardening_index)"
  [ -n "$idx" ] || { echo "ERRO: $rel sem hardening_index (a auditoria terminou?)" >&2; exit 1; }
  echo "- Lynis $(campo "$rel" lynis_version), $(campo "$rel" os_fullname)"
  echo "- Indice de hardening: **$idx**"
  echo "- Testes executados: $(campo "$rel" lynis_tests_done)"
  echo "- Avisos: $(itens "$rel" warning | grep -c . || true)"
  echo "- Sugestoes: $(itens "$rel" suggestion | grep -c . || true)"
  echo
  echo "### Avisos"
  itens "$rel" warning | sed 's/^/- /'
}

comparar() {
  local a b ia ib
  a="$(relatorio "$1")"
  b="$(relatorio "$2")"
  ler "$a"
  ler "$b"
  ia="$(campo "$a" hardening_index)"
  ib="$(campo "$b" hardening_index)"
  if [ -z "$ia" ] || [ -z "$ib" ]; then echo "ERRO: falta hardening_index em uma das medicoes" >&2; exit 1; fi
  echo "| | Antes | Depois |"
  echo "|---|---|---|"
  echo "| Indice de hardening | $ia | $ib |"
  echo "| Avisos | $(itens "$a" warning | grep -c . || true) | $(itens "$b" warning | grep -c . || true) |"
  echo "| Sugestoes | $(itens "$a" suggestion | grep -c . || true) | $(itens "$b" suggestion | grep -c . || true) |"
  echo
  echo "### Avisos novos (depois, nao antes)"
  comm -13 <(itens "$a" warning) <(itens "$b" warning) | sed 's/^/- /'
  echo
  echo "### Avisos resolvidos"
  comm -23 <(itens "$a" warning) <(itens "$b" warning) | sed 's/^/- /'
  echo
  echo "### Sugestoes novas"
  comm -13 <(itens "$a" suggestion) <(itens "$b" suggestion) | sed 's/^/- /'
  if [ "$ib" -lt "$ia" ]; then
    echo
    echo "**PIOROU:** o indice caiu de $ia para $ib. A meta e nao piorar a linha de base do Ubuntu; justifique ou desfaca." >&2
    exit 1
  fi
}

coletar() {
  local pasta="${1:?informe a pasta de saida}"
  command -v lynis > /dev/null 2>&1 || { echo "ERRO: lynis nao instalado (sudo apt install lynis)" >&2; exit 1; }
  mkdir -p "$pasta"
  sudo lynis audit system --quick --no-colors --report-file "$pasta/lynis-report.dat" --logfile "$pasta/lynis.log" 2>&1 \
    | tee "$pasta/lynis-saida.txt" > /dev/null || true
  # O lynis roda como root e grava o relatorio com umask 027: devolve a pasta ao usuario antes de ler.
  sudo chown -R "$(id -u):$(id -g)" "$pasta"
  ss -tulnH > "$pasta/portas-ouvindo.txt" 2>&1 || true
  systemctl list-units --type=service --state=running --no-legend --plain > "$pasta/servicos-ativos.txt" 2>&1 || true
  sysctl kernel.yama.ptrace_scope kernel.apparmor_restrict_unprivileged_userns kernel.kexec_load_disabled \
    net.ipv4.conf.all.accept_redirects net.ipv4.conf.all.send_redirects > "$pasta/sysctl.txt" 2>&1 || true
  # Sem o relatorio a medicao nao vale: nao imprime "sucesso" em branco.
  ler "$pasta/lynis-report.dat"
  echo "## Medicao em $pasta"
  echo
  resumo "$pasta"
  echo
  echo "### Portas ouvindo (ss -tuln)"
  echo '```'
  cat "$pasta/portas-ouvindo.txt"
  echo '```'
}

case "${1:-}" in
  coletar) coletar "${2:-}" ;;
  resumo) resumo "${2:?informe a pasta ou o report.dat}" ;;
  comparar) comparar "${2:?informe a medicao de antes}" "${3:?informe a medicao de depois}" ;;
  *) uso ;;
esac
