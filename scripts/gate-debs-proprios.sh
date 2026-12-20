#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Portao dos .deb proprios na ISO (#138): roda DENTRO do chroot, em volta da instalacao dos .deb.
#   gate-debs-proprios.sh antes <arquivo>      grava a lista de pacotes instalados (antes dos .deb)
#   gate-debs-proprios.sh conferir <arquivo>   compara com a lista de agora e reprova (saida 1) se os .deb
#                                              puxaram pacote -dev (RNF02) ou unidade de sistema .socket
#                                              que abra porta de rede (RF34)
# Um terceiro argumento opcional troca o nome do que e conferido nas mensagens (padrao ".deb proprios"); a build o usa
# em volta dos hooks, que instalam o Firefox da Mozilla e as dependencias dele (#22).
# Teste: tests/iso/gate-debs.bats (dpkg-query e dpkg de mentira no PATH).
set -euo pipefail

MODO="${1:-}"
LISTA="${2:-}"
ORIGEM="${3:-.deb proprios}"
if [ -z "$MODO" ] || [ -z "$LISTA" ]; then
  echo "uso: gate-debs-proprios.sh antes|conferir <arquivo>" >&2
  exit 2
fi

# Pacotes com estado de instalacao (i*), um por linha, ordenados.
# shellcheck disable=SC2016  # ${db:Status-Abbrev} e ${Package} sao campos do dpkg-query, nao do shell.
instalados() { dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 ~ /^i/ {print $2}' | sort -u; }

# Porta de rede em uma unidade .socket: ListenStream/ListenDatagram/ListenSequentialPacket com numero de porta,
# com ou sem endereco (0.0.0.0:80, [::]:631). Caminho de soquete Unix (/run/x.sock, @nome) nao conta.
PORTA='^[[:space:]]*Listen(Stream|Datagram|SequentialPacket)[[:space:]]*=[[:space:]]*(\[[0-9a-fA-F:.]*\]:|[0-9.*]*:)?[0-9]+[[:space:]]*$'

case "$MODO" in
  antes)
    instalados > "$LISTA"
    echo "pacotes antes dos .deb proprios: $(wc -l < "$LISTA")"
    ;;
  conferir)
    [ -f "$LISTA" ] || { echo "ERRO: sem a lista de antes ($LISTA)" >&2; exit 2; }
    depois="$(mktemp)"
    trap 'rm -f "$depois"' EXIT
    instalados > "$depois"
    novos="$(comm -13 "$LISTA" "$depois")"
    echo "pacotes novos pelos $ORIGEM: $(printf '%s\n' "$novos" | grep -c . || true)"
    printf '%s\n' "$novos"
    erro=0
    dev="$(printf '%s\n' "$novos" | grep -E -- '-dev$' || true)"
    if [ -n "$dev" ]; then
      echo "ERRO: os $ORIGEM puxaram pacote -dev (RNF02):" >&2
      echo "$dev" >&2
      erro=1
    fi
    for pacote in $novos; do
      while IFS= read -r arq; do
        case "$arq" in
          */systemd/system/*.service | */systemd/system/*.socket) ;;
          *) continue ;;
        esac
        [ -f "$arq" ] || continue
        echo "unidade de sistema nova ($pacote): $arq"
        if grep -Eq "$PORTA" "$arq"; then
          echo "ERRO: $pacote abre porta de rede em $arq:" >&2
          grep -E "$PORTA" "$arq" >&2
          erro=1
        fi
      done < <(dpkg -L "$pacote" 2> /dev/null || true)
    done
    exit "$erro"
    ;;
  *)
    echo "modo invalido: $MODO" >&2
    exit 2
    ;;
esac
