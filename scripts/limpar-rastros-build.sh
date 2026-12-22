#!/bin/sh
# SPDX-License-Identifier: MIT
# Rastros da propria build que mudam a cada execucao e impedem a ISO bit a bit (#20, RNF05, R30-1).
# Roda DENTRO do chroot, como ultimo passo da personalizacao (scripts/build-iso.sh), depois de qualquer apt ou dpkg.
#
#  1. Registros do apt, do dpkg e do update-alternatives: esvaziados NO LUGAR (o arquivo continua, com o mesmo dono e modo).
#     Eles registram a instalacao feita pela build, nao a do usuario; o historico do sistema instalado comeca vazio. Quem
#     le o arquivo (a pagina de Atualizacoes) ve um historico vazio, nao um erro. Se faltar, e criado vazio com o dono e o
#     modo que o pacote usa (history.log, dpkg.log e alternatives.log: root:root 0644; term.log: root:adm 0640).
#  2. /var/cache/ldconfig/aux-cache: apagado. O ldconfig o recria na proxima execucao (o ld.so.cache, que o sistema le, nao muda);
#     nao ha custo no boot.
#  3. /var/lib/command-not-found/commands.db.metadata: apagado. Guarda a hora da atualizacao do banco; o apt (gancho do
#     command-not-found) o recria no proximo `apt update`. O banco commands.db continua e a sugestao de pacote funciona.
#  4. Caches do fontconfig (/var/cache/fontconfig/*-le64.cache-*): regerados de forma deterministica. O cache grava a data
#     (com nanossegundos) dos diretorios de fontes; os diretorios recebem SOURCE_DATE_EPOCH e o cache e refeito com
#     `fc-cache -f -s`. Como o mksquashfs -all-time poe a mesma data nos diretorios, o cache continua valido no sistema
#     (nao e preciso regera-lo no primeiro uso, nem a cada boot do live).
#
# Variaveis: SOURCE_DATE_EPOCH (obrigatoria, segundos Unix), DANOS_LIMPEZA_ROOT (so nos testes: raiz de mentira; sem ela, vale "/").
# Sai com 1 se um registro nao ficou vazio ou se faltar o cache do fontconfig (a build nao pode seguir sem a garantia).
set -eu

R="${DANOS_LIMPEZA_ROOT:-}"
erro() { echo "limpar-rastros-build: ERRO: $*" >&2; exit 1; }

case "${SOURCE_DATE_EPOCH:-}" in
  '' | *[!0-9]*) erro "SOURCE_DATE_EPOCH ausente ou invalido (${SOURCE_DATE_EPOCH:-vazio}); e a data do commit, definida pelo build-iso.sh" ;;
esac
export SOURCE_DATE_EPOCH

# --- 1. Registros: vazios, mesmo dono e modo --------------------------------------------------------------------------------
# arquivo:modo:dono:grupo
for item in \
  /var/log/apt/history.log:0644:root:root \
  /var/log/apt/term.log:0640:root:adm \
  /var/log/dpkg.log:0644:root:root \
  /var/log/alternatives.log:0644:root:root; do
  arq="$R${item%%:*}"
  resto="${item#*:}"
  modo="${resto%%:*}"
  resto="${resto#*:}"
  dono="${resto%%:*}"
  grupo="${resto#*:}"
  if [ -e "$arq" ]; then
    : > "$arq" # trunca no lugar: o inode, o dono e o modo ficam
  else
    mkdir -p "$(dirname "$arq")"
    : > "$arq"
    chmod "$modo" "$arq"
    # So root consegue (e so no chroot real) escolher o dono; nos testes o dono e o de quem roda.
    if [ -z "$R" ]; then chown "$dono:$grupo" "$arq"; fi
  fi
  [ ! -s "$arq" ] || erro "$arq nao ficou vazio"
done
# Copias antigas (rotacao): nao existem numa imagem nova, mas se existirem tambem registram a build.
rm -f "$R"/var/log/apt/history.log.* "$R"/var/log/apt/term.log.* "$R"/var/log/dpkg.log.* "$R"/var/log/alternatives.log.*

# --- 2 e 3. Caches e metadados que se regeneram ---------------------------------------------------------------------------------
rm -f "$R/var/cache/ldconfig/aux-cache"
rm -f "$R/var/lib/command-not-found/commands.db.metadata"

# --- 4. fontconfig determinístico ---------------------------------------------------------------------------------------------
if command -v fc-cache > /dev/null 2>&1; then
  fc_raiz=""
  [ -z "$R" ] || fc_raiz="-y $R"
  # Diretorios de fontes que o fontconfig conhece (a linha do -v e "/dir: ...").
  # shellcheck disable=SC2086 # fc_raiz sao opcoes separadas
  dirs="$(fc-cache -s -v $fc_raiz 2>&1 | sed -n 's|^\(/[^:]*\): .*|\1|p' | sort -u)"
  printf '%s\n' "$dirs" | while IFS= read -r d; do
    [ -n "$d" ] || continue
    [ -d "$R$d" ] || continue
    # Cada diretorio com fontes e seus subdiretorios: a data entra no cache de cada um.
    find "$R$d" -type d -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
  done
  # shellcheck disable=SC2086
  fc-cache -f -s $fc_raiz > /dev/null 2>&1 || erro "o fc-cache falhou"
  find "$R/var/cache/fontconfig" -name '*-le64.cache-*' 2> /dev/null | grep -q . \
    || erro "o fc-cache nao gerou nenhum cache em /var/cache/fontconfig"
  # O diretorio do cache tambem entra no squashfs com a data do commit (-all-time); nada a fazer aqui.
else
  # Sem o fontconfig nao ha cache a regerar (e nenhum a sobrar): remove qualquer um que exista.
  rm -f "$R"/var/cache/fontconfig/*-le64.cache-* 2> /dev/null || true
fi

echo "limpar-rastros-build: registros do apt, do dpkg e do alternatives vazios; aux-cache do ldconfig e metadado do command-not-found removidos; cache do fontconfig refeito com a data $SOURCE_DATE_EPOCH"
