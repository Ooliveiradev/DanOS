#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/lynis-relatorio.sh (#64): resumo e comparacao de duas medicoes do lynis. Usa report.dat de mentira.

SCRIPT="$BATS_TEST_DIRNAME/../../scripts/lynis-relatorio.sh"

setup() {
  ANTES="$BATS_TEST_TMPDIR/antes"
  DEPOIS="$BATS_TEST_TMPDIR/depois"
  mkdir -p "$ANTES" "$DEPOIS"
  cat > "$ANTES/lynis-report.dat" << 'EOF'
lynis_version=3.1.6
os_fullname=Ubuntu 26.04
hardening_index=62
lynis_tests_done=250
warning[]=AUTH-9286|Senha sem validade|-|-
warning[]=KRNL-6000|Chave de kernel|net.ipv4.conf.all.accept_redirects|-
suggestion[]=KRNL-5788|Kernel sem atualizacao|-|-
suggestion[]=BOOT-5264|Servicos de boot|-|-
EOF
  cat > "$DEPOIS/lynis-report.dat" << 'EOF'
lynis_version=3.1.6
os_fullname=Ubuntu 26.04
hardening_index=64
lynis_tests_done=250
warning[]=AUTH-9286|Senha sem validade|-|-
suggestion[]=BOOT-5264|Servicos de boot|-|-
suggestion[]=NETW-3200|Protocolos de rede|-|-
EOF
}

@test "T-LYNIS-01: resumo mostra indice, contagens e avisos" {
  run "$SCRIPT" resumo "$ANTES"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Indice de hardening: **62**"* ]]
  [[ "$output" == *"Avisos: 2"* ]]
  [[ "$output" == *"Sugestoes: 2"* ]]
  [[ "$output" == *"- KRNL-6000 Chave de kernel"* ]]
}

@test "T-LYNIS-02: comparar mostra o que mudou e passa quando o indice sobe" {
  run "$SCRIPT" comparar "$ANTES" "$DEPOIS"
  [ "$status" -eq 0 ]
  [[ "$output" == *"| Indice de hardening | 62 | 64 |"* ]]
  [[ "$output" == *"### Avisos resolvidos"*"- KRNL-6000 Chave de kernel"* ]]
  [[ "$output" == *"### Sugestoes novas"*"- NETW-3200 Protocolos de rede"* ]]
}

@test "T-LYNIS-03: comparar reprova quando o indice cai" {
  run "$SCRIPT" comparar "$DEPOIS" "$ANTES"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PIOROU"* ]]
}

@test "T-LYNIS-04: medicao sem relatorio ou sem indice reprova" {
  run "$SCRIPT" resumo "$BATS_TEST_TMPDIR/nao-existe"
  [ "$status" -eq 1 ]
  printf 'lynis_version=3.1.6\n' > "$BATS_TEST_TMPDIR/vazio.dat"
  run "$SCRIPT" resumo "$BATS_TEST_TMPDIR/vazio.dat"
  [ "$status" -eq 1 ]
  [[ "$output" == *"sem hardening_index"* ]]
}

@test "T-LYNIS-05: sem argumento mostra o uso e sai com 2" {
  run "$SCRIPT"
  [ "$status" -eq 2 ]
}
