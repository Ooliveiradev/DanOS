#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Driver da NVIDIA automatico (#50, RF06, T-INS-05): o danos-gpu-setup detecta a GPU pelo lspci (saidas no formato do `lspci -Dnn`,
# tests/iso/fixtures/lspci), instala o driver RECOMENDADO pelo ubuntu-drivers so quando ha NVIDIA, respeita o Secure Boot (#49),
# nunca derruba o instalador e avisa o usuario uma vez por estado. Roda sobre um rootfs de mentira, sem root e sem GPU: lspci,
# ubuntu-drivers, apt-get, mokutil, prime-select e notify-send sao stubs. O teste com NVIDIA real esta na issue #212.

RAIZ="$BATS_TEST_DIRNAME/../.."
INC="$RAIZ/iso/config/includes.chroot"
SETUP="$INC/usr/lib/danos/danos-gpu-setup"
HOOK="$RAIZ/iso/config/hooks/normal/0290-nvidia-driver.hook.chroot"
FIX="$BATS_TEST_DIRNAME/fixtures/lspci"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  STUB="$BATS_TEST_TMPDIR/stub"
  mkdir -p "$RF/var/lib/danos" "$STUB/bin"
  : > "$STUB/dpkg"
  # lspci: devolve a fixture escolhida em $STUB/lspci.
  cat > "$STUB/bin/lspci" << 'EOF'
#!/bin/sh
cat "$STUB/lspci"
EOF
  cat > "$STUB/bin/dpkg-query" << 'EOF'
#!/bin/sh
cat "$STUB/dpkg"
EOF
  # ubuntu-drivers: `list` le $STUB/lista, `list --include-dkms` le $STUB/lista-dkms; `install` instala nvidia-driver-580-open.
  cat > "$STUB/bin/ubuntu-drivers" << 'EOF'
#!/bin/sh
echo "$*" >> "$STUB/ud.log"
echo "env=${UBUNTU_DRIVERS_SYS_DIR:-vazio} lc=${LC_ALL:-vazio}" >> "$STUB/ud.env"
if [ "$1" = list ]; then
  if [ "${2:-}" = --include-dkms ]; then cat "$STUB/lista-dkms" 2> /dev/null; else cat "$STUB/lista" 2> /dev/null; fi
  exit 0
fi
if [ "$1" = install ]; then
  [ ! -e "$STUB/install-falha" ] || exit 1
  [ ! -e "$STUB/install-lento" ] || sleep 30
  [ -e "$STUB/install-sem-pacote" ] || echo "installed nvidia-driver-580-open" >> "$STUB/dpkg"
  exit 0
fi
exit 2
EOF
  cat > "$STUB/bin/apt-get" << 'EOF'
#!/bin/sh
echo "apt-get $*" >> "$STUB/apt.log"
[ ! -e "$STUB/update-falha" ] || exit 100
EOF
  cat > "$STUB/bin/dpkg" << 'EOF'
#!/bin/sh
echo "dpkg $*" >> "$STUB/dpkg-cmd.log"
EOF
  cat > "$STUB/bin/mokutil" << 'EOF'
#!/bin/sh
if [ -e "$STUB/sb" ]; then echo "SecureBoot enabled"; else echo "SecureBoot disabled"; fi
EOF
  cat > "$STUB/bin/ip" << 'EOF'
#!/bin/sh
[ -e "$STUB/sem-rede" ] || echo "default via 192.168.0.1 dev wlan0 proto dhcp metric 600"
EOF
  cat > "$STUB/bin/nm-online" << 'EOF'
#!/bin/sh
echo "nm-online $*" >> "$STUB/nm.log"
EOF
  cat > "$STUB/bin/prime-select" << 'EOF'
#!/bin/sh
echo "prime-select $*" >> "$STUB/prime.log"
EOF
  cat > "$STUB/bin/update-initramfs" << 'EOF'
#!/bin/sh
echo "update-initramfs $*" >> "$STUB/initramfs.log"
EOF
  cat > "$STUB/bin/notify-send" << 'EOF'
#!/bin/sh
[ ! -e "$STUB/notify-falha" ] || exit 1
echo "notify-send $*" >> "$STUB/notify.log"
EOF
  chmod 0755 "$STUB"/bin/*
  export STUB
  cp "$FIX/nvidia-desktop.txt" "$STUB/lspci"
  echo "nvidia-driver-580-open, (kernel modules provided by linux-modules-nvidia-580-open-generic)" > "$STUB/lista"
}

nao() { if "$@"; then return 1; fi; }
gpu() { PATH="$STUB/bin:$PATH" DANOS_GPU_ROOT="$RF" DANOS_GPU_ESPERA_REDE=5 sh "$SETUP" "$@"; }
estado() { cat "$RF/var/lib/danos/gpu-setup/estado"; }
usuario() {
  PATH="$STUB/bin:$PATH" DANOS_GPU_ROOT="$RF" XDG_STATE_HOME="$BATS_TEST_TMPDIR/state" DANOS_GPU_AVISO_TENTATIVAS=1 sh "$SETUP" avisar
}

@test "T-INS-05a: a deteccao do lspci separa NVIDIA, NVIDIA hibrida e as outras GPUs" {
  for par in nvidia-desktop:nvidia nvidia-hibrida-intel:nvidia-hibrida nvidia-hibrida-amd:nvidia-hibrida amd:nenhuma intel:nenhuma \
    vm-virtio:nenhuma sem-gpu-com-audio-nvidia:nenhuma; do
    cp "$FIX/${par%%:*}.txt" "$STUB/lspci"
    run gpu detectar
    [ "$status" -eq 0 ]
    [ "$output" = "${par##*:}" ] || { echo "${par%%:*}: esperado ${par##*:}, veio $output"; false; }
  done
}

@test "T-INS-05b: sem lspci a deteccao diz nenhuma e nao quebra" {
  # PATH so com as ferramentas que o script usa, sem lspci.
  mkdir -p "$STUB/min"
  for c in grep cat awk sed; do ln -s "$(command -v "$c")" "$STUB/min/$c"; done
  run env PATH="$STUB/min" DANOS_GPU_ROOT="$RF" /bin/sh "$SETUP" detectar
  [ "$status" -eq 0 ]
  [[ "$output" == *nenhuma ]]
}

@test "T-INS-05c: sem NVIDIA nada e instalado, nenhum estado e gravado e nenhum aviso aparece" {
  cp "$FIX/amd.txt" "$STUB/lspci"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup" ]
  [ ! -e "$STUB/ud.log" ]
  [ ! -e "$STUB/apt.log" ]
  run usuario
  [ "$status" -eq 0 ]
  [ ! -e "$STUB/notify.log" ]
}

@test "T-INS-05d: no live (/rofs/etc) so detecta, nao instala" {
  mkdir -p "$RF/rofs/etc"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ ! -e "$STUB/ud.log" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup/estado" ]
}

@test "T-INS-05e: com NVIDIA instala o recomendado pelo ubuntu-drivers (sem numero fixo, sem OEM, sem DKMS)" {
  run gpu instalar
  [ "$status" -eq 0 ]
  # So o driver da NVIDIA (sem argumento o ubuntu-drivers instala tambem Broadcom, VirtualBox etc.), sem numero fixo.
  grep -qx 'install --no-oem nvidia' "$STUB/ud.log"
  nao grep -q -- '--include-dkms' "$STUB/ud.log"
  nao grep -Eq 'nvidia[-:][0-9]' "$STUB/ud.log"
  [ "$(estado)" = "instalado nvidia-driver-580-open" ]
  [ -e "$RF/var/lib/danos/gpu-setup/concluido" ]
  [ ! -e "$STUB/prime.log" ]
}

@test "T-INS-05f: nvidia-drm.modeset=1 (Wayland): grava o proprio se o Ubuntu nao gravou" {
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -qx 'options nvidia-drm modeset=1' "$RF/etc/modprobe.d/danos-nvidia-drm.conf"
  grep -q '^update-initramfs -u' "$STUB/initramfs.log"
}

@test "T-INS-05g: nvidia-drm.modeset=1 ja gravado pelo Ubuntu: nao duplica" {
  mkdir -p "$RF/usr/lib/modprobe.d"
  echo "options nvidia-drm modeset=1" > "$RF/usr/lib/modprobe.d/nvidia-graphics-drivers-kms.conf"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/etc/modprobe.d/danos-nvidia-drm.conf" ]
}

@test "T-INS-05h: notebook hibrido usa o modo sob demanda (PRIME)" {
  cp "$FIX/nvidia-hibrida-intel.txt" "$STUB/lspci"
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -qx 'prime-select on-demand' "$STUB/prime.log"
}

@test "T-INS-05i: sem rede grava pendente e sai com 0 (servico e instalador)" {
  touch "$STUB/sem-rede"
  run gpu instalar
  [ "$status" -eq 0 ]
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  [ "$(estado)" = "pendente sem-rede" ]
  [ ! -e "$STUB/ud.log" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup/concluido" ]
}

@test "T-INS-05j: no instalador (--calamares) o sucesso grava ok-instalador e a marca concluido (o servico do primeiro boot nao roda)" {
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  [ "$(estado)" = "ok-instalador nvidia-driver-580-open" ]
  [ -e "$RF/var/lib/danos/gpu-setup/concluido" ]
}

@test "T-INS-05k: falha do ubuntu-drivers vira estado falhou, sem marca concluido e saida 0" {
  touch "$STUB/install-falha"
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  [ "$(estado)" = "falhou ubuntu-drivers" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup/concluido" ]
  [ -e "$RF/var/lib/danos/gpu-setup/instalacao.log" ]
}

@test "T-INS-05l: ubuntu-drivers que nao instala nenhum pacote nvidia-driver nao conta como sucesso" {
  touch "$STUB/install-sem-pacote"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ "$(estado)" = "falhou ubuntu-drivers-sem-pacote" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup/concluido" ]
}

@test "T-INS-05m: sem driver nos repositorios grava sem-driver" {
  : > "$STUB/lista"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ "$(estado)" = "sem-driver" ]
  nao grep -q '^install' "$STUB/ud.log"
}

@test "T-INS-05m2: sem-driver recente nao baixa indices de novo; depois de 7 dias tenta outra vez" {
  : > "$STUB/lista"
  run gpu instalar
  [ "$(estado)" = "sem-driver" ]
  rm "$STUB/apt.log" "$STUB/ud.log"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ ! -e "$STUB/apt.log" ]
  [ ! -e "$STUB/ud.log" ]
  touch -d "10 days ago" "$RF/var/lib/danos/gpu-setup/estado"
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -q '^apt-get update' "$STUB/apt.log"
}

@test "T-INS-05m3: no servico espera o NetworkManager (nm-online); no instalador nao espera" {
  run gpu instalar
  grep -qx 'nm-online -q -t 5' "$STUB/nm.log"
  rm "$STUB/nm.log" "$RF/var/lib/danos/gpu-setup/concluido"
  run gpu instalar --calamares
  [ ! -e "$STUB/nm.log" ]
}

@test "T-INS-05n: Secure Boot ligado e so DKMS: nao instala e avisa (modulo nao assinado seria recusado)" {
  : > "$STUB/lista"
  echo "nvidia-driver-580, (kernel modules provided by nvidia-dkms-580)" > "$STUB/lista-dkms"
  touch "$STUB/sb"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ "$(estado)" = "secureboot-dkms" ]
  nao grep -q '^install' "$STUB/ud.log"
  [ ! -e "$RF/var/lib/danos/gpu-setup/concluido" ]
}

@test "T-INS-05o: Secure Boot ligado com modulos pre-compilados e assinados: instala normalmente" {
  touch "$STUB/sb"
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -qx 'install --no-oem nvidia' "$STUB/ud.log"
  [ "$(estado)" = "instalado nvidia-driver-580-open" ]
}

@test "T-INS-05p: Secure Boot desligado e so DKMS: instala com --include-dkms" {
  : > "$STUB/lista"
  echo "nvidia-driver-580, (kernel modules provided by nvidia-dkms-580)" > "$STUB/lista-dkms"
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -qx 'install --no-oem --include-dkms nvidia' "$STUB/ud.log"
}

@test "T-INS-05q: driver ja instalado: marca concluido e nao chama o ubuntu-drivers install" {
  echo "installed nvidia-driver-570" > "$STUB/dpkg"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ -e "$RF/var/lib/danos/gpu-setup/concluido" ]
  [ ! -e "$STUB/ud.log" ]
}

@test "T-INS-05r: o apt espera o trava do dpkg (DPkg::Lock::Timeout) e tem prazo de rede" {
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -q 'DPkg::Lock::Timeout "600"' "$RF/var/lib/danos/gpu-setup/apt.conf"
  grep -q '^apt-get update' "$STUB/apt.log"
}

@test "T-INS-05s: aviso do usuario mostra cada estado uma vez" {
  mkdir -p "$RF/var/lib/danos/gpu-setup"
  echo "instalado nvidia-driver-580-open" > "$RF/var/lib/danos/gpu-setup/estado"
  run usuario
  [ "$status" -eq 0 ]
  [ "$(grep -c '^notify-send' "$STUB/notify.log")" -eq 1 ]
  grep -q 'nvidia-driver-580-open' "$STUB/notify.log"
  grep -q 'Reinicie' "$STUB/notify.log"
  run usuario
  [ "$(grep -c '^notify-send' "$STUB/notify.log")" -eq 1 ]
  echo "pendente sem-rede" > "$RF/var/lib/danos/gpu-setup/estado"
  run usuario
  [ "$(grep -c '^notify-send' "$STUB/notify.log")" -eq 2 ]
}

@test "T-INS-05t: aviso: ok-instalador nao notifica; falha do notify-send nao marca como visto" {
  mkdir -p "$RF/var/lib/danos/gpu-setup"
  echo "ok-instalador nvidia-driver-580-open" > "$RF/var/lib/danos/gpu-setup/estado"
  run usuario
  [ "$status" -eq 0 ]
  [ ! -e "$STUB/notify.log" ]
  echo "falhou ubuntu-drivers" > "$RF/var/lib/danos/gpu-setup/estado"
  touch "$STUB/notify-falha"
  run usuario
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/state/danos/gpu-aviso" ]
  rm "$STUB/notify-falha"
  run usuario
  grep -q 'Não foi possível instalar o driver da NVIDIA' "$STUB/notify.log"
}

@test "T-INS-05u: uso invalido sai com 2" {
  run gpu xpto
  [ "$status" -eq 2 ]
}

@test "T-INS-05ab: a deteccao so confia na classe e no fabricante do fim da linha (colchetes falsos no nome nao enganam)" {
  cat > "$STUB/lspci" << 'EOF2'
0000:00:02.0 VGA compatible controller [0300]: Intel Corp [10de:2684] falso [UHD] [8086:4680] (rev 0c)
0000:05:00.0 Audio device [0403]: NVIDIA Corporation GA102 High Definition Audio Controller [10de:aef0] (rev a1)
0000:06:00.0 Network controller [0280]: Foo [0300]: Bar [10de:1111]
EOF2
  run gpu detectar
  [ "$output" = nenhuma ]
  echo '0000:01:00.0 VGA compatible controller [0300]: NVIDIA Corporation Foo [8086:1234] Bar [10de:2684] (rev a1)' > "$STUB/lspci"
  run gpu detectar
  [ "$output" = nvidia ]
}

@test "T-INS-05ac: indices do apt que nao baixaram nao viram sem-driver (sem espera de 7 dias); com rede volta ao normal" {
  : > "$STUB/lista"
  touch "$STUB/update-falha"
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  [ "$(estado)" = "pendente sem-indices" ]
  rm "$STUB/update-falha"
  run gpu instalar
  [ "$status" -eq 0 ]
  [ "$(estado)" = "sem-driver" ]
  [ "$(grep -c '^apt-get update' "$STUB/apt.log")" -eq 2 ]
}

@test "T-INS-05ad: prazo: ubuntu-drivers que trava e morto no limite; estado falhou e saida 0 (o instalador nao para)" {
  touch "$STUB/install-lento"
  export DANOS_GPU_LIMITE_APT=1
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  [ "$(estado)" = "falhou ubuntu-drivers" ]
  [ ! -e "$RF/var/lib/danos/gpu-setup/concluido" ]
}

@test "T-INS-05ae: ambiente limpo: variaveis que desviam o ubuntu-drivers sao ignoradas, locale C e estado legivel com umask 077" {
  export UBUNTU_DRIVERS_SYS_DIR=/falso
  umask 077
  run gpu instalar
  [ "$status" -eq 0 ]
  [ -s "$STUB/ud.env" ]
  nao grep -qv '^env=vazio lc=C$' "$STUB/ud.env"
  [ "$(stat -c %a "$RF/var/lib/danos/gpu-setup")" = 755 ]
  [ "$(stat -c %a "$RF/var/lib/danos/gpu-setup/estado")" = 644 ]
}

@test "T-INS-05af: dpkg --configure -a (desligamento no meio do apt) so no servico do primeiro boot, nao no instalador" {
  run gpu instalar --calamares
  [ "$status" -eq 0 ]
  nao grep -q 'configure' "$STUB/dpkg-cmd.log"
  rm "$RF/var/lib/danos/gpu-setup/concluido"
  : > "$STUB/dpkg"
  run gpu instalar
  [ "$status" -eq 0 ]
  grep -qx 'dpkg --configure -a' "$STUB/dpkg-cmd.log"
}

@test "T-INS-05ag: o texto mostrado ao usuario nao cita Ubuntu (a excecao do T-MARCA-13 e so para o nome do comando)" {
  trecho="$(sed -n '/^avisar()/,/^}/p' "$SETUP")"
  [ -n "$trecho" ]
  nao grep -qi ubuntu <<< "$trecho"
}
# --- Arquivos reais do repositorio e o hook 0290 ---

preparar_rootfs() {
  HR="$BATS_TEST_TMPDIR/hook-rootfs"
  mkdir -p "$HR/usr/bin" "$HR/usr/lib/danos" "$HR/usr/lib/systemd/system" "$HR/usr/lib/systemd/user" \
    "$HR/etc/NetworkManager/dispatcher.d" "$HR/etc/calamares/modules"
  for b in ubuntu-drivers lspci mokutil notify-send; do
    printf '#!/bin/sh\n' > "$HR/usr/bin/$b"
    chmod 0755 "$HR/usr/bin/$b"
  done
  cp "$SETUP" "$HR/usr/lib/danos/"
  chmod 0755 "$HR/usr/lib/danos/danos-gpu-setup"
  cp "$INC/etc/NetworkManager/dispatcher.d/90-danos-gpu-setup" "$HR/etc/NetworkManager/dispatcher.d/"
  chmod 0755 "$HR/etc/NetworkManager/dispatcher.d/90-danos-gpu-setup"
  cp "$INC/etc/calamares/modules/shellprocess_danos-gpu.conf" "$HR/etc/calamares/modules/"
  cp "$INC/usr/lib/systemd/system/danos-gpu-setup.service" "$HR/usr/lib/systemd/system/"
  cp "$INC/usr/lib/systemd/user/danos-gpu-aviso.service" "$INC/usr/lib/systemd/user/danos-gpu-aviso.path" "$HR/usr/lib/systemd/user/"
}
hook() { DANOS_NVIDIA_ROOT="$HR" sh "$HOOK"; }

@test "T-INS-05v: o hook passa na imagem completa e habilita o servico e as units de usuario" {
  preparar_rootfs
  run hook
  [ "$status" -eq 0 ]
  [[ "$output" == *"nenhum pacote do driver na imagem"* ]]
  [ "$(systemctl --root="$HR" is-enabled danos-gpu-setup.service)" = enabled ]
  [ "$(systemctl --root="$HR" --global is-enabled danos-gpu-aviso.path)" = enabled ]
  [ "$(systemctl --root="$HR" --global is-enabled danos-gpu-aviso.service)" = enabled ]
}

@test "T-INS-05w: o hook reprova se faltar ferramenta, se o Calamares chamar outra coisa ou se o servico rodar no live" {
  preparar_rootfs
  rm "$HR/usr/bin/mokutil"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta mokutil"* ]]
  preparar_rootfs
  sed -i 's/ instalar --calamares"/ instalar"/' "$HR/etc/calamares/modules/shellprocess_danos-gpu.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"--calamares"* ]]
  preparar_rootfs
  sed -i 's/^dontChroot: false/dontChroot: true/' "$HR/etc/calamares/modules/shellprocess_danos-gpu.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"dontChroot: false"* ]]
  preparar_rootfs
  sed -i '/^ConditionPathExists=!\/rofs\/etc$/d' "$HR/usr/lib/systemd/system/danos-gpu-setup.service"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"fora do live"* ]]
  preparar_rootfs
  sed -i 's/^After=NetworkManager.service/After=NetworkManager.service\nWants=network-online.target/' "$HR/usr/lib/systemd/system/danos-gpu-setup.service"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"network-online"* ]]
}

@test "T-INS-05x: o hook reprova se o driver entrar na imagem (tamanho, #78)" {
  preparar_rootfs
  mkdir -p "$HR/usr/lib/x86_64-linux-gnu"
  : > "$HR/usr/lib/x86_64-linux-gnu/libnvidia-glcore.so.580"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"bibliotecas do driver da NVIDIA"* ]]
  preparar_rootfs
  : > "$HR/usr/bin/nvidia-smi"
  chmod 0755 "$HR/usr/bin/nvidia-smi"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"nvidia-smi"* ]]
}

@test "T-INS-05y: a lista de pacotes declara as ferramentas e nenhum pacote do driver" {
  for p in ubuntu-drivers-common pciutils mokutil; do
    grep -qx "$p" "$RAIZ/iso/config/package-lists/desktop.list.chroot"
  done
  if cat "$RAIZ"/iso/config/package-lists/*.list.chroot | grep -Eq '^[[:space:]]*(nvidia-|linux-modules-nvidia|libnvidia)'; then false; fi
}

@test "T-INS-05z: etapa do Calamares: shellprocess no sistema novo, na instancia danos-gpu, comando em modo instalador" {
  conf="$INC/etc/calamares/modules/shellprocess_danos-gpu.conf"
  grep -Eq '^dontChroot: false$' "$conf"
  grep -Eq '^  - command: "/usr/lib/danos/danos-gpu-setup instalar --calamares"$' "$conf"
  # Documentacao da sequencia: depois de packages, antes de initramfscfg e do bootloader.
  grep -q 'DEPOIS de `packages` e ANTES de `initramfscfg`' "$conf"
}

@test "T-INS-05aa: o dispatcher do NetworkManager so age em up, fora do live e sem a marca concluido" {
  d="$INC/etc/NetworkManager/dispatcher.d/90-danos-gpu-setup"
  grep -q '"\${2:-}" = up' "$d"
  grep -q 'concluido' "$d"
  grep -q '/rofs/etc' "$d"
  grep -q 'systemctl start --no-block danos-gpu-setup.service' "$d"
  run sh "$d" wlan0 down
  [ "$status" -eq 0 ]
}
