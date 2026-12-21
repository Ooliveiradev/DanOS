#!/usr/bin/env bash
# Idioma e teclado do live escolhidos no menu de boot (#25, RNF07, ADR 0002).
#
# A base do Kubuntu tem uma entrada so ("Try or Install") e abre em ingles. Este script reescreve o menu do GRUB (BIOS e UEFI leem o
# mesmo /boot/grub/grub.cfg; a base nao tem isolinux) e o loopback.cfg para que:
#   1. a PRIMEIRA entrada (a padrao, a que o boot-test usa) suba em Portugues (Brasil) com teclado ABNT2:
#        locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br
#   2. logo depois venha uma copia dela em English (US) com teclado US:
#        locale=en_US.UTF-8 keyboard-configuration/layoutcode=us
#   3. as outras entradas da base (graficos seguros, OEM) subam em Portugues (Brasil), como a padrao.
# O casper le locale= (casper-bottom/14locales) e keyboard-configuration/layoutcode= (casper-bottom/19keyboard) da linha de comando
# do kernel e grava /etc/default/locale e /etc/default/keyboard do live; o Calamares parte do idioma e do teclado da sessao.
# Os parametros entram ANTES de `---`: o que vem depois e copiado para o sistema instalado, e la quem escolhe e o instalador.
#
# Uso:
#   scripts/locale-tree.sh apply <diretorio-da-arvore-da-iso>   reescreve o menu (idempotente)
#   scripts/locale-tree.sh check <diretorio-da-arvore-da-iso>   reprova se o menu nao tem as duas entradas
# O padrao e do dono: para mudar, troque os valores abaixo.
set -euo pipefail

PT_ARGS="locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br"
EN_ARGS="locale=en_US.UTF-8 keyboard-configuration/layoutcode=us"
PT_TITULO="Português do Brasil, teclado ABNT2"
EN_TITULO="English (US), US keyboard"

uso() { echo "uso: scripts/locale-tree.sh apply|check <diretorio-da-arvore>" >&2; exit 2; }
[ $# -eq 2 ] || uso
MODO="$1"
TREE="$2"
[ -d "$TREE" ] || { echo "ERRO: $TREE nao e um diretorio" >&2; exit 2; }

shopt -s nullglob
CFGS=("$TREE"/boot/grub/grub.cfg "$TREE"/boot/grub/loopback.cfg)
[ -f "$TREE/boot/grub/grub.cfg" ] || { echo "ERRO: falta $TREE/boot/grub/grub.cfg" >&2; exit 2; }

# Entradas que carregam o kernel do casper.
eh_casper='^[[:space:]]*linux[[:space:]]+/casper/vmlinuz'

aplicar() {
  local cfg="$1" tmp
  [ -f "$cfg" ] || return 0
  if grep -q 'locale=pt_BR' "$cfg"; then echo "idioma ja aplicado em ${cfg#"$TREE"/}"; return 0; fi
  tmp="$(mktemp)"
  awk -v PT="$PT_ARGS" -v EN="$EN_ARGS" -v TPT="$PT_TITULO" -v TEN="$EN_TITULO" '
    function emite(args, titulo,    i, linha) {
      for (i = 1; i <= n; i++) {
        linha = blk[i]
        if (i == 1 && titulo != "") sub(/"[[:space:]]*\{[[:space:]]*$/, " (" titulo ")\" {", linha)
        if (linha ~ /^[[:space:]]*linux[[:space:]]+\/casper\/vmlinuz/) sub(/[[:space:]]---/, " " args " ---", linha)
        print linha
      }
    }
    /^[[:space:]]*menuentry[[:space:]]/ && !dentro { dentro = 1; n = 0 }
    dentro {
      blk[++n] = $0
      if ($0 ~ /^[[:space:]]*linux[[:space:]]+\/casper\/vmlinuz/) casper = 1
      if ($0 ~ /^}[[:space:]]*$/) {
        if (casper && !feito) { emite(PT, TPT); emite(EN, TEN); feito = 1 }
        else if (casper) emite(PT, "")
        else for (i = 1; i <= n; i++) print blk[i]
        dentro = 0; casper = 0
      }
      next
    }
    { print }
  ' "$cfg" > "$tmp"
  cat "$tmp" > "$cfg"
  rm -f "$tmp"
  echo "idioma e teclado do live aplicados em ${cfg#"$TREE"/}"
}

conferir() {
  local cfg="$1" erros=0 linhas casper pt en
  [ -f "$cfg" ] || return 0
  linhas="$(grep -En "$eh_casper" "$cfg" || true)"
  casper="$(printf '%s\n' "$linhas" | grep -c . || true)"
  if [ "$casper" -lt 2 ]; then echo "ERRO: ${cfg#"$TREE"/}: menos de duas entradas do casper" >&2; erros=1; fi
  # Toda linha do casper leva locale= e layoutcode= antes de `---`.
  while IFS= read -r linha; do
    [ -n "$linha" ] || continue
    antes="${linha%%---*}"
    case "$antes" in *" locale="*" keyboard-configuration/layoutcode="*) ;; *)
      echo "ERRO: ${cfg#"$TREE"/}: linha sem locale= e layoutcode= antes de ---: $linha" >&2; erros=1 ;;
    esac
    case "$linha" in *---*) ;; *) echo "ERRO: ${cfg#"$TREE"/}: linha do casper sem ---: $linha" >&2; erros=1 ;; esac
  done <<< "$linhas"
  # A primeira entrada do casper e pt-BR com ABNT2 (a padrao), e existe uma em English (US).
  primeira="$(printf '%s\n' "$linhas" | head -n 1)"
  case "$primeira" in *"locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br"*) ;; *)
    echo "ERRO: ${cfg#"$TREE"/}: a primeira entrada nao e pt_BR com layout br: $primeira" >&2; erros=1 ;;
  esac
  pt="$(grep -c 'locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br' "$cfg" || true)"
  en="$(grep -c 'locale=en_US.UTF-8 keyboard-configuration/layoutcode=us' "$cfg" || true)"
  [ "$pt" -ge 1 ] || { echo "ERRO: ${cfg#"$TREE"/}: nenhuma entrada pt_BR/br" >&2; erros=1; }
  [ "$en" -eq 1 ] || { echo "ERRO: ${cfg#"$TREE"/}: esperava 1 entrada en_US/us, achei $en" >&2; erros=1; }
  grep -F "$PT_TITULO" "$cfg" | grep -Eq "^[[:space:]]*menuentry " || { echo "ERRO: ${cfg#"$TREE"/}: falta o titulo da entrada em Portugues" >&2; erros=1; }
  grep -F "$EN_TITULO" "$cfg" | grep -Eq "^[[:space:]]*menuentry " || { echo "ERRO: ${cfg#"$TREE"/}: falta o titulo da entrada em English" >&2; erros=1; }
  # O menu nao pode ter ficado sem chaves casadas.
  abre="$(grep -Ec '^[[:space:]]*menuentry[[:space:]].*\{[[:space:]]*$' "$cfg" || true)"
  fecha="$(grep -Ec '^}[[:space:]]*$' "$cfg" || true)"
  [ "$abre" -le "$fecha" ] || { echo "ERRO: ${cfg#"$TREE"/}: menuentry sem a chave de fechamento" >&2; erros=1; }
  return "$erros"
}

case "$MODO" in
  apply)
    for cfg in "${CFGS[@]}"; do aplicar "$cfg"; done
    conferir "$TREE/boot/grub/grub.cfg"
    ;;
  check)
    falhou=0
    for cfg in "${CFGS[@]}"; do conferir "$cfg" || falhou=1; done
    [ "$falhou" -eq 0 ] || exit 1
    echo "OK: o menu de boot oferece Portugues do Brasil (ABNT2, padrao) e English (US)"
    ;;
  *) uso ;;
esac
