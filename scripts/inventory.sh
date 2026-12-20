#!/usr/bin/env bash
# Inventario do Plasma leve (RNF01, #23): os 40 maiores pacotes instalados, o que sobe no login e a conferencia dos processos
# que nao podem rodar (baloo_file, akonadi*, kdeconnectd). Saida em Markdown.
#
# Uso:
#   scripts/inventory.sh rootfs <diretorio>   rootfs descompactado (build da ISO; sem root): pacotes pelo dpkg do rootfs e
#                                             o que SOBE no login (autostart do XDG e unidades de usuario habilitadas)
#   scripts/inventory.sh sessao               sistema em execucao, depois do login: pacotes, unidades de usuario ativas e processos
# Variavel opcional: DANOS_INVENTARIO_TOP (padrao 40).
set -euo pipefail

TOP="${DANOS_INVENTARIO_TOP:-40}"
MODO="${1:-}"
PROIBIDOS_PROC='baloo_file|akonadi|kdeconnectd'

uso() { echo "uso: inventory.sh rootfs <diretorio> | inventory.sh sessao" >&2; exit 2; }

# Os $TOP maiores pacotes: tamanho instalado (KiB, campo Installed-Size) e nome.
maiores() {
  local admin="$1"
  # shellcheck disable=SC2016  # ${Installed-Size} e ${Package} sao campos do dpkg-query.
  dpkg-query --admindir="$admin" -W -f='${Installed-Size}\t${Package}\n' | sort -rn \
    | awk -F'\t' -v top="$TOP" 'BEGIN { print "| # | Pacote | Instalado (MiB) |"; print "|---|---|---|" } NR <= top { printf "| %d | `%s` | %.1f |\n", NR, $2, $1 / 1024 }'
}

total_pacotes() { dpkg-query --admindir="$1" -W -f='${db:Status-Abbrev}\n' | grep -c '^ii' || true; }

case "$MODO" in
  rootfs)
    R="${2:-}"
    [ -d "$R/var/lib/dpkg" ] || { echo "ERRO: $R nao e um rootfs (sem var/lib/dpkg)" >&2; exit 2; }
    echo "## Inventario do rootfs"
    echo
    echo "Pacotes instalados: $(total_pacotes "$R/var/lib/dpkg")"
    echo
    echo "### Os $TOP maiores pacotes"
    echo
    maiores "$R/var/lib/dpkg"
    echo
    echo "### Lancadores no autostart do XDG (sobem no login)"
    echo
    for f in "$R"/etc/xdg/autostart/*.desktop; do
      [ -e "$f" ] || continue
      printf -- "- \`%s\`" "$(basename "$f")"
      if grep -qiE '^(Hidden|NoDisplay)=true' "$f"; then printf ' (oculto)'; fi
      printf '\n'
    done
    echo
    echo "### Unidades de usuario habilitadas (*.wants)"
    echo
    for d in "$R"/usr/lib/systemd/user/*.wants "$R"/etc/systemd/user/*.wants; do
      [ -d "$d" ] || continue
      for u in "$d"/*; do
        [ -e "$u" ] || [ -L "$u" ] || continue
        printf -- "- \`%s\` (em \`%s\`)\n" "$(basename "$u")" "$(basename "$d")"
      done
    done
    ;;
  sessao)
    echo "## Inventario da sessao"
    echo
    echo "Pacotes instalados: $(total_pacotes /var/lib/dpkg)"
    echo
    echo "### Os $TOP maiores pacotes"
    echo
    maiores /var/lib/dpkg
    echo
    echo "### Unidades de usuario ativas"
    echo
    echo '```'
    systemctl --user list-units --type=service --state=active --no-legend --plain 2> /dev/null | awk '{print $1}' || true
    echo '```'
    echo
    echo "### Processos que nao podem estar rodando"
    echo
    # comm tem ate 15 caracteres; o grep cobre o prefixo akonadi*.
    achados="$(ps -eo comm= | awk -v re="^($PROIBIDOS_PROC)" '$0 ~ re' | sort -u || true)"
    if [ -n "$achados" ]; then
      echo "REPROVADO. Rodando:"
      echo
      echo '```'
      echo "$achados"
      echo '```'
      exit 1
    fi
    echo "Nenhum (baloo_file, akonadi*, kdeconnectd): aprovado."
    ;;
  *) uso ;;
esac