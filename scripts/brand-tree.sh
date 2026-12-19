#!/usr/bin/env bash
# Troca a marca Ubuntu/Kubuntu pelo nome do DanOS, em texto simples, na arvore da ISO
# (menu do GRUB e do isolinux, .disk/, README.diskdefines). #11, ADR 0002 condicao 1.
#
# Uso: scripts/brand-tree.sh <diretorio-da-arvore-da-iso> [versao]
# Nao toca em caminhos nem em arquivos que o boot procura; nos parametros do kernel so acrescenta
# hostname= e username= do casper (veja abaixo)
# (`/.disk/info` continua existindo: o GRUB da base o usa para achar a midia).
# Sem logo e sem arte: so texto. O nome vem de iso/branding.conf.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TREE="${1:?uso: brand-tree.sh <diretorio-da-arvore> [versao]}"
VERSION="${2:-${DANOS_VERSION:-dev}}"
# shellcheck source=/dev/null
. "${DANOS_BRANDING_CONF:-$ROOT/iso/branding.conf}"

[ -d "$TREE" ] || { echo "ERRO: $TREE nao e um diretorio" >&2; exit 2; }

# So linhas de texto de menu: o titulo das entradas e dos rotulos, nunca caminhos.
MENU_RE='^[[:space:]]*(menuentry|submenu|echo)[[:space:]]|^[[:space:]]*(menu[[:space:]]+(label|title)|label|say)[[:space:]]'
trocados=0
shopt -s nullglob
for cfg in "$TREE"/boot/grub/*.cfg "$TREE"/isolinux/*.cfg "$TREE"/syslinux/*.cfg; do
  if sed -E -i.bak "/$MENU_RE/I s/(Kubuntu|Ubuntu)/$DANOS_NAME/g" "$cfg"; then
    if ! cmp -s "$cfg" "$cfg.bak"; then trocados=$((trocados + 1)); echo "marca trocada em ${cfg#"$TREE"/}"; fi
    rm -f "$cfg.bak"
  fi
done
shopt -u nullglob

# Nome de maquina e usuario da sessao live: o casper le /etc/casper.conf de DENTRO do initrd
# (que vem da base sem mudanca), entao o squashfs nao basta. Os parametros hostname= e
# username= do casper valem no boot. So nas linhas que carregam o kernel do casper.
for cfg in "$TREE"/boot/grub/*.cfg "$TREE"/isolinux/*.cfg "$TREE"/syslinux/*.cfg; do
  [ -f "$cfg" ] || continue
  if grep -q 'hostname=' "$cfg"; then continue; fi
  sed -E -i \
    -e "/^[[:space:]]*linux[[:space:]]+\/casper\/vmlinuz/ s/[[:space:]]---/ hostname=$DANOS_HOSTNAME username=$DANOS_LIVE_USER ---/" \
    -e "/^[[:space:]]*append[[:space:]].*initrd=\/casper\// s/[[:space:]]---/ hostname=$DANOS_HOSTNAME username=$DANOS_LIVE_USER ---/" \
    "$cfg"
done

# Identificacao do disco.
if [ -d "$TREE/.disk" ]; then
  printf '%s %s - Release amd64 (%s)\n' "$DANOS_NAME" "$VERSION" "$(date -u +%Y%m%d)" > "$TREE/.disk/info"
  echo "marca trocada em .disk/info"
  if [ -e "$TREE/.disk/release_notes_url" ]; then
    printf '%s\n' "$DANOS_RELEASE_NOTES_URL" > "$TREE/.disk/release_notes_url"
  fi
fi
if [ -f "$TREE/README.diskdefines" ]; then
  sed -E -i "s|^(#define[[:space:]]+DISKNAME[[:space:]]+).*|\\1$DANOS_NAME $VERSION - Release amd64|" "$TREE/README.diskdefines"
  echo "marca trocada em README.diskdefines"
fi

# Aviso legal junto da ISO (TRADEMARKS.md: baseado em Ubuntu, sem afiliacao a Canonical).
if [ -f "$ROOT/TRADEMARKS.md" ]; then cp "$ROOT/TRADEMARKS.md" "$TREE/TRADEMARKS.md"; fi
echo "OK: marca em texto aplicada em $TREE ($trocados arquivo(s) de menu alterado(s))"
