#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# settings/data/coletores.json (CF18, #142, RNF06): o esquema da lista de coletores. Nenhuma entrada usa shell: cada
# comando e uma lista de argumentos. O validador (scripts/check-coletores.sh) tem de aceitar o arquivo real e recusar
# cada tipo de defeito, senao a validacao nao prova nada.

CHECK="$BATS_TEST_DIRNAME/../../scripts/check-coletores.sh"
REAL="$BATS_TEST_DIRNAME/../../settings/data/coletores.json"

# Copia o arquivo real com uma mudanca (filtro do jq) e valida a copia.
com_defeito() { # filtro-jq
  jq "$1" "$REAL" > "$BATS_TEST_TMPDIR/c.json"
  run sh "$CHECK" "$BATS_TEST_TMPDIR/c.json"
}

@test "T-COLJSON-01: o arquivo real passa" {
  run sh "$CHECK" "$REAL"
  [ "$status" -eq 0 ]
  [[ "$output" == *"ok (8 coletores)"* ]]
}

@test "T-COLJSON-02: cobre os coletores do inventario da issue (KUserFeedback, apport, whoopsie, popularity-contest, ubuntu-report, motd-news, Pro e update-notifier)" {
  for id in user-feedback apport whoopsie popularity-contest ubuntu-report motd-news apt-news release-check; do
    jq -e --arg id "$id" '.collectors | any(.id == $id)' "$REAL" > /dev/null
  done
}

@test "T-COLJSON-03: JSON quebrado reprova" {
  printf '{ "version": 1, ' > "$BATS_TEST_TMPDIR/c.json"
  run sh "$CHECK" "$BATS_TEST_TMPDIR/c.json"
  [ "$status" -eq 1 ]
  [[ "$output" == *"JSON invalido"* ]]
}

@test "T-COLJSON-04: versao diferente de 1 reprova" {
  com_defeito '.version = 2'
  [ "$status" -eq 1 ]
  [[ "$output" == *"version deve ser 1"* ]]
}

@test "T-COLJSON-05: id repetido reprova" {
  com_defeito '.collectors[1].id = .collectors[0].id'
  [ "$status" -eq 1 ]
  [[ "$output" == *"id repetido: user-feedback"* ]]
}

@test "T-COLJSON-06: id fora do padrao reprova" {
  com_defeito '.collectors[0].id = "Feedback_KDE"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"id deve ser minusculo"* ]]
}

@test "T-COLJSON-07: falta o nome em um dos idiomas reprova" {
  com_defeito 'del(.collectors[2].name."en-US")'
  [ "$status" -eq 1 ]
  [[ "$output" == *"whoopsie.name: falta o texto en-US"* ]]
  com_defeito '.collectors[2].sends."pt-BR" = ""'
  [ "$status" -eq 1 ]
  [[ "$output" == *"whoopsie.sends: falta o texto pt-BR"* ]]
}

@test "T-COLJSON-08: idioma a mais reprova (so pt-BR e en-US)" {
  com_defeito '.collectors[0].name.fr = "x"'
  [ "$status" -eq 1 ]
  [[ "$output" == *'chave desconhecida "fr"'* ]]
}

@test "T-COLJSON-09: comando como texto (para o shell) em vez de lista reprova" {
  com_defeito '.collectors[0].disable.argv = "kwriteconfig6 --file PlasmaUserFeedback"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"argv deve ser uma lista nao vazia de textos"* ]]
  com_defeito '.collectors[0].read.argv = []'
  [ "$status" -eq 1 ]
}

@test "T-COLJSON-10: shell como programa reprova, com qualquer shell e qualquer lancador" {
  for prog in sh bash dash zsh env sudo pkexec xargs eval nohup; do
    com_defeito ".collectors[0].disable.argv = [\"$prog\", \"-c\", \"id\"]"
    [ "$status" -eq 1 ] || { echo "$prog passou"; return 1; }
    [[ "$output" == *"nao pode ser shell nem lancador ($prog)"* ]]
  done
}

@test "T-COLJSON-11: programa com caminho ou metacaractere reprova" {
  for prog in /usr/bin/sh ./x 'a b' 'a;b' 'a|b' '$(id)' 'a&b' '`id`'; do
    jq --arg p "$prog" '.collectors[0].disable.argv[0] = $p' "$REAL" > "$BATS_TEST_TMPDIR/c.json"
    run sh "$CHECK" "$BATS_TEST_TMPDIR/c.json"
    [ "$status" -eq 1 ] || { echo "$prog passou"; return 1; }
    [[ "$output" == *"argv[0] deve ser so o nome do programa"* ]]
  done
}

@test "T-COLJSON-12: argumento com quebra de linha ou endereco de rede reprova" {
  com_defeito '.collectors[0].disable.argv += ["a\nb"]'
  [ "$status" -eq 1 ]
  [[ "$output" == *"quebra de linha"* ]]
  com_defeito '.collectors[0].disable.argv += ["https://example.org/x"]'
  [ "$status" -eq 1 ]
  [[ "$output" == *"endereco de rede"* ]]
}

@test "T-COLJSON-13: read com argv e file juntos, ou sem nenhum dos dois, reprova" {
  com_defeito '.collectors[0].read.file = "/etc/x"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"read tem argv OU file"* ]]
  com_defeito 'del(.collectors[0].read.argv)'
  [ "$status" -eq 1 ]
  [[ "$output" == *"read tem argv OU file"* ]]
}

@test "T-COLJSON-14: file relativo, com .. ou sem key reprova" {
  com_defeito '.collectors[1].read.file = "etc/default/apport"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"caminho absoluto sem .."* ]]
  com_defeito '.collectors[1].read.file = "/etc/../default/apport"'
  [ "$status" -eq 1 ]
  com_defeito 'del(.collectors[1].read.key)'
  [ "$status" -eq 1 ]
  [[ "$output" == *"file precisa de key"* ]]
}

@test "T-COLJSON-15: on e off vazios, ou com valor em comum, reprovam (estado ambiguo)" {
  com_defeito '.collectors[0].read.on = []'
  [ "$status" -eq 1 ]
  [[ "$output" == *"on deve ser uma lista nao vazia"* ]]
  com_defeito '.collectors[0].read.off = ["0", "1"]'
  [ "$status" -eq 1 ]
  [[ "$output" == *"valor em comum"* ]]
}

@test "T-COLJSON-16: isoDefault e needsAdmin invalidos reprovam" {
  com_defeito '.collectors[0].isoDefault = "on"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"isoDefault deve ser off ou absent"* ]]
  com_defeito '.collectors[0].needsAdmin = "sim"'
  [ "$status" -eq 1 ]
  [[ "$output" == *"needsAdmin deve ser true ou false"* ]]
}

@test "T-COLJSON-17: chave desconhecida (por exemplo, um comando como texto) reprova" {
  com_defeito '.collectors[0].command = "id"'
  [ "$status" -eq 1 ]
  [[ "$output" == *'chave desconhecida "command"'* ]]
  com_defeito '.collectors[0].disable.shell = "id"'
  [ "$status" -eq 1 ]
  [[ "$output" == *'chave desconhecida "shell"'* ]]
}

@test "T-COLJSON-18: lista vazia de coletores reprova" {
  com_defeito '.collectors = []'
  [ "$status" -eq 1 ]
}

@test "T-COLJSON-19: nenhuma entrada real usa shell nem endereco de rede (varredura direta, independente do validador)" {
  run jq -r '.collectors[] | (.read.argv // []), .disable.argv | .[0]' "$REAL"
  [ "$status" -eq 0 ]
  ! printf '%s\n' "$output" | grep -Eqx 'sh|bash|dash|zsh|ksh|fish|env|sudo|su|pkexec|xargs'
  run jq -r '[.. | strings | select(test("^[a-z]+://"))] | length' "$REAL"
  [ "$output" = "0" ]
}

@test "T-COLJSON-20: o que exige administrador diz isso (needsAdmin) e o que e do usuario nao grava em /etc" {
  # Todo comando de desligar que toca /etc ou o systemd do sistema exige administrador.
  run jq -r '.collectors[] | select((.disable.argv | any(startswith("/etc/")) or (.[0] == "systemctl" and (index("--user") | not))) and (.needsAdmin | not)) | .id' "$REAL"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "T-COLJSON-21: o validador tem sintaxe POSIX valida" {
  run sh -n "$CHECK"
  [ "$status" -eq 0 ]
}

@test "T-COLJSON-22: so os programas da lista permitida valem (interpretador, curl e afins reprovam, mesmo sem ser shell)" {
  for prog in python3 perl awk find curl wget nc ssh timeout setsid busybox-x; do
    com_defeito ".collectors[0].disable.argv = [\"$prog\", \"x\"]"
    [ "$status" -eq 1 ] || { echo "$prog passou"; return 1; }
    [[ "$output" == *"fora da lista de programas permitidos ($prog)"* ]]
  done
}

@test "T-COLJSON-23: sed so no formato fixo (flag e, comando w ou outro formato reprovam)" {
  for script in 's/a/b/e' 's/a/b/w /tmp/x' 'e id' 's/a/b/g'; do
    jq --arg s "$script" '.collectors[1].disable.argv[3] = $s' "$REAL" > "$BATS_TEST_TMPDIR/c.json"
    run sh "$CHECK" "$BATS_TEST_TMPDIR/c.json"
    [ "$status" -eq 1 ] || { echo "$script passou"; return 1; }
    [[ "$output" == *"sed so no formato"* ]]
  done
  com_defeito '.collectors[1].disable.argv[4] = "etc/default/apport"'
  [ "$status" -eq 1 ]
  com_defeito '.collectors[1].disable.argv |= . + ["-n"]'
  [ "$status" -eq 1 ]
}

@test "T-COLJSON-24: endereco de rede em qualquer caixa reprova" {
  com_defeito '.collectors[0].disable.argv += ["HTTPS://example.org/x"]'
  [ "$status" -eq 1 ]
  [[ "$output" == *"endereco de rede"* ]]
  com_defeito '.collectors[0].disable.argv += ["//example.org/x"]'
  [ "$status" -eq 1 ]
  [[ "$output" == *"endereco de rede"* ]]
}
