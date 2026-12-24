#!/usr/bin/env bash
# Inicia a ISO de teste do DanOS no QEMU e decide aprovado/reprovado pelo log serial (RF01).
# Uso: scripts/boot-test.sh <iso> <bios|uefi|uefi-sb> [limite_em_segundos]
#
# A ISO de teste e a gerada por `DANOS_BUILD_TEST_ISO=1 scripts/build-iso.sh`: igual a
# ISO final, mas com console serial e o parametro `danos.boot-test` no kernel.
# Aprovado = o log serial mostra `Reached target graphical.target` e o marcador
# DANOS-BOOT-MARKER (prova que o rootfs do DanOS foi o que iniciou), `Welcome to DanOS` do systemd
# (marca em texto, sem Ubuntu/Kubuntu; #11), a sonda DANOS-SESSION com o Plasma no ar e sem a
# tela Try/Install do Kubuntu, a sonda DANOS-NAVEGADOR (#22: Firefox da Mozilla abre e e o padrao, sem o comando snap nem o
# snapd, politicas sem telemetria; a versao do Firefox vai para o log), a sonda DANOS-HARDENING (#64: ajustes de sysctl do
# DanOS aplicados, ptrace no padrao, sem sshd; user namespaces so no log), a sonda DANOS-SEGREDOS (#60: o org.freedesktop.secrets e ativavel, sem dono antes do pedido, e
# responde na sessao do usuario), a sonda DANOS-CONTAINERS (#54: Podman rootless roda
# um conteiner minimo e faz `podman build` sem rede, e o useradd da faixa de subuid e subgid), sem falha de sistema,
# e a captura de tela depois de DANOS_SETTLE segundos mostra imagem (nao esta preta).
#
# Saida em DANOS_BOOT_DIR (padrao .build/boot-<modo>): serial.log, qemu.out, screen.png, rede.pcap (captura do QEMU) e rede.md
# (auditoria de rede, #62: destino novo avisa; DANOS_REDE_ESTRITO=1 reprova).
# Variaveis opcionais: DANOS_BOOT_DIR, DANOS_SETTLE (padrao 60), DANOS_SESSION_LIMIT (padrao 360,
# espera pela sonda da sessao), DANOS_NAV_LIMIT (padrao 300, espera pela sonda do navegador), DANOS_MIN_PIXELS (padrao 5,
# em % de pixels nao pretos). Uma linha "RESULT ..." resume o teste.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:?uso: boot-test.sh <iso> <bios|uefi|uefi-sb> [limite]}"
MODE="${2:?informe o modo: bios, uefi ou uefi-sb}"
LIMIT="${3:-900}"
SETTLE="${DANOS_SETTLE:-60}"
MIN_PIXELS="${DANOS_MIN_PIXELS:-5}"
SESSION_LIMIT="${DANOS_SESSION_LIMIT:-360}"
NAV_LIMIT="${DANOS_NAV_LIMIT:-300}"
MARKER="DANOS-BOOT-MARKER"
# shellcheck source=/dev/null
. "$ROOT/iso/branding.conf"

DIR="${DANOS_BOOT_DIR:-$ROOT/.build/boot-$MODE}"
rm -rf "$DIR"
mkdir -p "$DIR"
DIR="$(cd "$DIR" && pwd)"
SERIAL="$DIR/serial.log"
: > "$SERIAL"

log() { printf '\n==== %s ====\n' "$*"; }

# O runner do CI nega acesso ao /dev/kvm por padrao; fora do CI nao mexe em permissao do host.
if [ "${CI:-}" = true ] && [ -e /dev/kvm ]; then sudo chmod 666 /dev/kvm || true; fi
if [ -w /dev/kvm ]; then
  ACCEL=(-accel kvm -cpu host)
  ACCEL_NAME=kvm
else
  ACCEL=(-accel tcg -cpu max)
  ACCEL_NAME=tcg
  LIMIT=$((LIMIT * 4))
  SETTLE=$((SETTLE * 4))
  SESSION_LIMIT=$((SESSION_LIMIT * 4))
  NAV_LIMIT=$((NAV_LIMIT * 4))
fi

ARGS=(-m 4096 -smp 2 -display none -vga std -no-reboot
      -serial "file:$SERIAL" -cdrom "$ISO" -boot d "${ACCEL[@]}"
      -qmp "unix:$DIR/qmp.sock,server=on,wait=off")
# Audio (#24, RF34): placa de som HDA sem saida real (-audiodev none), so para o WirePlumber ter uma saida e a sonda DANOS-REDE-AUDIO
# conferir o servidor PipeWire e a saida padrao. Sem isso o PipeWire so teria a saida de mentira (auto_null).
ARGS+=(-audiodev "none,id=snd0" -device intel-hda -device "hda-duplex,audiodev=snd0")
# Rede (F1, #62): mesmo NIC padrao do QEMU (e1000, modo usuario), agora com captura pcap do que a VM manda e recebe,
# para a auditoria de destinos no fim do teste. A captura vale desde o inicio do QEMU (o filter-dump liga com o QEMU),
# nos dois sentidos, e maxlen=2048 corta so os quadros agrupados (TSO/GRO); quadro normal (ate 1514 bytes) vai inteiro. O pcap fica
# em DANOS_BOOT_DIR e nao vai ao artefato do CI (so o rede.md).
ARGS+=(-netdev "user,id=rede0" -device "e1000,netdev=rede0"
       -object "filter-dump,id=cap0,netdev=rede0,file=$DIR/rede.pcap,maxlen=2048")

case "$MODE" in
  bios)
    ARGS+=(-machine q35)
    ;;
  uefi)
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$DIR/vars.fd"
    ARGS+=(-machine q35
      -drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd"
      -drive "if=pflash,format=raw,file=$DIR/vars.fd")
    ;;
  uefi-sb)
    cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "$DIR/vars.fd"
    ARGS+=(-machine "q35,smm=on"
      -global "driver=cfi.pflash01,property=secure,value=on"
      -drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd"
      -drive "if=pflash,format=raw,file=$DIR/vars.fd")
    ;;
  *)
    echo "modo invalido: $MODE" >&2
    exit 2
    ;;
esac

log "QEMU ($MODE, $ACCEL_NAME, limite ${LIMIT}s)"
qemu-system-x86_64 "${ARGS[@]}" > "$DIR/qemu.out" 2>&1 &
QPID=$!
trap 'kill "$QPID" 2>/dev/null || true' EXIT

OK_RE='Reached target.*(Graphical Interface|graphical)'
# Somente falhas do sistema (kernel, initramfs, systemd). Mensagens do firmware nao contam.
BAD_RE='Kernel panic|You are in emergency mode|Failed to start .*Switch Root|\(initramfs\) |Dependency failed for Local File Systems'
START=$(date +%s)
RESULT="timeout"
while :; do
  NOW=$(( $(date +%s) - START ))
  if grep -Eq "$OK_RE" "$SERIAL" && grep -q "$MARKER" "$SERIAL"; then RESULT=ok; break; fi
  if grep -Eq "$BAD_RE" "$SERIAL"; then RESULT=falha; break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then RESULT=qemu-encerrou; break; fi
  if [ "$NOW" -ge "$LIMIT" ]; then RESULT="timeout"; break; fi
  sleep 5
done
BOOT_TIME=$(( $(date +%s) - START ))
# Marca em texto (#11): o systemd mostra "Welcome to <PRETTY_NAME>!" ao iniciar o rootfs.
# Tem que ser o nome do DanOS, nunca Ubuntu/Kubuntu.
if [ "$RESULT" = ok ]; then
  if grep -Eq 'Welcome to .*[Uu]buntu' "$SERIAL"; then
    echo "marca: o systemd ainda mostra Ubuntu/Kubuntu:"; grep -E 'Welcome to ' "$SERIAL" | head -n 3
    RESULT="marca-ubuntu"
  elif ! grep -Eq "Welcome to .*$DANOS_NAME" "$SERIAL"; then
    echo "marca: o log serial nao mostra 'Welcome to $DANOS_NAME'"
    RESULT="marca-ausente"
  else
    echo "marca: $(grep -E 'Welcome to ' "$SERIAL" | head -n 1)"
  fi
fi

# Depois do alvo grafico o SDDM e o Plasma ainda precisam subir: espera antes da captura.
PIXELS="n/d"
FIREFOX_VERSAO="n/d"
# Sessao grafica (#11, R9-3): a sonda danos-boot-session-probe escreve DANOS-SESSION quando o
# Plasma sobe (ou desiste). O live abre direto no Plasma, sem a tela Try/Install do Kubuntu.
if [ "$RESULT" = ok ]; then
  log "Aguardando a sonda da sessao grafica (ate ${SESSION_LIMIT}s)"
  T0=$(date +%s)
  while ! grep -q 'DANOS-SESSION ' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$SESSION_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  SESSAO="$(grep -a -o 'DANOS-SESSION [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "sessao: ${SESSAO:-sem resposta da sonda}"
  case "$SESSAO" in
    "") RESULT="sessao-sem-sonda" ;;
    *"plasmashell=1 prompt=0"*) ;;
    *"prompt=1"*) RESULT="prompt-kubuntu" ;;
    *) RESULT="sem-plasma" ;;
  esac
fi
# Pacotes proprios (#138): o probe escreve DANOS-PACOTES antes de DANOS-SESSION. Aprovado = os dois
# pacotes instalados (dpkg-query, a mesma base do dpkg -l), o .desktop do app de Configuracoes, o plugin
# e o .desktop do modulo de Aparencia presentes (o .deb do modulo traz os dois, conferido em build-kcm.sh).
# O kcmshell6 --list vai ao log como informacao: a sonda roda fora da sessao grafica e pode nao listar.
if [ "$RESULT" = ok ]; then
  PACOTES="$(grep -a -o 'DANOS-PACOTES [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "pacotes: ${PACOTES:-sem resposta da sonda}"
  case "$PACOTES" in
    "") RESULT="pacotes-sem-sonda" ;;
    *"danos-appearance-kcm=ausente"* | *"danos-settings=ausente"*) RESULT="pacotes-ausentes" ;;
    *"desktop-app=ausente"* | *"plugin-kcm=ausente"* | *"desktop-kcm=ausente"*) RESULT="pacotes-sem-arquivos" ;;
  esac
fi
# Firewall (F2, #63): a sonda escreve DANOS-FIREWALL antes de DANOS-SESSION. Aprovado = ufw instalado e ativo, entrada negada
# (deny ou reject) e saida liberada, com o servico habilitado. Reprova com `porta-aberta` se algo escutar fora de localhost alem do mDNS do avahi (udp 5353); a lista vai ao log e ao resumo.
FIREWALL_ESCUTANDO="n/d"
if [ "$RESULT" = ok ]; then
  FIREWALL="$(grep -a -o 'DANOS-FIREWALL [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "firewall: ${FIREWALL:-sem resposta da sonda}"
  case "$FIREWALL" in
    "") RESULT="firewall-sem-sonda" ;;
    *"ufw=ativo entrada=deny saida=allow servico=enabled"* | *"ufw=ativo entrada=reject saida=allow servico=enabled"*) ;;
    *) RESULT="firewall-desligado" ;;
  esac
  FIREWALL_ESCUTANDO="$(printf '%s' "$FIREWALL" | sed -n 's/.*escutando=\(.*\)$/\1/p')"
  echo "escutando fora de localhost: ${FIREWALL_ESCUTANDO:-n/d}"
  # A sonda sempre escreve o campo (nenhuma, ss-ausente ou a lista): campo vazio e sonda quebrada, nao e aprovacao.
  if [ "$RESULT" = ok ] && [ -z "$FIREWALL_ESCUTANDO" ]; then RESULT="firewall-sem-sonda"; fi
  # Nenhuma porta fora de localhost, exceto o documentado: mDNS do avahi (udp 5353, em IPv4 e IPv6; docs/firewall.md).
  if [ "$RESULT" = ok ]; then
    INESPERADAS="$(printf '%s\n' "$FIREWALL_ESCUTANDO" | tr ',' '\n' | grep -Ev '^(udp:0\.0\.0\.0:5353|udp:\[::\]:5353|nenhuma)$' || true)"
    if [ -n "$INESPERADAS" ]; then
      echo "porta escutando fora de localhost e nao documentada:"; echo "$INESPERADAS"
      RESULT="porta-aberta"
    fi
  fi
fi
# Flathub (#57, RF24): a sonda escreve DANOS-FLATPAK antes de DANOS-SESSION. Aprovado = `flatpak remotes --system` lista flathub no
# boot real (a danos-flathub.service rodou sem rede e sem erro), com o backend Flatpak do Discover e o portal do KDE instalados.
if [ "$RESULT" = ok ]; then
  FLATPAK="$(grep -a -o 'DANOS-FLATPAK [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "flatpak: ${FLATPAK:-sem resposta da sonda}"
  case "$FLATPAK" in
    "") RESULT="flatpak-sem-sonda" ;;
    *"remoto=ok unit=success backend=ok portal=ok"*) ;;
    *"remoto=ok"*) RESULT="flatpak-incompleto" ;;
    *) RESULT="flathub-ausente" ;;
  esac
fi
# Atualizacoes (#26, RF35): a sonda escreve DANOS-ATUALIZACOES antes de DANOS-SESSION. Aprovado = no boot real o apt enxerga a
# verificacao diaria ligada, a seguranca automatica DESLIGADA, uma unica origem do unattended-upgrades (a de seguranca, com o
# Origin por extenso), sem reinicio automatico, e o Discover sem atualizacao offline e sem aplicar sozinho. Notificador e timers ficam
# so no log: a sessao live nao traz o autostart do notificador (provavelmente o casper o remove; medido no CI: notificador=ausente com o arquivo no squashfs); quem
# confere o autostart na imagem e o hook 0220 (no chroot e no rootfs final), e no sistema instalado ele fica.
if [ "$RESULT" = ok ]; then
  ATUALIZACOES="$(grep -a -o 'DANOS-ATUALIZACOES [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "atualizacoes: ${ATUALIZACOES:-sem resposta da sonda}"
  case "$ATUALIZACOES" in
    "") RESULT="atualizacoes-sem-sonda" ;;
    *"periodico=1 auto=0 origens=1 seguranca=1 reboot=false offline=false unattended=false "*) ;;
    *) RESULT="atualizacoes-incompleto" ;;
  esac
fi
# Idioma e teclado do live (#25, RNF07): a sonda escreve DANOS-IDIOMA antes de DANOS-SESSION. A primeira entrada do menu de boot (a que este
# teste usa) e Portugues (Brasil) com ABNT2 (scripts/locale-tree.sh); aprovado = a sessao do Plasma recebeu LANG=pt_BR.UTF-8, o casper gravou o
# layout br em /etc/default/keyboard, o KWin recebeu XKB_DEFAULT_LAYOUT=br (env 51-danos-teclado.sh) e o Xwayland da sessao responde br a
# `setxkbmap -query` (xwayland=, o que o Calamares le, e xwmodel=abnt2, o modelo que o instalado herda: herdar-modelo-teclado, R29-3; teclado-xwayland, #25, #46, defeito D2). O locale de /etc/default/locale vai so para o log.
if [ "$RESULT" = ok ]; then
  IDIOMA="$(grep -a -o 'DANOS-IDIOMA [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "idioma: ${IDIOMA:-sem resposta da sonda}"
  grep -a -o 'DANOS-IDIOMA-DIAG [^[:cntrl:]]*' "$SERIAL" | sed 's/^/idioma-diag: /' || true
  case "$IDIOMA" in
    "") RESULT="idioma-sem-sonda" ;;
    *"lang=pt_BR.UTF-8 "*"xkbenv=br "*"xwayland=br xwmodel=abnt2 layout=br") ;;
    *) RESULT="idioma-errado" ;;
  esac
fi
# Navegador sem Snap (#22): a sonda escreve DANOS-NAVEGADOR depois de DANOS-SESSION (abrir o Firefox leva
# tempo). Aprovado = Firefox instalado, do repositorio da Mozilla (mantenedor), sem o comando snap nem o
# pacote snapd, padrao para https, politicas sem telemetria e o Firefox abre (captura em modo headless).
# A versao do Firefox fica no log e no resumo do CI.
if [ "$RESULT" = ok ]; then
  log "Aguardando a sonda do navegador (ate ${NAV_LIMIT}s)"
  T0=$(date +%s)
  while ! grep -q 'DANOS-NAVEGADOR ' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$NAV_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  NAVEGADOR="$(grep -a -o 'DANOS-NAVEGADOR [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "navegador: ${NAVEGADOR:-sem resposta da sonda}"
  case "$NAVEGADOR" in
    "") RESULT="navegador-sem-sonda" ;;
    *"snap=ausente snapd=ausente"*) ;;
    *) RESULT="snap-presente" ;;
  esac
  if [ "$RESULT" = ok ]; then
    case "$NAVEGADOR" in
      *"firefox=ausente"*) RESULT="firefox-ausente" ;;
      *"mantenedor=Mozilla"*) ;;
      *) RESULT="firefox-fora-da-mozilla" ;;
    esac
  fi
  if [ "$RESULT" = ok ]; then
    case "$NAVEGADOR" in
      *"padrao=firefox.desktop"*) ;;
      *) RESULT="navegador-nao-padrao" ;;
    esac
  fi
  if [ "$RESULT" = ok ] && [[ "$NAVEGADOR" != *"politicas=ok"* ]]; then RESULT="firefox-sem-politicas"; fi
  if [ "$RESULT" = ok ] && [[ "$NAVEGADOR" != *"abre=ok"* ]]; then RESULT="firefox-nao-abre"; fi
  FIREFOX_VERSAO="$(printf '%s' "$NAVEGADOR" | sed -n 's/.*firefox=\([^ ]*\).*/\1/p')"
fi
# >>> rede-audio-bluetooth
# Rede, audio e Bluetooth (#24, RF30, RF34): a sonda danos-boot-rede-audio-probe escreve DANOS-REDE-AUDIO (espera a rede conectar). Aprovado =
# todos os campos abaixo com o valor esperado: NetworkManager ativo e conectado, applet e plugins de VPN, WireGuard, PipeWire como servidor
# de audio com WirePlumber ativo e uma saida, sem PulseAudio, BlueZ habilitado (ativo se houver adaptador) com o applet e sem AutoEnable=false.
# O primeiro campo que falhar vira o RESULT.
REDE_AUDIO_LIMIT="${DANOS_REDE_AUDIO_LIMIT:-240}"
if [ "${ACCEL_NAME:-}" = tcg ]; then REDE_AUDIO_LIMIT=$((REDE_AUDIO_LIMIT * 4)); fi
if [ "$RESULT" = ok ]; then
  log "Aguardando a sonda de rede, audio e Bluetooth (ate ${REDE_AUDIO_LIMIT}s)"
  T0=$(date +%s)
  while ! grep -aq 'DANOS-REDE-AUDIO ' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$REDE_AUDIO_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  REDE_AUDIO="$(grep -a -o 'DANOS-REDE-AUDIO [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "rede-audio: ${REDE_AUDIO:-sem resposta da sonda}"
  if [ -z "$REDE_AUDIO" ]; then
    RESULT="rede-audio-sem-sonda"
  else
    for par in nm=ativo:nm-inativo conexao=ok:sem-rede plasma-nm=ok:plasma-nm-ausente vpn=ok:vpn-sem-plugin wireguard=ok:wireguard-ausente \
               pipewire=ok:sem-pipewire saida=ok:sem-saida-de-audio wireplumber=ativo:wireplumber-inativo pulseaudio=ausente:pulseaudio-presente \
               plasma-pa=ok:plasma-pa-ausente bluez=ok:bluetooth-fora bluedevil=ok:bluedevil-ausente autoenable=ok:bluetooth-desligado-no-boot; do
      case " $REDE_AUDIO " in *" ${par%%:*} "*) ;; *) RESULT="${par#*:}"; echo "rede-audio: esperado ${par%%:*}"; break ;; esac
    done
  fi
fi
# <<< rede-audio-bluetooth
# Hardening (#64): a sonda escreve DANOS-HARDENING e DANOS-USERNS (a ultima) logo depois de DANOS-NAVEGADOR. Aprovado = os ajustes de
# 99-danos-seguranca.conf aplicados no kernel (sysctl=ok), user namespaces so informativo (userns=0 no live, onde a base o desliga; 1 instalado),
# ptrace do Yama no padrao do Ubuntu (ptrace=1: depuradores anexam so a filhos) e nenhum sshd. Quem escuta na rede
# e conferido pela sonda do firewall (DANOS-FIREWALL).
if [ "$RESULT" = ok ]; then
  T0=$(date +%s)
  while ! grep -q 'DANOS-USERNS ' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$NAV_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  HARDENING="$(grep -a -o 'DANOS-HARDENING [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "hardening: ${HARDENING:-sem resposta da sonda}"
  # Informativo (nao reprova): user namespaces como usuario comum, para a medicao do #64 e o perfil do Podman (#54).
  echo "userns: $(grep -a -o 'DANOS-USERNS [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  grep -a -o 'DANOS-USERNS-DIAG [^[:cntrl:]]*' "$SERIAL" | sed 's/^/userns-diag: /' || true
  case "$HARDENING" in
    "") RESULT="hardening-sem-sonda" ;;
    *"sysctl=ok userns=1 ptrace=1 sshd=ausente"* | *"sysctl=ok userns=0 ptrace=1 sshd=ausente"*) ;;
    *"sysctl=ok"*) RESULT="hardening-padrao-fraco" ;;
    *) RESULT="hardening-sysctl" ;;
  esac
fi
# Servico de segredos (#60): a sonda escreve DANOS-SEGREDOS antes do DANOS-HARDENING, entao ja esta no log. Aprovado = o ativador
# D-Bus do org.freedesktop.secrets esta na imagem, o barramento da sessao o lista, o nome nao tinha dono antes do pedido (a carteira
# nao sobe no login, decisao do dono) e OpenSession responde (o ksecretd sobe sob demanda).
if [ "$RESULT" = ok ]; then
  SEGREDOS="$(grep -a -o 'DANOS-SEGREDOS [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "segredos: ${SEGREDOS:-sem resposta da sonda}"
  grep -a -o 'DANOS-SEGREDOS-DIAG [^[:cntrl:]]*' "$SERIAL" | sed 's/^/segredos-diag: /' || true
  case "$SEGREDOS" in
    "") RESULT="segredos-sem-sonda" ;;
    *"servico=ok ativavel=ok sobdemanda=ok sessao=ok"*) ;;
    *"sobdemanda=login"*) RESULT="segredos-no-login" ;;
    *"servico=ok"*) RESULT="segredos-sem-sessao" ;;
    *) RESULT="segredos-sem-servico" ;;
  esac
fi
# >>> containers-rootless
# Podman rootless e Distrobox (#54, RF21): a sonda danos-boot-containers-probe escreve DANOS-CONTAINERS depois da de hardening (ela espera a
# de sessao terminar). Aprovado = pacotes=ok (binarios, uidmap setuid, sem buildah), subid=ok (o useradd do instalador da faixa em /etc/subuid
# e /etc/subgid) rodar=ok (usuario comum roda um conteiner minimo, sem rede e sem imagem) construir=ok (`podman build` de um Containerfile `FROM scratch`, sem buildah), docker=ok (o comando `docker` do podman-docker roda o mesmo conteiner minimo, #59) e compose=ok (`docker compose version` acha o podman-compose). Rede (pasta, ponte), distrobox e a restricao de user
# namespaces com perfis ficam so no log (DANOS-CONTAINERS-DIAG).
CONTAINERS_LIMIT="${DANOS_CONTAINERS_LIMIT:-420}"
CONTAINERS_DIAG_LIMIT="${DANOS_CONTAINERS_DIAG_LIMIT:-300}"
if [ "${ACCEL_NAME:-}" = tcg ]; then CONTAINERS_LIMIT=$((CONTAINERS_LIMIT * 4)); CONTAINERS_DIAG_LIMIT=$((CONTAINERS_DIAG_LIMIT * 4)); fi
if [ "$RESULT" = ok ]; then
  log "Aguardando a sonda de Podman e Distrobox (ate ${CONTAINERS_LIMIT}s)"
  T0=$(date +%s)
  while ! grep -aq 'DANOS-CONTAINERS ' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$CONTAINERS_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  # Espera o fim do diagnostico (a ultima linha, DANOS-CONTAINERS-DIAG fim): a sonda mexe na restricao de user namespaces e a devolve antes dela.
  T0=$(date +%s)
  while ! grep -aq 'DANOS-CONTAINERS-DIAG fim' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$CONTAINERS_DIAG_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  CONTAINERS="$(grep -a -o 'DANOS-CONTAINERS [^[:cntrl:]]*' "$SERIAL" | head -n 1 || true)"
  echo "containers: ${CONTAINERS:-sem resposta da sonda}"
  grep -a -o 'DANOS-CONTAINERS-DIAG [^[:cntrl:]]*' "$SERIAL" | sed 's/^/containers-diag: /' || true
  case "$CONTAINERS" in
    "") RESULT="containers-sem-sonda" ;;
    *"pacotes=ok subid=ok rodar=ok construir=ok docker=ok compose=ok"*) ;;
    *"pacotes=falta"*) RESULT="containers-pacotes" ;;
    *"subid=ok rodar=ok construir=ok"*) RESULT="containers-sem-docker" ;;
    *"subid=ok rodar=ok"*) RESULT="containers-sem-build" ;;
    *"subid=ok"*) RESULT="containers-nao-roda" ;;
    *) RESULT="containers-sem-subid" ;;
  esac
fi
# <<< containers-rootless
if [ "$RESULT" = ok ]; then
  log "Aguardando ${SETTLE}s para o desktop aparecer"
  sleep "$SETTLE"
fi

# Captura de tela via QMP, convertida de PPM para PNG, e fracao de pixels nao pretos.
screen_shot() {
  python3 - "$DIR/qmp.sock" "$DIR/screen.ppm" "$DIR/screen.png" <<'PY'
import json, socket, struct, sys, time, zlib
sock_path, ppm, png = sys.argv[1:4]
s = socket.socket(socket.AF_UNIX)
s.settimeout(15)
s.connect(sock_path)
f = s.makefile("rw")
f.readline()
def cmd(c):
    f.write(json.dumps(c) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            return r
cmd({"execute": "qmp_capabilities"})
r = cmd({"execute": "screendump", "arguments": {"filename": ppm}})
if "error" in r:
    print("screendump falhou:", r); sys.exit(1)
time.sleep(1)
data = open(ppm, "rb").read()
parts = data.split(b"\n", 3)
w, h = map(int, parts[1].split())
px = parts[3]
nz = sum(1 for i in range(0, len(px), 3) if px[i] or px[i + 1] or px[i + 2])
raw = b"".join(b"\x00" + px[y * w * 3:(y + 1) * w * 3] for y in range(h))
def chunk(t, d):
    c = struct.pack(">I", len(d)) + t + d
    return c + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
open(png, "wb").write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
                      + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
print(f"{w}x{h} {100.0 * nz / (len(px) // 3):.1f}")
PY
}
if kill -0 "$QPID" 2>/dev/null; then
  if SHOT="$(screen_shot)"; then
    PIXELS="${SHOT#* }"
    echo "tela ${SHOT% *}, pixels nao pretos: ${PIXELS}%"
    rm -f "$DIR/screen.ppm"
    if [ "$RESULT" = ok ] && awk -v p="$PIXELS" -v m="$MIN_PIXELS" 'BEGIN { exit !(p < m) }'; then RESULT="tela-vazia"; fi
  else
    echo "captura de tela indisponivel"
    if [ "$RESULT" = ok ]; then RESULT="sem-captura"; fi
  fi
fi
# Medicao de RAM e boot (#17): depois da captura (que nao pode pegar a tela com o desktop ocioso), espera a
# linha DANOS-MEDICAO da VM (danos-boot-measure: 2 min de repouso e 3 amostras) e guarda em medicao.json
# para scripts/measure.sh. So informa: quem reprova por falta de medicao e o job measure do workflow.
if [ "$RESULT" = ok ] && kill -0 "$QPID" 2>/dev/null; then
  MEASURE_LIMIT="${DANOS_MEASURE_LIMIT:-300}"
  if [ "$ACCEL_NAME" = tcg ]; then MEASURE_LIMIT=$((MEASURE_LIMIT * 4)); fi
  log "Aguardando a medicao de RAM e boot (ate ${MEASURE_LIMIT}s)"
  T0=$(date +%s)
  while ! grep -aq 'DANOS-MEDICAO {' "$SERIAL" && [ $(( $(date +%s) - T0 )) -lt "$MEASURE_LIMIT" ] \
        && kill -0 "$QPID" 2>/dev/null; do
    sleep 5
  done
  MEDICAO="$(grep -a -o 'DANOS-MEDICAO {[^[:cntrl:]]*' "$SERIAL" | head -n 1 | sed 's/^DANOS-MEDICAO //' || true)"
  if [ -n "$MEDICAO" ]; then
    printf '{"mode":"%s","accel":"%s","boot_wall_s":%s,"vm":%s}\n' "$MODE" "$ACCEL_NAME" "$BOOT_TIME" "$MEDICAO" > "$DIR/medicao.json"
    echo "medicao: $MEDICAO"
  else
    echo "medicao: sem resposta da VM (o job measure vai reprovar)"
  fi
fi
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
trap - EXIT

# Auditoria de rede (F1, #62, RNF06): destinos contatados pelo live (captura rede.pcap) contra iso/config/rede-destinos.conf
# (scripts/audit-rede.sh). Destino novo AVISA (::warning:: e resumo do job) e so reprova com DANOS_REDE_ESTRITO=1
# (rede-destino-novo; sem captura valida, rede-sem-captura). O relatorio vai a $DIR/rede.md.
AUDITORIA=2
if [ -s "$DIR/rede.pcap" ]; then
  AUDITORIA=0
  "$ROOT/scripts/audit-rede.sh" "$DIR/rede.pcap" > "$DIR/rede.md" 2> "$DIR/rede-novos.txt" || AUDITORIA=$?
fi
log "Auditoria de rede (destinos contatados pelo live)"
case "$AUDITORIA" in
  0) echo "rede: todos os destinos estao em iso/config/rede-destinos.conf" ;;
  10)
    echo "rede: destino(s) novo(s): $(sed 's/^novo: //' "$DIR/rede-novos.txt" | tr '\n' ' ')"
    echo "::warning title=Destino de rede novo::$(sed 's/^novo: //' "$DIR/rede-novos.txt" | tr '\n' ' ')"
    if [ "${DANOS_REDE_ESTRITO:-0}" = 1 ] && [ "$RESULT" = ok ]; then RESULT="rede-destino-novo"; fi
    ;;
  *)
    echo "rede: sem captura valida para auditar"
    echo "::warning title=Auditoria de rede indisponivel::sem captura valida do QEMU"
    if [ "${DANOS_REDE_ESTRITO:-0}" = 1 ] && [ "$RESULT" = ok ]; then RESULT="rede-sem-captura"; fi
    ;;
esac
if [ -s "$DIR/rede.md" ]; then
  cat "$DIR/rede.md"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then { echo; echo "Modo: $MODE"; cat "$DIR/rede.md"; } >> "$GITHUB_STEP_SUMMARY"; fi
fi

# O kernel do Ubuntu registra o lockdown quando inicia sob Secure Boot.
if grep -q 'locked down from EFI Secure Boot mode' "$SERIAL"; then SB="ativo"; else SB="inativo"; fi

log "Trecho do log serial (primeiras 25 e ultimas 25 linhas)"
sed -n '1,25p' "$SERIAL"
echo "[...]"
tail -n 25 "$SERIAL"
echo "linhas no log: $(wc -l < "$SERIAL")"
echo "saida do QEMU:"; sed -n '1,10p' "$DIR/qemu.out"

LINE="RESULT mode=$MODE accel=$ACCEL_NAME result=$RESULT firefox=${FIREFOX_VERSAO:-n/d} escutando=${FIREWALL_ESCUTANDO:-n/d} boot=${BOOT_TIME}s pixels=${PIXELS}% secure_boot_no_kernel=$SB"
echo "$LINE"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $LINE" >> "$GITHUB_STEP_SUMMARY"; fi
[ "$RESULT" = ok ]
