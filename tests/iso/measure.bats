#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/measure.sh e a sonda danos-boot-measure (#17, RNF01, RNF02, RNF03). Sem VM: a medicao da VM e
# simulada num medicao.json, e ps, free e systemctl de mentira cobrem a sonda.

MEASURE="$BATS_TEST_DIRNAME/../../scripts/measure.sh"
LIMITES="$BATS_TEST_DIRNAME/../limits.json"
SONDA="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/danos/danos-boot-measure"
BUILD_ISO="$BATS_TEST_DIRNAME/../../scripts/build-iso.sh"

# medicao_vm <ram_used> [accel] [graphical_ms]: o que o boot-test.sh guarda em medicao.json.
medicao_vm() {
  cat > "$BATS_TEST_TMPDIR/medicao.json" << EOF
{"mode":"uefi","accel":"${2:-tcg}","boot_wall_s":100,"vm":{"ram_used_mib":$1,"ram_total_mib":3900,
"ram_samples_mib":[$1,$1,$1],"idle_s":120,"graphical_ms":${3:-30000},"blame":["12.3s a.service","1.2s b.service"],
"top_rss":[{"comm":"plasmashell","rss_kib":204800},{"comm":"kwin_wayland","rss_kib":102400}]}}
EOF
}

# coletar <ram_used> <bytes_iso> <saida> [accel] [graphical_ms]
coletar() {
  medicao_vm "$1" "${4:-tcg}" "${5:-30000}"
  run "$MEASURE" collect "$BATS_TEST_TMPDIR/medicao.json" "$2" "$3"
  [ "$status" -eq 0 ]
}

@test "T-MEASURE-01: collect grava commit, base, tamanho e RAM no measure.json" {
  coletar 700 1000000 "$BATS_TEST_TMPDIR/m.json"
  run jq -r '[.iso_bytes, .ram_used_mib, .graphical_s, .accel, .base_version] | @tsv' "$BATS_TEST_TMPDIR/m.json"
  [ "$output" = "$(printf '1000000\t700\t30\ttcg\t26.04.1')" ]
  run jq -r '.commit | length' "$BATS_TEST_TMPDIR/m.json"
  [ "$output" -ge 7 ]
}

@test "T-MEASURE-02: collect reprova sem a medicao da VM" {
  run "$MEASURE" collect "$BATS_TEST_TMPDIR/nao-existe.json" 1000 "$BATS_TEST_TMPDIR/m.json"
  [ "$status" -ne 0 ]
  [[ "$output" == *"DANOS-MEDICAO"* ]]
}

@test "T-MEASURE-03: collect reprova se a VM nao informou a RAM" {
  echo '{"mode":"uefi","accel":"tcg","boot_wall_s":1,"vm":{"ram_used_mib":null}}' > "$BATS_TEST_TMPDIR/medicao.json"
  run "$MEASURE" collect "$BATS_TEST_TMPDIR/medicao.json" 1000 "$BATS_TEST_TMPDIR/m.json"
  [ "$status" -ne 0 ]
}

@test "T-MEASURE-04: compare sem base aplica so o limite de tamanho e passa" {
  coletar 900 1000000 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES"
  [ "$status" -eq 0 ]
  [[ "$output" == *"sem base"* ]]
  [[ "$output" == *"Top 10 processos por RSS"* ]]
}

@test "T-MEASURE-05: ISO acima do limite reprova (pacote grande de teste)" {
  coletar 600 3758096384 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES"
  [ "$status" -ne 0 ]
  [[ "$output" == *"FALHA: a ISO passou do limite"* ]]
}

@test "T-MEASURE-06: ISO logo abaixo do limite passa" {
  coletar 600 3758096383 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES"
  [ "$status" -eq 0 ]
}

@test "T-MEASURE-07: RAM mais de 5% acima da main reprova" {
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/base.json"
  coletar 1051 1000000 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -ne 0 ]
  [[ "$output" == *"FALHA: a RAM em repouso subiu"* ]]
  [[ "$output" == *"+5.1%"* ]]
}

@test "T-MEASURE-08: RAM ate 5% acima da main passa" {
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/base.json"
  coletar 1050 1000000 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -eq 0 ]
}

@test "T-MEASURE-09: RAM menor que a main passa e mostra a variacao" {
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/base.json"
  coletar 900 1000000 "$BATS_TEST_TMPDIR/m.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"-10%"* ]]
}

@test "T-MEASURE-10: boot mais lento so avisa (mesma aceleracao) e nao reprova" {
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/base.json" kvm 20000
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/m.json" kvm 30000
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"AVISO: o boot ficou"* ]]
}

@test "T-MEASURE-11: sem KVM o boot e indicativo e nao avisa" {
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/base.json" tcg 20000
  coletar 1000 1000000 "$BATS_TEST_TMPDIR/m.json" tcg 30000
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"indicativo (sem KVM)"* ]]
  [[ "$output" != *"AVISO:"* ]]
}

@test "T-MEASURE-12: compare escreve o resumo em GITHUB_STEP_SUMMARY" {
  coletar 900 1000000 "$BATS_TEST_TMPDIR/m.json"
  GITHUB_STEP_SUMMARY="$BATS_TEST_TMPDIR/resumo.md" run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES"
  [ "$status" -eq 0 ]
  grep -q 'RAM em repouso' "$BATS_TEST_TMPDIR/resumo.md"
}

@test "T-MEASURE-13: base vazia ou ausente e ignorada" {
  coletar 900 1000000 "$BATS_TEST_TMPDIR/m.json"
  : > "$BATS_TEST_TMPDIR/base.json"
  run "$MEASURE" compare "$BATS_TEST_TMPDIR/m.json" "$LIMITES" "$BATS_TEST_TMPDIR/base.json"
  [ "$status" -eq 0 ]
}

@test "T-MEASURE-14: tests/limits.json tem o limite de 3,5 GiB igual ao do build-iso.sh" {
  run jq -r '.iso_max_bytes' "$LIMITES"
  [ "$output" = "3758096384" ]
  grep -q '^LIMITE_ISO=3758096384$' "$BUILD_ISO"
}

@test "T-MEASURE-15: limits.json traz os limites e as metas de hardware (#75, #76, #78)" {
  run jq -e '.ram_regression_pct == 5 and .goal_ram_mib == 700 and .goal_boot_s == 20 and .goal_iso_gib == 3.5' "$LIMITES"
  [ "$status" -eq 0 ]
}

# Sonda da VM: ps, free, systemctl e systemd-analyze de mentira; sleep vazio para nao esperar.
sonda_fake() {
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN"
  printf '#!/bin/sh\nexit 0\n' > "$BIN/sleep"
  cat > "$BIN/free" << 'EOF'
#!/bin/sh
echo "               total        used        free      shared  buff/cache   available"
echo "Mem:            3900         $(cat "$FREE_USED")        1000          10         500        2500"
EOF
  cat > "$BIN/systemctl" << 'EOF'
#!/bin/sh
echo 25500000
EOF
  cat > "$BIN/systemd-analyze" << 'EOF'
#!/bin/sh
echo "12.345s plymouth-quit.service"
echo " 1.200s snapd (x).service"
EOF
  cat > "$BIN/ps" << 'EOF'
#!/bin/sh
printf '%s\n' "204800 plasmashell" "102400 kwin_wayland" "5000 bad\"name"
EOF
  chmod +x "$BIN"/*
  PATH="$BIN:$PATH"
}

@test "T-MEASURE-16: a sonda escreve DANOS-MEDICAO com JSON valido, mediana e top por RSS" {
  sonda_fake
  echo 800 > "$BATS_TEST_TMPDIR/used"
  FREE_USED="$BATS_TEST_TMPDIR/used" run sh "$SONDA"
  [ "$status" -eq 0 ]
  [[ "$output" == "DANOS-MEDICAO {"* ]]
  json="${output#DANOS-MEDICAO }"
  run jq -r '[.ram_used_mib, .graphical_ms, (.top_rss | length), .top_rss[0].comm, .top_rss[2].comm, .blame[0], .blame[1]] | @tsv' <<< "$json"
  [ "$status" -eq 0 ]
  [ "$output" = "$(printf '800\t25500\t3\tplasmashell\tbadname\t12.345s plymouth-quit.service\t1.200s snapd x.service')" ]
}

@test "T-MEASURE-17: a sonda usa a mediana das amostras de RAM" {
  sonda_fake
  # free devolve 100, 900 e 500 em sequencia: a mediana e 500.
  cat > "$BIN/free" << EOF
#!/bin/sh
n=\$(cat "$BATS_TEST_TMPDIR/n" 2> /dev/null || echo 0)
echo "Mem: 3900 \$(echo 100 900 500 500 | cut -d' ' -f\$((n % 4 + 1))) 1000 10 500 2500"
echo \$((n + 1)) > "$BATS_TEST_TMPDIR/n"
EOF
  run sh "$SONDA"
  [ "$status" -eq 0 ]
  json="${output#DANOS-MEDICAO }"
  run jq -r '.ram_used_mib' <<< "$json"
  [ "$output" = "500" ]
}

@test "T-MEASURE-18: o servico da medicao so roda com danos.boot-test e vem depois da sonda da sessao" {
  unit="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/systemd/system/danos-boot-measure.service"
  grep -q '^ConditionKernelCommandLine=danos.boot-test$' "$unit"
  grep -q '^After=.*danos-boot-session-probe.service' "$unit"
  grep -q 'danos-boot-measure.service' "$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0120-boot-marker.hook.chroot"
}
