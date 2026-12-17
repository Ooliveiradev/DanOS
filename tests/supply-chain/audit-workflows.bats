#!/usr/bin/env bats
# Testes do scripts/audit-workflows.sh (cadeia de suprimentos do CI, #66).

SCRIPT="$BATS_TEST_DIRNAME/../../scripts/audit-workflows.sh"
SHA=3d3c42e5aac5ba805825da76410c181273ba90b1

setup() {
  WF="$BATS_TEST_TMPDIR/wf.yml"
}

# Escreve um workflow valido; $1 substitui o passo de checkout, $2 o de run.
escreve() {
  cat > "$WF" <<EOF
name: t
on:
  pull_request:
permissions:
  contents: read
jobs:
  j:
    runs-on: ubuntu-24.04
    steps:
${1:-      - uses: actions/checkout@$SHA # v7.0.1
        with:
          persist-credentials: false}
${2:-      - name: ok
        run: echo ok}
EOF
}

@test "workflow valido passa" {
  escreve
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 0 ]
  [[ "$output" == OK:* ]]
}

@test "os workflows do repositorio passam" {
  run bash "$SCRIPT" "$BATS_TEST_DIRNAME/../../.github/workflows"
  [ "$status" -eq 0 ]
}

@test "action fixada por tag e reprovada" {
  escreve "      - uses: actions/checkout@v4
        with:
          persist-credentials: false"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao esta fixada por SHA"* ]]
}

@test "SHA sem comentario de tag e reprovado" {
  escreve "      - uses: actions/checkout@$SHA
        with:
          persist-credentials: false"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"com tag em comentario"* ]]
}

@test "SHA com tamanho errado e reprovado" {
  escreve "      - uses: actions/checkout@3d3c42e # v7
        with:
          persist-credentials: false"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
}

@test "action fora da lista de permitidas e reprovada" {
  escreve "      - uses: terceiro/acao@$SHA # v1"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"fora da lista de permitidas"* ]]
}

@test "fsfe/reuse-action e permitida" {
  escreve "      - uses: fsfe/reuse-action@$SHA # v5"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 0 ]
}

@test "action local (./) nao exige SHA" {
  escreve "      - uses: ./.github/actions/x"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 0 ]
}

@test "checkout sem persist-credentials false e reprovado" {
  escreve "      - uses: actions/checkout@$SHA # v7.0.1"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"persist-credentials"* ]]
}

@test "persist-credentials de outro passo nao vale para o checkout" {
  escreve "      - uses: actions/checkout@$SHA # v7.0.1
      - uses: fsfe/reuse-action@$SHA # v5
        with:
          persist-credentials: false"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"persist-credentials"* ]]
}

@test "interpolacao em run de uma linha e reprovada" {
  escreve "" "      - run: echo \"\${{ github.event.pull_request.title }}\""
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"dentro de \`run:\`"* ]]
}

@test "interpolacao em run de bloco e reprovada, com a linha certa" {
  escreve "" "      - name: x
        run: |
          echo a
          echo \"\${{ github.head_ref }}\""
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"wf.yml:16:"* ]]
}

@test "interpolacao em env: e aceita" {
  escreve "" "      - name: x
        env:
          T: \${{ github.event.pull_request.title }}
        run: echo \"\$T\""
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 0 ]
}

@test "interpolacao em with: e if: e aceita" {
  escreve "" "      - name: x
        if: github.event_name == 'pull_request'
        uses: actions/cache@$SHA # v6
        with:
          key: k-\${{ hashFiles('a') }}"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 0 ]
}

@test "workflow sem permissions e reprovado" {
  escreve
  sed -i '/^permissions:/,/^  contents: read/d' "$WF"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"permissions"* ]]
}

@test "pull_request_target e reprovado" {
  escreve
  sed -i 's/^  pull_request:/  pull_request_target:/' "$WF"
  run bash "$SCRIPT" "$WF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"pull_request_target"* ]]
}

@test "caminho inexistente sai com 2" {
  run bash "$SCRIPT" "$BATS_TEST_TMPDIR/nao-existe"
  [ "$status" -eq 2 ]
}
