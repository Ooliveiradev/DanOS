#!/bin/sh
# SPDX-License-Identifier: MIT
# Valida settings/data/coletores.json (CF18, #142, RNF06): o esquema da lista de coletores de dados que a pagina
# Privacidade mostra e que o leitor de estado (backend, depois do contrato do PR #192) vai executar. Cada comando e uma
# LISTA DE ARGUMENTOS, nunca um texto para o shell: o esquema recusa shell, lancador (env, sudo, xargs...) e nome de
# programa com caminho ou metacaractere. Uso: scripts/check-coletores.sh [arquivo]
set -eu

ARQUIVO="${1:-settings/data/coletores.json}"

command -v jq > /dev/null || { echo "check-coletores: precisa do jq" >&2; exit 2; }
[ -r "$ARQUIVO" ] || { echo "check-coletores: nao consegui ler $ARQUIVO" >&2; exit 2; }
jq -e . "$ARQUIVO" > /dev/null 2>&1 || { echo "check-coletores: JSON invalido em $ARQUIVO" >&2; exit 1; }

# Um erro por linha; nenhuma linha = arquivo valido.
erros="$(jq -r '
  def texto: type == "string" and length > 0;
  def lista_de_textos: type == "array" and length > 0 and all(.[]; texto);
  def sem_chaves_alem($permitidas; $onde):
    (keys - $permitidas)[] | "\($onde): chave desconhecida \"\(.)\"";

  # Comando sem shell: lista de argumentos.
  def argv_ok($onde):
    if (type == "array" and length > 0 and all(.[]; texto)) | not then
      "\($onde): argv deve ser uma lista nao vazia de textos"
    else
      (if (.[0] | test("^[a-z0-9][a-z0-9._-]*$")) | not then
         "\($onde): argv[0] deve ser so o nome do programa (sem caminho, espaco nem metacaractere)" else empty end),
      (if (.[0] | IN("sh", "bash", "dash", "zsh", "ksh", "fish", "csh", "tcsh", "busybox", "env", "eval", "exec", "xargs", "nohup", "sudo", "su", "pkexec", "doas")) then
         "\($onde): argv[0] nao pode ser shell nem lancador (\(.[0]))" else empty end),
      (if any(.[]; test("[\n\r\u0000]")) then "\($onde): argumento com quebra de linha ou NUL" else empty end),
      (if any(.[]; test("^[a-z][a-z0-9+.-]*://|^//"; "i")) then "\($onde): argumento com endereco de rede" else empty end),
      (if (.[0] | IN("kreadconfig6", "kwriteconfig6", "sed", "systemctl", "ubuntu-report", "pro")) | not then
         "\($onde): argv[0] fora da lista de programas permitidos (\(.[0])); incluir um programa novo exige revisao deste validador" else empty end),
      (if .[0] == "sed" and ((length == 5 and .[1] == "-i" and .[2] == "-e" and (.[3] | test("^s/[^/]+/[^/]*/$")) and (.[4] | startswith("/") and (contains("..") | not))) | not) then
         "\($onde): sed so no formato -i -e s/<padrao>/<troca>/ <caminho absoluto> (sem flags, que permitiriam executar comando ou gravar em outro arquivo)" else empty end)
    end;

  def locales($onde):
    if type != "object" then "\($onde): deve ter pt-BR e en-US"
    else
      sem_chaves_alem(["pt-BR", "en-US"]; $onde),
      (["pt-BR", "en-US"][] as $l | if (.[$l] | texto) then empty else "\($onde): falta o texto \($l)" end)
    end;

  def le_ok($onde):
    if type != "object" then "\($onde): read deve ser um objeto"
    else
      sem_chaves_alem(["argv", "file", "key", "separator", "fallbackFile", "on", "off", "missing"]; $onde),
      (if (has("argv") and has("file")) or ((has("argv") or has("file")) | not) then
         "\($onde): read tem argv OU file" else empty end),
      (if has("argv") then
         (.argv | argv_ok($onde + ".argv")),
         (if (has("key") or has("separator") or has("fallbackFile") or has("missing")) then
            "\($onde): key, separator, fallbackFile e missing so valem com file" else empty end)
       else empty end),
      (if has("file") then
         (if (.file | texto and startswith("/") and (contains("..") | not)) then empty else "\($onde): file deve ser caminho absoluto sem .." end),
         (if (.key | texto) then empty else "\($onde): file precisa de key" end),
         (if has("fallbackFile") and ((.fallbackFile | texto and startswith("/") and (contains("..") | not)) | not) then
            "\($onde): fallbackFile deve ser caminho absoluto sem .." else empty end),
         (if has("separator") and ((.separator | IN("=", ":")) | not) then "\($onde): separator deve ser = ou :" else empty end),
         (if has("missing") and ((.missing | IN("on", "off")) | not) then "\($onde): missing deve ser on ou off" else empty end)
       else empty end),
      (if (.on | lista_de_textos) | not then "\($onde): on deve ser uma lista nao vazia de textos" else empty end),
      (if (.off | lista_de_textos) | not then "\($onde): off deve ser uma lista nao vazia de textos" else empty end),
      (if ((.on | lista_de_textos) and (.off | lista_de_textos) and ((.on - (.on - .off)) | length) > 0) then
         "\($onde): on e off tem valor em comum (o estado ficaria ambiguo)" else empty end)
    end;

  def coletor($i):
    . as $c
    | (($c | if type == "object" then .id // "" else "" end) | if texto then . else "#\($i)" end) as $id
    | if ($c | type) != "object" then "coletor #\($i): deve ser um objeto"
      else
        sem_chaves_alem(["id", "name", "sends", "package", "page", "isoDefault", "needsAdmin", "read", "disable"]; $id),
        (if ($c.id | texto and test("^[a-z0-9]+(-[a-z0-9]+)*$")) then empty else "\($id): id deve ser minusculo com hifens" end),
        ($c.name | locales($id + ".name")),
        ($c.sends | locales($id + ".sends")),
        (if ($c.package | texto and test("^[a-z0-9][a-z0-9+.-]+$")) then empty else "\($id): package deve ser um nome de pacote" end),
        (if ($c | has("page")) and (($c.page | texto and test("^[a-z0-9]+(-[a-z0-9]+)*$")) | not) then "\($id): page deve ser um id de pagina" else empty end),
        (if ($c.isoDefault | IN("off", "absent")) then empty else "\($id): isoDefault deve ser off ou absent" end),
        (if ($c.needsAdmin | type) == "boolean" then empty else "\($id): needsAdmin deve ser true ou false" end),
        ($c.read | le_ok($id + ".read")),
        (if ($c.disable | type) != "object" then "\($id): disable deve ser um objeto"
         else
           ($c.disable | sem_chaves_alem(["argv"]; $id + ".disable")),
           ($c.disable.argv | argv_ok($id + ".disable.argv"))
         end)
      end;

  (if .version == 1 then empty else "version deve ser 1" end),
  (if (.collectors | type) == "array" and (.collectors | length) > 0 then empty else "collectors deve ser uma lista nao vazia" end),
  (if (.collectors | type) == "array" then
     (.collectors | to_entries[] | .value as $c | .key as $i | ($c | coletor($i))),
     ([.collectors[] | .id?] | group_by(.) | map(select(length > 1)) | .[] | "id repetido: \(.[0])")
   else empty end),
  ((keys - ["version", "collectors"])[] | "chave desconhecida na raiz: \(.)")
' "$ARQUIVO")"

if [ -n "$erros" ]; then
  echo "check-coletores: $ARQUIVO invalido:" >&2
  printf '%s\n' "$erros" | sed 's/^/  - /' >&2
  exit 1
fi
echo "check-coletores: ok ($(jq '.collectors | length' "$ARQUIVO") coletores)"
