#!/usr/bin/env bash
# Audita os workflows do GitHub Actions contra riscos de cadeia de suprimentos (#66).
#
# Verificacoes (cada achado mostra arquivo:linha):
#   1. toda `uses:` externa fixada por SHA de 40 hex, com a tag em comentario;
#   2. so actions permitidas (do GitHub e fsfe/reuse-action);
#   3. `permissions:` declarada no nivel do workflow;
#   4. `actions/checkout` com `persist-credentials: false`;
#   5. nenhum `${{ ... }}` dentro de `run:` (dado de evento entra por `env:`);
#   6. nenhum gatilho `pull_request_target`.
#
# Uso: scripts/audit-workflows.sh [DIRETORIO_OU_ARQUIVO ...]   (padrao: .github/workflows)
# Sai com 1 se houver achados. Limite conhecido: analise por linhas, nao um parser
# YAML completo; `run:` de varias linhas sem `|` ou `>` nao e inspecionado.
set -euo pipefail

alvos=("$@")
[ "${#alvos[@]}" -gt 0 ] || alvos=(.github/workflows)

arquivos=()
for alvo in "${alvos[@]}"; do
  if [ -d "$alvo" ]; then
    for f in "$alvo"/*.yml "$alvo"/*.yaml; do
      [ -f "$f" ] && arquivos+=("$f")
    done
  elif [ -f "$alvo" ]; then
    arquivos+=("$alvo")
  else
    echo "Caminho nao encontrado: $alvo" >&2
    exit 2
  fi
done
if [ "${#arquivos[@]}" -eq 0 ]; then
  echo "Nenhum workflow encontrado." >&2
  exit 2
fi

achados=0
for arq in "${arquivos[@]}"; do
  # shellcheck disable=SC2016  # o programa awk usa $ e ${{ literais, de proposito.
  saida="$(awk -v arq="$arq" '
    function indent(s) { match(s, /^ */); return RLENGTH }
    function codigo(s) { return s !~ /^[ \t]*(#.*)?$/ }
    function achado(n, msg) { printf "%s:%d: %s\n", arq, n, msg }
    function sha_ok(ref,   r) {
      r = substr(ref, index(ref, "@") + 1)
      return index(ref, "@") > 0 && length(r) == 40 && r ~ /^[0-9a-f]+$/
    }
    function fecha_checkout() {
      if (em_checkout && !persist_ok)
        achado(checkout_linha, "`actions/checkout` sem `persist-credentials: false`")
      em_checkout = 0
    }
    { linhas[NR] = $0 }
    END {
      tem_perm = 0
      for (i = 1; i <= NR; i++) if (linhas[i] ~ /^permissions:/) tem_perm = 1
      if (!tem_perm) achado(1, "falta `permissions:` no nivel do workflow (use `contents: read`)")

      em_checkout = 0; em_run = 0
      for (i = 1; i <= NR; i++) {
        l = linhas[i]
        cod = codigo(l)

        if (em_checkout && cod && indent(l) < chave_checkout) fecha_checkout()
        if (em_checkout && l ~ /^[ ]*persist-credentials:[ ]*false[ ]*(#.*)?$/) persist_ok = 1
        if (em_run && cod && indent(l) <= chave_run) em_run = 0
        if (em_run && index(l, "${{")) achado(i, "`${{ ... }}` dentro de `run:`; passe o valor por `env:` e use a variavel do shell")

        if (l ~ /^[ ]*pull_request_target[ ]*:/ || l ~ /^on:.*pull_request_target/)
          achado(i, "gatilho `pull_request_target` e proibido (executa codigo de PR com segredos)")

        if (l ~ /^[ ]*(-[ ]+)?uses:[ ]*[^ ]/) {
          chave = indent(l); if (l ~ /^[ ]*-[ ]/) chave += 2
          ref = l; sub(/^[ ]*(-[ ]+)?uses:[ ]*/, "", ref)
          resto = ref; sub(/^[^ ]+/, "", resto); sub(/[ ].*$/, "", ref)
          if (ref !~ /^\.\//) {
            if (!sha_ok(ref) || resto !~ /^[ ]+#[ ]*[^ ]/)
              achado(i, "`" ref "` nao esta fixada por SHA de 40 caracteres com tag em comentario")
            nome = ref; sub(/@.*$/, "", nome)
            if (nome !~ /^(actions|github)\// && nome != "fsfe/reuse-action")
              achado(i, "action `" nome "` fora da lista de permitidas (veja CONTRIBUTING.md)")
            if (nome == "actions/checkout") {
              fecha_checkout()
              em_checkout = 1; persist_ok = 0; chave_checkout = chave; checkout_linha = i
            }
          }
          continue
        }

        if (l ~ /^[ ]*(-[ ]+)?run:/) {
          chave_run = indent(l); if (l ~ /^[ ]*-[ ]/) chave_run += 2
          valor = l; sub(/^[ ]*(-[ ]+)?run:[ ]*/, "", valor)
          if (index(valor, "${{")) achado(i, "`${{ ... }}` dentro de `run:`; passe o valor por `env:` e use a variavel do shell")
          em_run = (valor ~ /^[|>]/)
        }
      }
      fecha_checkout()
    }
  ' "$arq")"
  if [ -n "$saida" ]; then
    echo "$saida"
    achados=$((achados + $(echo "$saida" | wc -l)))
  fi
done

if [ "$achados" -gt 0 ]; then
  echo
  echo "$achados achado(s) em ${#arquivos[@]} workflow(s)."
  exit 1
fi
echo "OK: ${#arquivos[@]} workflow(s) sem achados."
