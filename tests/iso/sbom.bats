#!/usr/bin/env bats
# Testes do scripts/sbom-iso.sh (#67): argumentos e mensagens. A geracao em si e testada em tests/sbom (Python).

SCRIPT="$BATS_TEST_DIRNAME/../../scripts/sbom-iso.sh"

@test "sem argumentos: mostra o uso e sai com 2" {
  run "$SCRIPT"
  [ "$status" -eq 2 ]
  [[ "$output" == *"uso: sbom-iso.sh"* ]]
}

@test "ISO inexistente: sai com 2 e avisa" {
  run "$SCRIPT" "$BATS_TEST_TMPDIR/nao-existe.iso" teste "$BATS_TEST_TMPDIR/saida"
  [ "$status" -eq 2 ]
  [[ "$output" == *"ISO nao encontrada"* ]]
}

@test "ISO que nao e uma ISO do DanOS: falha e nao deixa SBOM" {
  echo "nao e uma iso" > "$BATS_TEST_TMPDIR/falsa.iso"
  run "$SCRIPT" "$BATS_TEST_TMPDIR/falsa.iso" teste "$BATS_TEST_TMPDIR/saida"
  [ "$status" -ne 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/saida/danos-teste-sbom.spdx.json" ]
}