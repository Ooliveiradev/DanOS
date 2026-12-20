#!/usr/bin/env bash
# Confere que a ISO e o sistema do DanOS nao mostram as marcas Ubuntu/Kubuntu em texto
# (#11, ADR 0002 condicao 1) e que o nome do DanOS aparece no lugar. As licencas, o aviso
# de marcas (TRADEMARKS.md) e o ID_LIKE/UBUNTU_CODENAME do os-release sao permitidos.
#
# Uso:
#   scripts/check-brand.sh rootfs <diretorio-do-rootfs>   textos do sistema (os-release etc.)
#   scripts/check-brand.sh tree <diretorio-da-arvore>     menu do GRUB/isolinux e .disk/
#   scripts/check-brand.sh volume "<rotulo>"              rotulo (volume id) da ISO
#   scripts/check-brand.sh iso <arquivo.iso>              arvore e rotulo da ISO pronta (xorriso)
# Codigos: 0 limpo, 1 marca proibida ou nome do DanOS ausente, 2 uso errado ou arquivo ausente.
# Arte (imagens com Ubuntu no nome) so e listada como PENDENTE (#40): nao reprova.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "${DANOS_BRANDING_CONF:-$ROOT/iso/branding.conf}"

# Marcas proibidas (sem diferenciar maiusculas): "ubuntu" casa tambem "kubuntu".
PROIBIDO_RE='ubuntu'
# Linhas permitidas: comentarios, relacao de origem do os-release e do Sobre (Variant=Base: Kubuntu <versao>, CF20), componentName e
# bootloaderEntryName do Calamares (nome de pasta e id da entrada EFI, nao aparecem na tela;
# #46), nome de fonte (font.family) e, no QML, o nome de arquivo das imagens do slideshow
# (source: "...png"; a arte em si e da #40).
PERMITIDO_RE='[[:space:]]*#|(ID_LIKE|UBUNTU_CODENAME)=|Variant=Base: Kubuntu [0-9.]+( LTS)?$|[[:space:]]*(componentName|bootloaderEntryName):|.*font[.-]?family|[[:space:]]*source:[[:space:]]*"[^"]*[.](png|jpe?g|svg|webp)"'

falhas=0
falha() { echo "$*"; falhas=$((falhas + 1)); }
usage() { sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2; exit 2; }

# varrer <base> <arquivo-relativo>...: reprova cada linha com marca (exceto as permitidas).
varrer() {
  local base="$1" rel f achado; shift
  for rel in "$@"; do
    f="$base/$rel"
    [ -f "$f" ] || continue
    achado="$(grep -inE -- "$PROIBIDO_RE" "$f" | grep -vE -- "^[0-9]+:($PERMITIDO_RE)" || true)"
    if [ -n "$achado" ]; then
      while IFS= read -r l; do falha "PROIBIDO: $rel:$l"; done <<< "$achado"
    fi
  done
}

exige() { # exige <base> <arquivo> <regex> <descricao>
  if [ ! -f "$1/$2" ]; then falha "AUSENTE: $2 ($4)"; return; fi
  if ! grep -qE -- "$3" "$1/$2"; then falha "SEM O NOME: $2 nao mostra $DANOS_NAME ($4)"; fi
}

lista_arquivos() { # lista_arquivos <base> <dir-relativo> <padrao-find>...: caminhos relativos
  local base="$1" dir="$2"; shift 2
  [ -d "$base/$dir" ] || return 0
  (cd "$base" && find "$dir" -type f \( "$@" \) | sort)
}

pendentes_arte() { # arte com Ubuntu no nome: so informa
  local base="$1" d
  for d in usr/share/plymouth/themes usr/share/sddm/themes usr/share/wallpapers usr/share/calamares/branding etc/calamares/branding; do
    [ -d "$base/$d" ] || continue
    (cd "$base" && find "$d" -maxdepth 1 -iname '*ubuntu*' | sort) | while IFS= read -r a; do
      echo "PENDENTE (arte, #40): /$a"
    done
  done
}

checar_rootfs() {
  local base="$1" f
  [ -e "$base/etc/os-release" ] || { echo "ERRO: $base/etc/os-release nao existe" >&2; exit 2; }
  local fixos=(usr/lib/os-release etc/os-release etc/lsb-release etc/issue etc/issue.net
               etc/hostname etc/hosts etc/casper.conf etc/xdg/kcm-about-distrorc
               etc/update-motd.d/10-help-text)
  varrer "$base" "${fixos[@]}"
  while IFS= read -r f; do
    [ -n "$f" ] && varrer "$base" "$f"
  done < <({ lista_arquivos "$base" etc/calamares -name branding.desc -o -name '*.qml'
             lista_arquivos "$base" usr/share/calamares -name branding.desc -o -name '*.qml'; })
  # Atalhos e sessoes: so as chaves de texto visivel (Exec, Icon e caminhos podem citar a base).
  while IFS= read -r l; do falha "$l"; done < <(
    { lista_arquivos "$base" usr/share/applications -name '*.desktop'
      lista_arquivos "$base" usr/share/wayland-sessions -name '*.desktop'
      lista_arquivos "$base" usr/share/xsessions -name '*.desktop'; } | while IFS= read -r f; do
      grep -n -- '' "$base/$f" | grep -iE '^[0-9]+:(Name|GenericName|Comment)(\[[^]]*\])?=.*ubuntu' \
        | sed "s|^|PROIBIDO: $f:|" || true
    done)
  # Tela de boas-vindas do Kubuntu (texto compilado no binario): removida por decisao do dono.
  if [ -e "$base/usr/bin/kubuntu-installer-prompt" ]; then
    falha "PROIBIDO: usr/bin/kubuntu-installer-prompt (tela Try/Install Kubuntu; deve sair pela purge.list)"
  fi
  # Area de trabalho do live: nenhum atalho para sites de outros projetos. Por nome (pega links
  # simbolicos, que o grep -r nao segue) e por conteudo (arquivos regulares).
  if [ -d "$base/etc/skel/Desktop" ]; then
    while IFS= read -r l; do falha "PROIBIDO: atalho na area de trabalho para outro projeto: $l"; done < <(
      { (cd "$base" && find etc/skel/Desktop -mindepth 1 \( -iname '*kubuntu*' -o -iname '*kfocus*' -o -iname '*ubuntu*' \))
        grep -rlisE 'kubuntu\.org|kfocus\.org|ubuntu\.com' "$base/etc/skel/Desktop" 2> /dev/null | sed "s|^$base/||"
      } | sort -u || true)
  fi
  # O instalador continua no menu, com o nome do DanOS.
  exige "$base" usr/share/applications/kubuntu-calamares.desktop "^Name=Install $DANOS_NAME\$" "atalho do instalador"
  exige "$base" etc/os-release "^NAME=\"?$DANOS_NAME\"?\$" "os-release NAME"
  exige "$base" etc/os-release "^PRETTY_NAME=\"?$DANOS_NAME" "os-release PRETTY_NAME"
  exige "$base" etc/os-release '^ID_LIKE=.*ubuntu' "os-release ID_LIKE mantem ubuntu"
  exige "$base" etc/lsb-release "^DISTRIB_ID=$DANOS_NAME\$" "lsb-release"
  exige "$base" etc/hostname "^$DANOS_HOSTNAME\$" "nome de maquina padrao"
  pendentes_arte "$base"
}

checar_arvore() {
  local base="$1" f achou=0
  varrer "$base" .disk/info .disk/release_notes_url README.diskdefines
  # Os padroes sao relativos a $base (nao ao diretorio atual).
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    achou=1
    varrer "$base" "$f"
  done < <(lista_arquivos "$base" boot/grub -name '*.cfg'; lista_arquivos "$base" isolinux -name '*.cfg'
           lista_arquivos "$base" syslinux -name '*.cfg')
  [ "$achou" -eq 1 ] || { echo "ERRO: nenhum menu de boot (boot/grub/*.cfg) em $base" >&2; exit 2; }
  exige "$base" boot/grub/grub.cfg "^[[:space:]]*menuentry .*$DANOS_NAME" "titulo do menu do GRUB"
  exige "$base" .disk/info "^$DANOS_NAME " ".disk/info"
}

checar_volume() {
  local v="$1"
  if [ -z "$v" ]; then falha "AUSENTE: rotulo do volume vazio"; return; fi
  if printf '%s' "$v" | grep -qiE -- "$PROIBIDO_RE"; then falha "PROIBIDO: rotulo do volume: $v"; fi
  case "$v" in "$DANOS_NAME"*) ;; *) falha "SEM O NOME: rotulo do volume deve comecar com $DANOS_NAME: $v" ;; esac
}

modo="${1:-}"
[ -n "$modo" ] || usage
case "$modo" in
  rootfs) [ -d "${2:-}" ] || usage; checar_rootfs "$2" ;;
  tree)   [ -d "${2:-}" ] || usage; checar_arvore "$2" ;;
  volume) [ $# -eq 2 ] || usage; checar_volume "$2" ;;
  iso)
    [ -f "${2:-}" ] || usage
    command -v xorriso > /dev/null 2>&1 || { echo "ERRO: falta o xorriso" >&2; exit 2; }
    tmp="$(mktemp -d "${TMPDIR:-/tmp}/danos-brand.XXXXXX")"
    trap 'rm -rf "$tmp"' EXIT
    # Itens ausentes na ISO nao derrubam a extracao: a checagem da arvore exige o essencial.
    xorriso -abort_on NEVER -osirrox on -indev "$2" \
      -extract /boot/grub "$tmp/boot/grub" -extract /isolinux "$tmp/isolinux" \
      -extract /.disk "$tmp/.disk" -extract /README.diskdefines "$tmp/README.diskdefines" \
      > "$tmp/xorriso.log" 2>&1 || true
    chmod -R u+rw "$tmp" 2> /dev/null || true
    checar_arvore "$tmp"
    volume="$(xorriso -indev "$2" -pvd_info 2>&1 | sed -n 's/^Volume Id *: *//p' | head -n 1)"
    checar_volume "$volume"
    ;;
  *) usage ;;
esac

if [ "$falhas" -gt 0 ]; then
  echo "ERRO: $falhas problema(s) de marca. Veja iso/branding.conf, scripts/brand-tree.sh e o hook 0130-marca." >&2
  exit 1
fi
echo "OK: sem marca Ubuntu/Kubuntu em texto ($modo)."
