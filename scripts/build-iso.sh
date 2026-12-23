#!/usr/bin/env bash
# Gera a ISO do DanOS remasterizando a ISO oficial do Kubuntu (RF01, RNF05; ADR 0002, O3).
#
# Etapas: baixa a ISO base e confere o SHA-256 (iso/base.conf), extrai o squashfs, entra
# em chroot para remover pacotes (iso/config/purge.list), instalar os das listas
# (iso/config/package-lists/), copiar iso/config/includes.chroot/ e rodar os hooks,
# recomprime o squashfs e monta a ISO com as opcoes de boot da base (BIOS e UEFI).
#
# Build pesada (baixa ~5 GiB, usa ~25 GiB de disco e leva cerca de 15 minutos): so no CI.
# Rodar na sua maquina exige DANOS_ALLOW_LOCAL=1 e usa sudo (mount, chroot).
#
# Variaveis opcionais:
#   DANOS_VERSION          versao no nome da ISO (padrao: dev)
#   DANOS_OUT_DIR          onde ficam a ISO e os relatorios (padrao: .build)
#   DANOS_WORK_DIR         diretorio de trabalho, precisa de ~25 GiB (padrao: .build/work)
#   DANOS_DEBS_DIR         pasta com os .deb do CI (danos-appearance-kcm, danos-settings e danos-theme), do mesmo commit da ISO (#138)
#   DANOS_BUILD_TEST_ISO   1 gera tambem .build/test/danos-boot-test.iso (so para o teste de boot)
#   DANOS_ALLOW_LOCAL      1 permite rodar fora do CI
#   SOURCE_DATE_EPOCH      instante (segundos Unix) dos carimbos de data da ISO e do squashfs (padrao: data do commit HEAD).
#                          O CI manda a data do commit da PR, e nao a do commit de merge (#20)
#   DANOS_COMMIT           commit gravado em danos-<versao>-fontes.txt (padrao: git rev-parse HEAD; o CI manda o commit da PR)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "$ROOT/iso/base.conf"
# shellcheck source=/dev/null
. "$ROOT/iso/branding.conf"

OUT_DIR="${DANOS_OUT_DIR:-$ROOT/.build}"
WORK="${DANOS_WORK_DIR:-$OUT_DIR/work}"
VERSION="${DANOS_VERSION:-dev}"
ISO_NAME="danos-$VERSION-amd64.iso"
# Rotulo do volume (ISO 9660: ate 32 caracteres): nome do DanOS, sem marca Ubuntu/Kubuntu.
# O boot nao depende do rotulo (casper acha a midia por /casper); o boot-test confirma.
VOLUME_ID="$(printf '%s %s amd64' "$DANOS_NAME" "$VERSION" | cut -c1-32)"
CONFIG="$ROOT/iso/config"
# Pacotes proprios (#138, #19): construidos pelo CI no mesmo commit (scripts/build-kcm.sh, build-settings.sh e build-debs.sh),
# fora do indice do Ubuntu. Entram no chroot por caminho de arquivo, para o apt resolver o Depends.
DEBS_DIR="${DANOS_DEBS_DIR:-}"
PACOTES_PROPRIOS=(danos-appearance-kcm danos-settings danos-theme)
# RNF02: ISO menor que 3,5 GiB (3,5 * 1024^3 bytes).
LIMITE_ISO=3758096384

log() { printf '\n==== %s ====\n' "$*"; }
die() { echo "ERRO: $*" >&2; exit 1; }

if [ "${CI:-}" != "true" ] && [ "${DANOS_ALLOW_LOCAL:-}" != "1" ]; then
  die "esta build e pesada (download de ~5 GiB, ~25 GiB de disco, mount e chroot) e roda so no CI (workflow build-iso). Para rodar aqui mesmo assim, defina DANOS_ALLOW_LOCAL=1."
fi

# Build reproduzivel (#20, RNF05): o instante dos carimbos de data vem do commit, nunca do relogio. O mksquashfs e o xorriso
# tambem leem SOURCE_DATE_EPOCH do ambiente; os tempos do squashfs vao por opcao e a data dos arquivos da arvore da ISO
# e ajustada em montar_iso.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
  SOURCE_DATE_EPOCH="$(git -C "$ROOT" log -1 --format=%ct 2> /dev/null || true)"
fi
case "$SOURCE_DATE_EPOCH" in
  '' | *[!0-9]*) die "SOURCE_DATE_EPOCH ausente ou invalido ('${SOURCE_DATE_EPOCH:-}'). Defina-o com a data do commit (git log -1 --format=%ct) ou rode dentro do repositorio git" ;;
esac
export SOURCE_DATE_EPOCH
[[ "$SNAPSHOT_ID" =~ ^[0-9]{8}T[0-9]{6}Z$ ]] || die "SNAPSHOT_ID '$SNAPSHOT_ID' invalido em iso/base.conf (formato AAAAMMDDTHHMMSSZ)"
[[ "$MOZILLA_FIREFOX_VERSION" =~ ^[0-9][0-9A-Za-z.+~-]*$ ]] || die "MOZILLA_FIREFOX_VERSION ausente ou invalido em iso/base.conf (ex.: 162.0.2~build1)"

if [ "$(id -u)" -eq 0 ]; then SUDO=(); else SUDO=(sudo); fi

# Acha o .deb de cada pacote proprio (um so por nome) e guarda o caminho em DEB_FILES.
DEB_FILES=()
achar_debs() {
  local pkg achados
  { [ -n "$DEBS_DIR" ] && [ -d "$DEBS_DIR" ]; } || die "defina DANOS_DEBS_DIR com os .deb de ${PACOTES_PROPRIOS[*]} (o CI os constroi no workflow build-iso)"
  for pkg in "${PACOTES_PROPRIOS[@]}"; do
    mapfile -t achados < <(find "$DEBS_DIR" -type f -name "${pkg}_*.deb" | sort)
    [ "${#achados[@]}" -eq 1 ] || die "esperava 1 .deb de $pkg em $DEBS_DIR, achei ${#achados[@]}"
    DEB_FILES+=("$(cd "$(dirname "${achados[0]}")" && pwd)/$(basename "${achados[0]}")")
  done
}
missing=()
for cmd in curl gpg sha256sum xorriso unsquashfs mksquashfs; do
  command -v "$cmd" > /dev/null 2>&1 || missing+=("$cmd")
done
if [ "${#missing[@]}" -gt 0 ]; then
  die "faltam ferramentas: ${missing[*]}. No Ubuntu: sudo apt-get install xorriso squashfs-tools curl gnupg"
fi

declare -A TEMPO=()
MIN_LIVRE=""
fase_inicio() { FASE="$1"; FASE_T0=$SECONDS; log "$1"; }
fase_fim() { TEMPO["$FASE"]=$((SECONDS - FASE_T0)); echo "[$FASE: ${TEMPO[$FASE]} s]"; medir_disco; }
medir_disco() {
  local livre
  livre="$(df --output=avail -B1 "$WORK" | tail -n 1 | tr -d ' ')"
  if [ -z "$MIN_LIVRE" ] || [ "$livre" -lt "$MIN_LIVRE" ]; then MIN_LIVRE="$livre"; fi
}
gib() { awk -v b="$1" 'BEGIN { printf "%.2f GiB", b / 1073741824 }'; }

mount_chroot() {
  local r="$1"
  "${SUDO[@]}" mount --bind /dev "$r/dev"
  "${SUDO[@]}" mount --bind /dev/pts "$r/dev/pts"
  "${SUDO[@]}" mount -t proc proc "$r/proc"
  "${SUDO[@]}" mount -t sysfs sys "$r/sys"
  "${SUDO[@]}" mount -t tmpfs tmpfs "$r/run"
}

umount_chroot() {
  local r="$1" m
  for m in run sys proc dev/pts dev; do
    if mountpoint -q "$r/$m" 2> /dev/null; then "${SUDO[@]}" umount -lf "$r/$m" || true; fi
  done
}

# Nunca apaga o rootfs enquanto houver algo montado dentro dele (o rm -rf atravessaria /dev).
remove_rootfs() {
  local m
  for m in run sys proc dev/pts dev; do
    if mountpoint -q "$WORK/rootfs/$m" 2> /dev/null; then die "$WORK/rootfs/$m ainda montado; recusando apagar o rootfs"; fi
  done
  "${SUDO[@]}" rm -rf "$WORK/rootfs"
}

# Executado DENTRO do chroot do rootfs (copiado com `declare -f`). Le /tmp/danos/.
# shellcheck disable=SC2016  # ${Package} etc. sao campos do dpkg-query, nao do shell.
chroot_customize() {
  export DEBIAN_FRONTEND=noninteractive
  local kernels_antes kernels_depois linha pacote hook lista
  local remover=() instalar=()
  kernels_antes="$(dpkg-query -W -f='${Package} ${Version}\n' 'linux-image-*' 2> /dev/null | sort || true)"
  echo "pacotes antes: $(dpkg-query -W | wc -l)"

  # A ISO traz o proprio disco como fonte do apt (file:/cdrom), que nao existe no build.
  # Tira essas entradas do caminho (copia em .danos-bak) e restaura no fim.
  for f in /etc/apt/sources.list /etc/apt/sources.list.d/*; do
    [ -f "$f" ] || continue
    grep -q 'cdrom' "$f" || continue
    echo "fonte do apt com cdrom: $f"
    cp -a "$f" "$f.danos-bak"
    case "$f" in
      *.sources) awk -v RS= -v ORS="\n\n" '!/cdrom/' "$f.danos-bak" > "$f" ;;
      *) grep -v 'cdrom' "$f.danos-bak" > "$f" || true ;;
    esac
  done
  echo "fontes do apt usadas:"
  grep -rhE '^(deb |URIs:|Suites:)' /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list 2> /dev/null || true
  # Entradas fixas (#20): instantaneo do arquivo do Ubuntu (so nesta build) e versao do Firefox (lida pelo hook 0105).
  # shellcheck source=/dev/null
  . /tmp/danos/repro.env
  export DANOS_FIREFOX_VERSION
  printf 'APT::Snapshot "%s";\n' "$DANOS_SNAPSHOT_ID" > /etc/apt/apt.conf.d/50danos-snapshot
  apt-get update -qq
  # O apt-get update segue em frente se um indice nao baixa: confere que o indice do Ubuntu veio do instantaneo (o nome do
  # arquivo em /var/lib/apt/lists leva o host e o ID).
  if ! compgen -G "/var/lib/apt/lists/snapshot.ubuntu.com_ubuntu_${DANOS_SNAPSHOT_ID}_*" > /dev/null; then
    echo "ERRO: o apt nao leu o instantaneo $DANOS_SNAPSHOT_ID de snapshot.ubuntu.com. Confira SNAPSHOT_ID em iso/base.conf (formato AAAAMMDDTHHMMSSZ, o servico guarda ao menos 2 anos) e a rede; indices lidos:" >&2
    ls /var/lib/apt/lists/ >&2
    return 1
  fi
  echo "instantaneo do Ubuntu: $DANOS_SNAPSHOT_ID"

  # Remocao: so o que esta instalado (nomes ou padroes de purge.list).
  while IFS= read -r linha || [ -n "$linha" ]; do
    linha="${linha%%#*}"
    linha="$(echo "$linha" | tr -d '[:space:]')"
    [ -n "$linha" ] || continue
    while IFS= read -r pacote; do
      if [ -n "$pacote" ]; then remover+=("$pacote"); fi
    done < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' "$linha" 2> /dev/null | awk '$1 ~ /^i/ {print $2}')
  done < /tmp/danos/purge.list
  if [ "${#remover[@]}" -gt 0 ]; then
    echo "removendo ${#remover[@]} pacote(s): ${remover[*]}"
    apt-get purge -y "${remover[@]}"
    apt-get autoremove -y --purge
  fi

  # Instalacao: todas as listas (comentarios e linhas em branco ignorados).
  for lista in /tmp/danos/package-lists/*.list.chroot; do
    while IFS= read -r linha || [ -n "$linha" ]; do
      linha="${linha%%#*}"
      pacote="$(echo "$linha" | tr -d '[:space:]')"
      if [ -n "$pacote" ]; then instalar+=("$pacote"); fi
    done < "$lista"
  done
  echo "instalando ${#instalar[@]} pacote(s) das listas"
  apt-get install -y --no-install-recommends "${instalar[@]}"

  # Pacotes proprios do DanOS (#138): app de Configuracoes e modulo de Aparencia, ja construidos pelo CI.
  # O apt resolve o Depends pelo indice; so o que falta e instalado. Sem Recommends. A build falha se
  # entrar pacote -dev (RNF02) ou unidade de sistema que abra porta de rede (scripts/gate-debs-proprios.sh).
  bash /tmp/danos/gate-debs-proprios.sh antes /tmp/danos/pacotes-antes.txt || return 1
  apt-get install -y --no-install-recommends /tmp/danos/debs/*.deb
  bash /tmp/danos/gate-debs-proprios.sh conferir /tmp/danos/pacotes-antes.txt || return 1

  # Hooks, em ordem de nome. Falha de hook derruba a build. Os hooks instalam o Firefox da Mozilla (0105) e as
  # dependencias dele: o mesmo portao confere que nada novo e -dev (RNF02) nem abre porta de rede (RF34).
  bash /tmp/danos/gate-debs-proprios.sh antes /tmp/danos/pacotes-antes-hooks.txt || return 1
  for hook in /tmp/danos/hooks/*.hook.chroot; do
    echo ">> hook $(basename "$hook")"
    sh "$hook"
  done
  bash /tmp/danos/gate-debs-proprios.sh conferir /tmp/danos/pacotes-antes-hooks.txt "hooks (Firefox da Mozilla)" || return 1

  # Garantias: tudo que as listas pedem esta instalado e o kernel da ISO nao mudou
  # (o vmlinuz e o initrd da ISO vem da base e precisam combinar com o rootfs).
  # firefox e firefox-l10n-pt-br vem do repositorio da Mozilla (hook 0105-firefox-mozilla), fora das listas do Ubuntu.
  for pacote in "${instalar[@]}" danos-appearance-kcm danos-settings danos-theme firefox firefox-l10n-pt-br; do
    if [ "$(dpkg-query -W -f='${db:Status-Abbrev}' "$pacote" 2> /dev/null | cut -c1-2)" != ii ]; then
      echo "ERRO: $pacote nao ficou instalado" >&2
      return 1
    fi
  done
  # RF32: sem Snap. Algum pacote das listas poderia ter puxado o snapd de volta.
  if [ "$(dpkg-query -W -f='${db:Status-Abbrev}' snapd 2> /dev/null | cut -c1-2)" = ii ]; then
    echo "ERRO: o snapd voltou a ser instalado" >&2
    return 1
  fi
  # T-BLD-04: nem o comando snap existe, e o apt RECUSA instalar o snapd (nosnap.pref). Com os indices ainda
  # carregados (sao apagados no fim), o motivo da recusa e "no installation candidate", nao um indice vazio.
  if [ -e /usr/bin/snap ] || command -v snap > /dev/null 2>&1; then
    echo "ERRO: o comando snap existe na ISO (RF32)" >&2
    return 1
  fi
  if apt-get install --dry-run snapd > /tmp/snapd-dry.txt 2>&1; then
    echo "ERRO: o apt aceitaria instalar o snapd (confira iso/config/includes.chroot/etc/apt/preferences.d/nosnap.pref)" >&2
    cat /tmp/snapd-dry.txt >&2
    return 1
  fi
  grep -q 'no installation candidate' /tmp/snapd-dry.txt || { echo "ERRO: o apt recusou o snapd por outro motivo:" >&2; cat /tmp/snapd-dry.txt >&2; return 1; }
  echo "snapd: recusado pelo apt ($(grep -m1 'no installation candidate' /tmp/snapd-dry.txt))"
  rm -f /tmp/snapd-dry.txt
  echo "firefox (apt-cache policy):"
  apt-cache policy firefox firefox-l10n-pt-br
  # Entrada fixa (#20): o Firefox instalado e o da MOZILLA_FIREFOX_VERSION (o hook 0105 tambem confere).
  if [ "$(dpkg-query -W -f='${Version}' firefox 2> /dev/null)" != "$DANOS_FIREFOX_VERSION" ]; then
    echo "ERRO: o firefox instalado nao e o fixado em iso/base.conf ($DANOS_FIREFOX_VERSION)" >&2
    return 1
  fi
  kernels_depois="$(dpkg-query -W -f='${Package} ${Version}\n' 'linux-image-*' 2> /dev/null | sort || true)"
  if [ "$kernels_antes" != "$kernels_depois" ]; then
    echo "ERRO: os pacotes do kernel mudaram durante a personalizacao" >&2
    diff <(echo "$kernels_antes") <(echo "$kernels_depois") || true
    return 1
  fi

  for f in /etc/apt/sources.list.danos-bak /etc/apt/sources.list.d/*.danos-bak; do
    if [ -f "$f" ]; then mv -f "$f" "${f%.danos-bak}"; fi
  done
  apt-get clean
  rm -rf /var/lib/apt/lists/*
  # O instantaneo vale so para a build: o sistema instalado usa o arquivo atual e recebe atualizacoes.
  rm -f /etc/apt/apt.conf.d/50danos-snapshot
  echo "pacotes depois: $(dpkg-query -W | wc -l)"
  # Ordem estavel (#20): a ordem do dpkg-query depende do locale e do banco; o manifesto e o lockfile usam LC_ALL=C.
  dpkg-query -W -f='${Package} ${Version}\n' | LC_ALL=C sort > /tmp/manifest.txt
  dpkg-query -W -f='${Version}\n' apt > /tmp/apt-versao.txt
  # Rastros da propria build (R30-1, #20): registros do apt/dpkg/alternatives vazios, caches regerados com a data do commit ou
  # removidos. Tem de ser o ULTIMO passo: qualquer apt ou dpkg depois deste ponto voltaria a escrever nos registros.
  SOURCE_DATE_EPOCH="$DANOS_SOURCE_DATE_EPOCH" bash /tmp/danos/limpar-rastros-build.sh || return 1
}

baixar_base() {
  fase_inicio "ISO base $BASE_VERSION"
  cd "$WORK"
  if [ -f base.iso ] && ! echo "$BASE_SHA256  base.iso" | sha256sum -c --status -; then
    echo "base.iso existente nao confere com o SHA-256 fixado; baixando de novo"
    rm -f base.iso
  fi
  if [ ! -f base.iso ]; then
    curl -fL --retry 5 --retry-delay 10 --retry-all-errors -o base.iso "$BASE_URL"
  fi
  echo "$BASE_SHA256  base.iso" | sha256sum -c - || die "SHA-256 da ISO base nao confere com iso/base.conf"
  medir_disco
  fase_fim
}

extrair_e_personalizar() {
  cd "$WORK"
  fase_inicio "Extrair o squashfs"
  xorriso -osirrox on -indev base.iso -extract /casper/filesystem.squashfs fs.squashfs 2>&1 | tail -n 2
  remove_rootfs
  "${SUDO[@]}" unsquashfs -no-progress -d rootfs fs.squashfs > /dev/null
  rm -f fs.squashfs
  fase_fim

  fase_inicio "Personalizar no chroot"
  trap 'umount_chroot "$WORK/rootfs"' EXIT
  # includes.chroot primeiro: o nosnap.pref ja vale durante a instalacao. cp -a preserva modos;
  # ownership vira root (o checkout pode ter outro dono).
  "${SUDO[@]}" cp -a --no-preserve=ownership "$CONFIG/includes.chroot/." rootfs/
  # Chave do repositorio da Mozilla (#22, RF31): baixada aqui, no host, e so aceita se a impressao digital for a
  # registrada em scripts/mozilla-key.sh. O sources.list.d/mozilla.sources do includes.chroot aponta para ela.
  # `env -u`: as variaveis DANOS_MOZILLA_* existem so para os testes; na build real nunca trocam a URL nem a impressao digital.
  env -u DANOS_MOZILLA_KEY_URL -u DANOS_MOZILLA_FPR "$ROOT/scripts/mozilla-key.sh" "$WORK/packages.mozilla.org.asc"
  "${SUDO[@]}" install -D -m 0644 -o root -g root "$WORK/packages.mozilla.org.asc" rootfs/etc/apt/keyrings/packages.mozilla.org.asc
  # Fonte única das cores de destaque para o danos-appearance (CF10): copia, não duplica.
  "${SUDO[@]}" install -D -m 0644 "$ROOT/design/tokens.json" rootfs/usr/share/danos/tokens.json
  # Marca em texto: a fonte unica (iso/branding.conf) e o aviso de marcas vao para o hook 0130-marca.
  "${SUDO[@]}" install -D -m 0644 "$ROOT/iso/branding.conf" rootfs/usr/share/danos/branding.conf
  "${SUDO[@]}" install -D -m 0644 "$ROOT/TRADEMARKS.md" rootfs/usr/share/danos/TRADEMARKS.md
  # Pagina Sobre e Licencas e marca das Configuracoes (CF20, #144): o hook copia estes tres para /usr/share/doc/danos, e a
  # versao da ISO vira o Version do "Sobre" e o DANOS_VERSION do os-release.
  "${SUDO[@]}" install -D -m 0644 "$ROOT/THIRD-PARTY.md" rootfs/usr/share/danos/THIRD-PARTY.md
  "${SUDO[@]}" install -D -m 0644 "$ROOT/LICENSE" rootfs/usr/share/danos/LICENSE
  printf '%s\n' "$VERSION" | "${SUDO[@]}" tee rootfs/usr/share/danos/version > /dev/null
  "${SUDO[@]}" chmod 0755 rootfs/usr/bin/danos-appearance rootfs/usr/bin/danos-detect-3d rootfs/usr/bin/danos-git-setup rootfs/usr/bin/danos-auto-seguranca \
    rootfs/usr/lib/danos/danos-boot-session-probe rootfs/usr/lib/danos/instalador/limpar-live
  "${SUDO[@]}" mkdir -p rootfs/tmp/danos
  "${SUDO[@]}" cp -a --no-preserve=ownership "$CONFIG/package-lists" "$CONFIG/hooks/normal" "$CONFIG/purge.list" rootfs/tmp/danos/
  "${SUDO[@]}" mv rootfs/tmp/danos/normal rootfs/tmp/danos/hooks
  "${SUDO[@]}" install -m 0755 "$ROOT/scripts/gate-debs-proprios.sh" rootfs/tmp/danos/gate-debs-proprios.sh
  "${SUDO[@]}" install -m 0755 "$ROOT/scripts/limpar-rastros-build.sh" rootfs/tmp/danos/limpar-rastros-build.sh
  # Entradas fixas lidas pelo chroot_customize (#20).
  printf 'DANOS_SNAPSHOT_ID=%s\nDANOS_FIREFOX_VERSION=%s\nDANOS_SOURCE_DATE_EPOCH=%s\n' "$SNAPSHOT_ID" "$MOZILLA_FIREFOX_VERSION" "$SOURCE_DATE_EPOCH" \
    | "${SUDO[@]}" tee rootfs/tmp/danos/repro.env > /dev/null
  "${SUDO[@]}" mkdir -p rootfs/tmp/danos/debs
  "${SUDO[@]}" cp -a --no-preserve=ownership "${DEB_FILES[@]}" rootfs/tmp/danos/debs/
  "${SUDO[@]}" chmod 0755 rootfs/tmp/danos/hooks/*.hook.chroot

  # /etc/resolv.conf do rootfs costuma ser link simbolico. Move (preserva o link) e restaura
  # no fim, para a ISO nao levar o resolvedor do runner.
  if [ -e rootfs/etc/resolv.conf ] || [ -L rootfs/etc/resolv.conf ]; then
    "${SUDO[@]}" mv rootfs/etc/resolv.conf rootfs/etc/resolv.conf.danos-bak
  fi
  "${SUDO[@]}" cp /etc/resolv.conf rootfs/etc/resolv.conf
  printf '#!/bin/sh\nexit 101\n' | "${SUDO[@]}" tee rootfs/usr/sbin/policy-rc.d > /dev/null
  "${SUDO[@]}" chmod 0755 rootfs/usr/sbin/policy-rc.d
  mount_chroot "$WORK/rootfs"

  local fn
  fn="$(declare -f chroot_customize)"
  "${SUDO[@]}" chroot rootfs /bin/bash -c "set -euo pipefail; $fn; chroot_customize"

  umount_chroot "$WORK/rootfs"
  trap - EXIT
  "${SUDO[@]}" rm -f rootfs/usr/sbin/policy-rc.d rootfs/etc/resolv.conf
  if [ -e rootfs/etc/resolv.conf.danos-bak ] || [ -L rootfs/etc/resolv.conf.danos-bak ]; then
    "${SUDO[@]}" mv rootfs/etc/resolv.conf.danos-bak rootfs/etc/resolv.conf
  fi
  "${SUDO[@]}" cp rootfs/tmp/manifest.txt "$WORK/manifest.txt"
  "${SUDO[@]}" cp rootfs/tmp/apt-versao.txt "$WORK/apt-versao.txt"
  # Plasma leve (#23, RNF01): confere o rootfs FINAL (o que vira squashfs), alem da conferencia do hook 0180 dentro do chroot.
  # Baloo desligado e sem KDE Connect, Akonadi nem e-mail/agenda do KDE; a build falha se faltar algum padrao.
  "${SUDO[@]}" env DANOS_LEVE_ROOT="$WORK/rootfs" sh "$CONFIG/hooks/normal/0180-plasma-leve.hook.chroot"
  # Atualizacoes (#26, RF35): idem para o rootfs final (config do Discover e do apt, drop-ins do fwupd, timers sem mascara).
  "${SUDO[@]}" env DANOS_ATUALIZACOES_ROOT="$WORK/rootfs" sh "$CONFIG/hooks/normal/0220-atualizacoes.hook.chroot"
  # Kernel e firmware (#69, T-HW-03): idem para o rootfs final (kernel linux-generic 7.0, firmware completo, microcode, parametros sem mitigacao desligada, orcamento do firmware).
  "${SUDO[@]}" env DANOS_KFW_ROOT="$WORK/rootfs" sh "$CONFIG/hooks/normal/0350-kernel-firmware.hook.chroot"
  # Inventario dos 40 maiores pacotes e do que sobe no login, guardado junto da ISO.
  "${SUDO[@]}" "$ROOT/scripts/inventory.sh" rootfs rootfs > "$OUT_DIR/inventario-pacotes.md"
  "${SUDO[@]}" rm -rf rootfs/tmp/danos rootfs/tmp/manifest.txt rootfs/tmp/apt-versao.txt
  "$ROOT/scripts/check-brand.sh" rootfs rootfs
  "${SUDO[@]}" du -sh rootfs | tail -n 1
  medir_disco
  fase_fim

  fase_inicio "Recomprimir o squashfs (xz, bloco de 128 KiB, como o original)"
  "${SUDO[@]}" rm -f new.squashfs
  # Tempos fixos (#20): a data de criacao e a de todos os arquivos vem do commit (squashfs-tools 4.6 ou mais novo, ordem de
  # entradas ja estavel e -reproducible). Sem estas opcoes o squashfs mudaria a cada build. Efeito: todos os arquivos da imagem
  # ficam com a data do commit. O boot-test confirma que o sistema sobe assim.
  for opcao in -mkfs-time -all-time -reproducible; do
    mksquashfs -help 2>&1 | grep -q -- "$opcao" || die "o mksquashfs instalado nao tem a opcao $opcao (precisa de squashfs-tools 4.6 ou mais novo)"
  done
  "${SUDO[@]}" mksquashfs rootfs new.squashfs -comp xz -b 131072 -noappend -no-progress \
    -mkfs-time "$SOURCE_DATE_EPOCH" -all-time "$SOURCE_DATE_EPOCH" -reproducible > /dev/null
  "${SUDO[@]}" chown "$(id -u):$(id -g)" new.squashfs
  remove_rootfs
  medir_disco
  fase_fim
}

# Grub de teste: console serial e parametros do kernel para o boot-test.sh decidir por log.
# `danos.boot-test` liga o servico marcador (inerte em uso normal).
gerar_grub_teste() {
  local src="$1" dst="$2"
  {
    printf 'serial --unit=0 --speed=115200\n'
    printf 'terminal_input serial console\n'
    printf 'terminal_output serial console\n'
    sed -e 's/^set timeout=30/set timeout=1/' \
        -e '0,/quiet splash/s//danos.boot-test console=tty0 console=ttyS0,115200n8 systemd.show_status=1 loglevel=6/' \
        "$src"
  } > "$dst"
  if ! grep -q 'danos.boot-test' "$dst"; then die "o grub.cfg da base mudou: nao achei 'quiet splash' para o teste de boot"; fi
}

montar_iso() {
  local out="$1"
  # As opcoes de boot referenciam base.iso no diretorio atual.
  cd "$WORK"
  rm -f "$out"
  # Data fixa em todos os arquivos da arvore (brand-tree.sh, locale-tree.sh e o grub de teste os reescrevem com a data de agora).
  find tree -print0 | xargs -0 touch -h -d "@$SOURCE_DATE_EPOCH"
  xorriso -as mkisofs -r -iso-level 3 -V "$VOLUME_ID" -o "$out" \
    "${XORRISO_BOOT_OPTS[@]}" tree > xorriso.log 2>&1 || { tail -n 40 xorriso.log; die "xorriso falhou ao montar $out"; }
  tail -n 5 xorriso.log
  [ -s "$out" ] || die "ISO $out nao foi criada"
}

# Fontes e ferramentas da build (#20): tudo que, junto do commit, define o resultado. Vai ao lado da ISO como
# danos-<versao>-fontes.txt (uma chave=valor por linha). Reproduzir uma release: docs/reproducibilidade.md.
# shellcheck disable=SC2016  # ${Version} e campo do dpkg-query.
gerar_fontes() {
  local f="$OUT_DIR/danos-$VERSION-fontes.txt" commit
  # No CI de PR o HEAD e um commit de merge que nao existe no historico: o workflow manda o commit da PR em DANOS_COMMIT.
  commit="${DANOS_COMMIT:-$(git -C "$ROOT" rev-parse HEAD 2> /dev/null || echo desconhecido)}"
  {
    echo "# Fontes e ferramentas da build (docs/reproducibilidade.md)"
    echo "versao=$VERSION"
    echo "commit=$commit"
    echo "source_date_epoch=$SOURCE_DATE_EPOCH"
    echo "snapshot_ubuntu=$SNAPSHOT_ID"
    echo "firefox_mozilla=$MOZILLA_FIREFOX_VERSION"
    echo "iso_base=$BASE_VERSION"
    echo "iso_base_sha256=$BASE_SHA256"
    echo "pacotes=$(wc -l < "$WORK/manifest.txt")"
    echo "manifesto_sha256=$(sha256sum "$WORK/manifest.txt" | cut -d' ' -f1)"
    echo "iso=$ISO_NAME"
    echo "iso_sha256=$(cut -d' ' -f1 "$OUT_DIR/$ISO_NAME.sha256")"
    echo "xorriso=$(dpkg-query -W -f='${Version}' xorriso 2> /dev/null || echo desconhecida)"
    echo "squashfs_tools=$(dpkg-query -W -f='${Version}' squashfs-tools 2> /dev/null || echo desconhecida)"
    echo "apt_no_chroot=$(cat "$WORK/apt-versao.txt")"
    echo "imagem_do_runner=${ImageOS:-desconhecida}-${ImageVersion:-desconhecida}"
  } > "$f"
}

montar_isos() {
  cd "$WORK"
  fase_inicio "Montar a ISO"
  rm -rf tree
  mkdir tree
  xorriso -osirrox on -indev base.iso -extract / tree > xorriso-extract.log 2>&1 || { tail -n 20 xorriso-extract.log; die "nao foi possivel extrair a base"; }
  chmod -R u+w tree
  # Marca em texto no menu de boot e em .disk/ (antes de md5sum e da copia do grub de teste).
  "$ROOT/scripts/brand-tree.sh" tree "$VERSION"
  "$ROOT/scripts/check-brand.sh" tree tree
  # Idioma e teclado do live no menu de boot (#25): Portugues do Brasil com ABNT2 (padrao) e English (US). Depois da marca, que
  # troca os titulos, e antes do md5sum e da copia do grub de teste (a entrada padrao do teste continua sendo a primeira).
  "$ROOT/scripts/locale-tree.sh" apply tree
  "$ROOT/scripts/locale-tree.sh" check tree
  "$ROOT/scripts/check-brand.sh" volume "$VOLUME_ID"
  mv -f new.squashfs tree/casper/filesystem.squashfs
  cp tree/boot/grub/grub.cfg grub.orig.cfg
  # md5sum.txt alimenta a verificacao de disco do boot; precisa refletir o novo squashfs.
  (cd tree && find . -type f ! -name md5sum.txt ! -name boot.catalog ! -path './isolinux/*' -print0 \
    | sort -z | xargs -0 md5sum > ../md5sum.new)
  mv -f md5sum.new tree/md5sum.txt
  medir_disco

  mkdir -p "$OUT_DIR"
  montar_iso "$OUT_DIR/$ISO_NAME"
  if [ "${DANOS_BUILD_TEST_ISO:-0}" = "1" ]; then
    gerar_grub_teste grub.orig.cfg tree/boot/grub/grub.cfg
    mkdir -p "$OUT_DIR/test"
    montar_iso "$OUT_DIR/test/danos-boot-test.iso"
  fi
  rm -rf tree
  (cd "$OUT_DIR" && sha256sum "$ISO_NAME" > "$ISO_NAME.sha256")
  cp "$WORK/manifest.txt" "$OUT_DIR/danos-$VERSION-manifest.txt"
  gerar_fontes
  medir_disco
  fase_fim
}

relatorio() {
  local linhas=() fase deb
  linhas+=("## Build da ISO" "" "| Item | Valor |" "|---|---|")
  linhas+=("| ISO | \`$ISO_NAME\` |")
  linhas+=("| Tamanho da ISO | $(gib "$(stat -c %s "$OUT_DIR/$ISO_NAME")") |")
  linhas+=("| Tamanho da ISO base | $(gib "$(stat -c %s "$WORK/base.iso")") |")
  linhas+=("| SHA-256 | \`$(cut -d' ' -f1 "$OUT_DIR/$ISO_NAME.sha256")\` |")
  for deb in "${DEB_FILES[@]}"; do
    linhas+=("| .deb \`$(basename "$deb")\` | $(stat -c %s "$deb") bytes |")
  done
  linhas+=("| Instantaneo do Ubuntu | \`$SNAPSHOT_ID\` |")
  linhas+=("| SOURCE_DATE_EPOCH | \`$SOURCE_DATE_EPOCH\` |")
  linhas+=("| Pacotes na ISO | $(wc -l < "$OUT_DIR/danos-$VERSION-manifest.txt") |")
  linhas+=("| Firefox (repositorio da Mozilla) | \`$(awk '$1 == "firefox" {print $2}' "$OUT_DIR/danos-$VERSION-manifest.txt")\` |")
  for fase in "ISO base $BASE_VERSION" "Extrair o squashfs" "Personalizar no chroot" \
              "Recomprimir o squashfs (xz, bloco de 128 KiB, como o original)" "Montar a ISO"; do
    linhas+=("| $fase | ${TEMPO[$fase]:-?} s |")
  done
  linhas+=("| Disco livre no diretorio de trabalho (minimo) | $(gib "$MIN_LIVRE") |")
  printf '%s\n' "${linhas[@]}" | tee "$OUT_DIR/build-report.md"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then printf '%s\n' "${linhas[@]}" >> "$GITHUB_STEP_SUMMARY"; fi
}

achar_debs
mkdir -p "$WORK" "$OUT_DIR"
WORK="$(cd "$WORK" && pwd)"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
medir_disco
baixar_base
extrair_e_personalizar
montar_isos
relatorio
# RNF02: a ISO final tem de ficar abaixo de 3,5 GiB. Confere depois do relatorio, que ja traz o tamanho.
TAMANHO_ISO="$(stat -c %s "$OUT_DIR/$ISO_NAME")"
[ "$TAMANHO_ISO" -lt "$LIMITE_ISO" ] || die "a ISO tem $(gib "$TAMANHO_ISO"), o limite e 3,5 GiB (RNF02)"
echo ">> ISO em $OUT_DIR/$ISO_NAME"
