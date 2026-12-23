#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Configuracao propria do Calamares (#46, RF03, RNF06; T-INS-01 e T-INS-06 no CI, a instalacao inteira e na VM) e hook
# 0300-instalador-calamares. Roda sobre um rootfs de mentira com os arquivos REAIS do repositorio: se a sequencia ou um modulo citado
# faltar, a configuracao de um modulo sumir ou um valor de seguranca mudar, o CI reprova. Sem root.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0300-instalador-calamares.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"
MODULOS="welcome locale keyboard partition users summary finished mount unpackfs machineid fstab localecfg luksbootkeyfile displaymanager networkcfg hwclock shellprocess packages initramfscfg initramfs grubcfg contextualprocess bootloader umount"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/lib/x86_64-linux-gnu/calamares/modules"
  for m in $MODULOS; do mkdir -p "$RF/usr/lib/x86_64-linux-gnu/calamares/modules/$m"; done
  cp -r "$INC/etc" "$INC/usr" "$RF/"
  # O bootloader.conf e da base (#47); no teste basta existir.
  printf 'efiBootLoader: "grub"\n' > "$RF/etc/calamares/modules/bootloader.conf"
  SET="$RF/etc/calamares/settings.conf"
  MOD="$RF/etc/calamares/modules"
  # Estado do dpkg da imagem: os pacotes que o packages.conf remove estao instalados (como na ISO).
  mkdir -p "$RF/var/lib/dpkg"
  STATUS="$RF/var/lib/dpkg/status"
  for p in calamares-settings-kubuntu calamares-settings-ubuntu-common calamares-settings-ubuntu-common-data calamares calamares-data \
    libcalamaresui3.3 cifs-utils cryptsetup cryptsetup-initramfs; do
    printf 'Package: %s\nStatus: install ok installed\nVersion: 1\n\n' "$p" >> "$STATUS"
  done
}

hook() { DANOS_INSTALADOR_ROOT="$RF" sh "$HOOK"; }

@test "T-CAL-01: a configuracao do repositorio passa" {
  run hook
  [ "$status" -eq 0 ]
  [[ "$output" == *"instalador-calamares: ok"* ]]
}

@test "T-CAL-02: a sequencia de telas e a de execucao estao completas e na ordem do DanOS" {
  run awk '/^- show:/ { s = "show" } /^- exec:/ { s = "exec" } /^  - / { sub(/^  - /, ""); l[s] = l[s] " " $0 } END { print "show:" l["show"]; print "exec:" l["exec"] }' "$SET"
  [ "$status" -eq 0 ]
  [[ "${lines[0]}" == "show: welcome locale keyboard partition users summary finished" ]]
  [[ "${lines[1]}" == "exec: partition mount unpackfs machineid fstab locale keyboard shellprocess@danos-teclado localecfg shellprocess@danos-formatos luksbootkeyfile users displaymanager networkcfg hwclock shellprocess@danos-kernel shellprocess@danos-initrd packages shellprocess@danos-limpeza shellprocess@danos-gpu initramfscfg initramfs grubcfg contextualprocess@danos-efi bootloader shellprocess@danos-cdrom shellprocess@danos-logs umount" ]]
}

@test "T-CAL-03: cada passo da sequencia que sumir reprova a build" {
  for passo in welcome locale keyboard partition users summary finished; do
    cp "$SET" "$SET.orig"
    sed -i "0,/^  - $passo\$/{//d}" "$SET"
    run hook
    [ "$status" -ne 0 ]
    [[ "$output" == *"sequencia de telas"* ]]
    cp "$SET.orig" "$SET"
  done
  for passo in partition mount unpackfs machineid fstab shellprocess@danos-teclado localecfg shellprocess@danos-formatos luksbootkeyfile users displaymanager networkcfg hwclock \
    shellprocess@danos-kernel shellprocess@danos-initrd packages shellprocess@danos-limpeza shellprocess@danos-gpu initramfscfg initramfs grubcfg \
    contextualprocess@danos-efi bootloader shellprocess@danos-cdrom shellprocess@danos-logs umount; do
    cp "$SET" "$SET.orig"
    tac "$SET" | sed "0,/^  - $passo\$/{//d}" | tac > "$SET.novo" && mv "$SET.novo" "$SET"
    run hook
    [ "$status" -ne 0 ]
    [[ "$output" == *"sequencia de execucao"* ]]
    cp "$SET.orig" "$SET"
  done
}

@test "T-CAL-04: o driver da NVIDIA fica depois de packages e antes do initramfs; o bootloader depois do initramfs" {
  sed -i -e '/^  - shellprocess@danos-gpu$/d' -e 's/^  - initramfscfg$/  - initramfscfg\n  - shellprocess@danos-gpu/' "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"sequencia de execucao"* ]]
}

@test "T-CAL-05: a ordem trocada reprova (users antes de mount)" {
  tac "$SET" | sed '0,/^  - users$/{//d}' | tac > "$SET.novo" && mv "$SET.novo" "$SET"
  sed -i 's/^  - mount$/  - users\n  - mount/' "$SET"
  run hook
  [ "$status" -ne 0 ]
}

@test "T-CAL-06: a limpeza pos-instalacao (#217) faz parte da sequencia e nenhum outro passo extra e aceito" {
  grep -Eq '^  - shellprocess@danos-limpeza$' "$SET"
  sed -i '/^  - shellprocess@danos-limpeza$/d' "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"sequencia de execucao"* ]]
  cp "$INC/etc/calamares/settings.conf" "$SET"
  sed -i 's/^  - packages$/  - packages\n  - shellprocess@outro/' "$SET"
  run hook
  [ "$status" -ne 0 ]
  cp "$INC/etc/calamares/settings.conf" "$SET"
  sed -i '/^- id: danos-limpeza$/,+2d' "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem a instancia 'danos-limpeza'"* ]]
}
@test "T-CAL-07: modulo citado que o Calamares da imagem nao tem reprova" {
  rm -r "$RF/usr/lib/x86_64-linux-gnu/calamares/modules/luksbootkeyfile"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"nao tem o modulo 'luksbootkeyfile'"* ]]
}

@test "T-CAL-08: instancia sem arquivo de configuracao, ou citada sem instancia, reprova" {
  rm "$MOD/shellprocess_danos-kernel.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta /etc/calamares/modules/shellprocess_danos-kernel.conf"* ]]
  cp "$INC/etc/calamares/modules/shellprocess_danos-kernel.conf" "$MOD/"
  sed -i '/^- id: danos-efi$/,+2d' "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem a instancia 'danos-efi'"* ]]
}

@test "T-CAL-09: arquivo de configuracao de modulo que sumir reprova" {
  for c in welcome locale keyboard partition users unpackfs displaymanager packages mount fstab machineid grubcfg umount finished bootloader; do
    mv "$MOD/$c.conf" "$MOD/$c.conf.bak"
    run hook
    [ "$status" -ne 0 ]
    [[ "$output" == *"falta /etc/calamares/modules/$c.conf"* ]]
    mv "$MOD/$c.conf.bak" "$MOD/$c.conf"
  done
}

@test "T-CAL-10: arquivo da base no lugar do nosso (sem a licenca MIT) reprova" {
  printf 'doAutologin: false\n' > "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"users.conf nao e o do DanOS"* ]]
}

@test "T-CAL-11: OEM, Snap, selecao de pacotes e espelho automatico na sequencia reprovam" {
  for item in oem pkgselect pkgselect_snap automirror 'contextualprocess@pkgselect_snap_action' 'shellprocess@oemprep'; do
    cp "$SET" "$SET.orig"
    sed -i "s/^  - umount\$/  - $item\n  - umount/" "$SET"
    run hook
    [ "$status" -ne 0 ]
    cp "$SET.orig" "$SET"
  done
  sed -i 's/^oem-setup: false/oem-setup: true/' "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"oem-setup"* ]]
}

@test "T-CAL-12: o settings.conf da base (sem a marca do DanOS) reprova" {
  printf -- '---\nmodules-search: [ local ]\nsequence:\n- show:\n  - welcome\n' > "$SET"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"nao e o do DanOS"* ]]
}

@test "T-CAL-13: as sobras de OEM, Snap, pkgselect e automirror da base saem na build" {
  touch "$RF/etc/calamares/oemconfig.tar.gz" "$MOD/oemid.conf" "$MOD/users.conf.oem" "$MOD/pkgselect_context.conf" "$MOD/pkgselect_snap_context.conf" \
    "$MOD/automirror.conf" "$MOD/shellprocess_oemprep.conf" "$MOD/shellprocess_logs.conf" "$MOD/shellprocess_rmcdrom.conf"
  mkdir -p "$RF/usr/bin"; touch "$RF/usr/bin/calamares-launch-oem"
  run hook
  [ "$status" -eq 0 ]
  for f in etc/calamares/oemconfig.tar.gz etc/calamares/modules/oemid.conf etc/calamares/modules/users.conf.oem etc/calamares/modules/pkgselect_context.conf \
    etc/calamares/modules/pkgselect_snap_context.conf etc/calamares/modules/automirror.conf etc/calamares/modules/shellprocess_oemprep.conf \
    etc/calamares/modules/shellprocess_logs.conf etc/calamares/modules/shellprocess_rmcdrom.conf usr/bin/calamares-launch-oem; do
    [ ! -e "$RF/$f" ]
  done
}

@test "T-CAL-14 (T-INS-06): login automatico, senha de root e senha curta reprovam" {
  sed -i 's/^doAutologin: false/doAutologin: true/' "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"doAutologin: false"* ]]
  cp "$INC/etc/calamares/modules/users.conf" "$MOD/"
  sed -i 's/^setRootPassword: false/setRootPassword: true/' "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  cp "$INC/etc/calamares/modules/users.conf" "$MOD/"
  sed -i 's/minLength: 8/minLength: 4/' "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"minLength precisa ser 8"* ]]
  cp "$INC/etc/calamares/modules/users.conf" "$MOD/"
  sed -i 's/^allowWeakPasswords: false/allowWeakPasswords: true/' "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  # D3 (R28-1): no Calamares do Ubuntu allowWeakPasswordsDefault false faz a senha curta so gerar aviso.
  cp "$INC/etc/calamares/modules/users.conf" "$MOD/"
  sed -i 's/^allowWeakPasswordsDefault: true/allowWeakPasswordsDefault: false/' "$MOD/users.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"allowWeakPasswordsDefault: true"* ]]
}

@test "T-CAL-15: nao ha senha padrao nem usuario pronto no users.conf" {
  ! grep -Eiq '^[[:space:]]*(password|rootPassword|presets|loginName|fullName):' "$INC/etc/calamares/modules/users.conf"
}

@test "T-CAL-16: particionamento: apagar o disco, ext4 padrao, btrfs oferecido, swap so none e file, LUKS2 nas opcoes automaticas" {
  for troca in 's/^initialPartitioningChoice: erase/initialPartitioningChoice: none/' 's/^defaultFileSystemType: "ext4"/defaultFileSystemType: "btrfs"/' \
    's/^initialSwapChoice: none/initialSwapChoice: file/' 's/^enableLuksAutomatedPartitioning: true/enableLuksAutomatedPartitioning: false/' 's/^preCheckEncryption: false/preCheckEncryption: true/' 's/^luksGeneration: luks2/luksGeneration: luks1/' \
    's/\["ext4", "btrfs"\]/["ext4", "btrfs", "xfs"]/' 's#"/boot/efi"#"/boot"#' 's/^    - file$/    - small/'; do
    cp "$INC/etc/calamares/modules/partition.conf" "$MOD/"
    sed -i "$troca" "$MOD/partition.conf"
    run hook
    [ "$status" -ne 0 ]
  done
}

@test "T-CAL-17: origem do sistema e sessao: squashfs da ISO, sddm e plasma" {
  sed -i 's#/cdrom/casper/filesystem.squashfs#/cdrom/casper/outro.squashfs#' "$MOD/unpackfs.conf"
  run hook
  [ "$status" -ne 0 ]
  cp "$INC/etc/calamares/modules/unpackfs.conf" "$MOD/"
  sed -i 's/- sddm/- lightdm/' "$MOD/displaymanager.conf"
  run hook
  [ "$status" -ne 0 ]
}

@test "T-CAL-18: sem telemetria: GeoIP e consulta de rede nas telas reprovam" {
  sed -i 's/style: "none"/style: "json"/' "$MOD/locale.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"geoip.style precisa ser none"* ]]
  cp "$INC/etc/calamares/modules/locale.conf" "$MOD/"
  printf '    internetCheckUrl: https://exemplo.invalid\n' >> "$MOD/welcome.conf"
  run hook
  [ "$status" -ne 0 ]
  cp "$INC/etc/calamares/modules/welcome.conf" "$MOD/"
  sed -i 's/^        - power$/        - power\n        - internet/' "$MOD/welcome.conf"
  run hook
  [ "$status" -ne 0 ]
}

@test "T-CAL-19: packages remove a lista da #28" {
  sed -i '/calamares-data/d' "$MOD/packages.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"calamares-data"* ]]
}

@test "T-CAL-20: o fuso inicial e America/Sao_Paulo (padrao do dono) e o teclado parte do layout do live" {
  grep -Eq '^region: "America"$' "$INC/etc/calamares/modules/locale.conf"
  grep -Eq '^zone: "Sao_Paulo"$' "$INC/etc/calamares/modules/locale.conf"
  grep -Eq '^guessLayout: false$' "$INC/etc/calamares/modules/keyboard.conf"
  grep -Eq '^writeEtcDefaultKeyboard: true$' "$INC/etc/calamares/modules/keyboard.conf"
  grep -Eq '^useLocale1: false$' "$INC/etc/calamares/modules/keyboard.conf"
}

@test "T-CAL-21: a etapa danos-gpu (#50) esta na sequencia com o arquivo do PR #222" {
  grep -Eq '^  - shellprocess@danos-gpu$' "$INC/etc/calamares/settings.conf"
  grep -Fq 'config: shellprocess_danos-gpu.conf' "$INC/etc/calamares/settings.conf"
  grep -Eq 'danos-gpu-setup instalar --calamares' "$INC/etc/calamares/modules/shellprocess_danos-gpu.conf"
}

@test "T-CAL-22: a limpeza pos-instalacao (#217) esta ligada logo depois de packages, com a instancia e o arquivo do modulo" {
  grep -Eq '^  - shellprocess@danos-limpeza$' "$SET"
  grep -Fq 'config: shellprocess_danos-limpeza.conf' "$SET"
  [ -f "$MOD/shellprocess_danos-limpeza.conf" ]
  run awk '/^- exec:/ { e = 1 } e && /^  - / { print $2 }' "$SET"
  [[ "$output" == *"packages"$'\n'"shellprocess@danos-limpeza"$'\n'"shellprocess@danos-gpu"* ]]
}
@test "T-CAL-23: nenhum arquivo da configuracao e da base (todos com SPDX MIT e sem texto de licenca GPL)" {
  for f in "$INC"/etc/calamares/settings.conf "$INC"/etc/calamares/modules/*.conf "$INC/usr/lib/danos/instalador/copiar-logs" \
    "$INC/usr/lib/danos/instalador/teclado-xwayland" "$INC/usr/lib/danos/instalador/ajustar-formatos" "$INC/usr/lib/danos/instalador/herdar-modelo-teclado" "$INC/etc/xdg/autostart/danos-teclado-xwayland.desktop"; do
    grep -Eq '^# SPDX-[L]icense-Identifier: MIT$' "$f"
    ! grep -Eqi 'GNU General Public' "$f" || { echo "$f"; false; }
  done
}

@test "T-CAL-24: sem o disco da ISO o EFI nao instala o GRUB: o passo de EFI usa o cdrom.sources e so em UEFI" {
  c="$INC/etc/calamares/modules/contextualprocess_danos-efi.conf"
  grep -Eq '^    bios: "/bin/true"$' "$c"
  grep -Fq 'grub-efi-amd64-signed shim-signed' "$c"
  grep -Fq 'cdrom.sources' "$c"
  grep -Eq '^    - device: /cdrom$' "$INC/etc/calamares/modules/mount.conf"
}

@test "T-CAL-25: copiar-logs grava em /var/log/danos-installer e nunca falha a instalacao" {
  d="$BATS_TEST_TMPDIR/novo"; mkdir -p "$d/var/lib/dpkg" "$BATS_TEST_TMPDIR/home/.cache/calamares"
  printf 'Package: x\n' > "$d/var/lib/dpkg/status"
  printf 'log da sessao\n' > "$BATS_TEST_TMPDIR/home/.cache/calamares/session.log"
  HOME="$BATS_TEST_TMPDIR/home" run sh "$INC/usr/lib/danos/instalador/copiar-logs" "$d"
  [ "$status" -eq 0 ]
  [ -f "$d/var/log/danos-installer/calamares-session.log" ]
  [ "$(stat -c %a "$d/var/log/danos-installer/calamares-session.log")" = 600 ]
  zcat "$d/var/log/danos-installer/pacotes-iniciais.gz" | grep -q 'Package: x'
  run sh "$INC/usr/lib/danos/instalador/copiar-logs" "$BATS_TEST_TMPDIR/nao-existe"
  [ "$status" -eq 0 ]
  run sh "$INC/usr/lib/danos/instalador/copiar-logs"
  [ "$status" -eq 0 ]
}

@test "T-CAL-26 (D1): pacote em remove que nao esta instalado na imagem reprova (o apt-get remove abortaria a instalacao)" {
  run hook
  [ "$status" -eq 0 ]
  [[ "$output" == *"packages.conf remove (todos instalados na imagem): calamares-settings-kubuntu "* ]]
  ! grep -Eq 'kubuntu-installer-prompt|hunspell-' "$INC/etc/calamares/modules/packages.conf"
  # O nome que derrubou a instalacao na VM.
  sed -i 's/^        - cifs-utils$/        - cifs-utils\n        - kubuntu-installer-prompt/' "$MOD/packages.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"'kubuntu-installer-prompt' esta em remove mas nao esta instalado na imagem"* ]]
  # Pacote que saiu da imagem (removido com configuracao sobrando) tambem reprova.
  cp "$INC/etc/calamares/modules/packages.conf" "$MOD/"
  sed -i '/^Package: cifs-utils$/{n;s/.*/Status: deinstall ok config-files/}' "$STATUS"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"'cifs-utils' esta em remove"* ]]
}

@test "T-CAL-27 (D1): expressao regular em remove reprova; sem o estado do dpkg tambem" {
  sed -i 's/^        - cifs-utils$/        - cifs-utils\n        - "^live-*"/' "$MOD/packages.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem expressao regular"* ]]
  # Curinga que casaria com um arquivo do diretorio atual nao escapa da conferencia.
  cp "$INC/etc/calamares/modules/packages.conf" "$MOD/"
  sed -i 's/^        - cifs-utils$/        - cifs-utils\n        - cifs-util*/' "$MOD/packages.conf"
  mkdir -p "$BATS_TEST_TMPDIR/cwd"; : > "$BATS_TEST_TMPDIR/cwd/cifs-utils"
  run sh -c 'cd "$1" && DANOS_INSTALADOR_ROOT="$2" sh "$3"' _ "$BATS_TEST_TMPDIR/cwd" "$RF" "$HOOK"
  [ "$status" -ne 0 ]
  [[ "$output" == *"'cifs-util*'"* ]]
  cp "$INC/etc/calamares/modules/packages.conf" "$MOD/"
  rm "$STATUS"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta /var/lib/dpkg/status"* ]]
}

@test "T-CAL-28 (D2): sem o passo do live que passa o layout ao Xwayland, ou com useLocale1, a build reprova" {
  rm "$RF/etc/xdg/autostart/danos-teclado-xwayland.desktop"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"danos-teclado-xwayland.desktop"* ]]
  cp -r "$INC/etc/xdg" "$RF/etc/"
  rm "$RF/usr/lib/danos/instalador/teclado-xwayland"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta /usr/lib/danos/instalador/teclado-xwayland"* ]]
  cp "$INC/usr/lib/danos/instalador/teclado-xwayland" "$RF/usr/lib/danos/instalador/"
  sed -i 's/^useLocale1: false/useLocale1: true/' "$MOD/keyboard.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"useLocale1: false"* ]]
}

@test "T-CAL-29 (D2): teclado-xwayland passa ao Xwayland o layout do /etc/default/keyboard, so no live" {
  b="$BATS_TEST_TMPDIR/bin"; mkdir -p "$b"
  printf '#!/bin/sh\necho "$*" >> "%s"\n' "$BATS_TEST_TMPDIR/xkb.log" > "$b/setxkbmap"; chmod +x "$b/setxkbmap"
  printf 'XKBMODEL="pc105"\nXKBLAYOUT="br"\nXKBVARIANT="abnt2"\nXKBOPTIONS=""\n' > "$BATS_TEST_TMPDIR/keyboard"
  mkdir -p "$BATS_TEST_TMPDIR/rofs/etc" # o live: o squashfs do casper em /rofs (o cmdline do live nao tem boot=casper, medido na VM)
  x="$INC/usr/lib/danos/instalador/teclado-xwayland"
  export DANOS_TECLADO_ARQ="$BATS_TEST_TMPDIR/keyboard" DANOS_TECLADO_ROFS="$BATS_TEST_TMPDIR/rofs/etc"
  PATH="$b:$PATH" DISPLAY=:0 run sh "$x"
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/xkb.log")" = "-layout br -model pc105 -variant abnt2" ]
  # Instalado (sem /rofs/etc), sem DISPLAY ou com valor estranho: nada.
  : > "$BATS_TEST_TMPDIR/xkb.log"
  DANOS_TECLADO_ROFS="$BATS_TEST_TMPDIR/nao-existe" PATH="$b:$PATH" DISPLAY=:0 run sh "$x"
  [ "$status" -eq 0 ]
  [ ! -s "$BATS_TEST_TMPDIR/xkb.log" ]
  PATH="$b:$PATH" DISPLAY='' run sh "$x"
  [ "$status" -eq 0 ]
  printf 'XKBLAYOUT="br;reboot"\n' > "$BATS_TEST_TMPDIR/keyboard"
  PATH="$b:$PATH" DISPLAY=:0 run sh "$x"
  [ "$status" -eq 0 ]
  [ ! -s "$BATS_TEST_TMPDIR/xkb.log" ]
  # Sem o /etc/default/keyboard: sai sem erro e sem chamar o setxkbmap.
  DANOS_TECLADO_ARQ="$BATS_TEST_TMPDIR/sem-keyboard" PATH="$b:$PATH" DISPLAY=:0 run sh "$x"
  [ "$status" -eq 0 ]
  [ ! -s "$BATS_TEST_TMPDIR/xkb.log" ]
  # setxkbmap que falha nao derruba a sessao.
  printf 'XKBLAYOUT="us"\n' > "$BATS_TEST_TMPDIR/keyboard"
  printf '#!/bin/sh\nexit 1\n' > "$b/setxkbmap"
  PATH="$b:$PATH" DISPLAY=:0 run sh "$x"
  [ "$status" -eq 0 ]
  [[ "$output" == *"setxkbmap falhou"* ]]
}

@test "T-CAL-30 (D5): com o fuso inicial e idioma ingles os formatos seguem o idioma; fuso ou formatos escolhidos ficam" {
  x="$INC/usr/lib/danos/instalador/ajustar-formatos"
  d="$BATS_TEST_TMPDIR/alvo"; mkdir -p "$d/etc/default"
  export DANOS_FORMATOS_ROOT="$d"
  escreve() { # LANG LC fuso
    { printf 'LANG=%s\n' "$1"; for k in NUMERIC TIME MONETARY PAPER NAME ADDRESS TELEPHONE MEASUREMENT IDENTIFICATION; do printf 'LC_%s=%s\n' "$k" "$2"; done; } > "$d/etc/default/locale"
    cp "$d/etc/default/locale" "$d/etc/locale.conf"
    ln -sfn "/usr/share/zoneinfo/$3" "$d/etc/localtime"
  }
  escreve en_US.UTF-8 pt_BR.UTF-8 America/Sao_Paulo
  run sh "$x"
  [ "$status" -eq 0 ]
  [[ "$output" == *"formatos (LC_*) seguem o idioma: en_US.UTF-8"* ]]
  [ "$(grep -c '^LC_[A-Z]*=en_US.UTF-8$' "$d/etc/default/locale")" -eq 9 ]
  [ "$(grep -c '^LC_[A-Z]*=en_US.UTF-8$' "$d/etc/locale.conf")" -eq 9 ]
  grep -qx 'LANG=en_US.UTF-8' "$d/etc/default/locale"
  # pt-BR: nada muda.
  escreve pt_BR.UTF-8 pt_BR.UTF-8 America/Sao_Paulo
  run sh "$x"
  [ "$status" -eq 0 ]
  [ "$(grep -c '=pt_BR.UTF-8$' "$d/etc/default/locale")" -eq 10 ]
  # Fuso trocado pela pessoa: os formatos do Calamares ficam.
  escreve en_US.UTF-8 pt_BR.UTF-8 Europe/Berlin
  run sh "$x"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^LC_[A-Z]*=pt_BR.UTF-8$' "$d/etc/default/locale")" -eq 9 ]
  # Formatos misturados (escolhidos na tela): ficam.
  escreve en_US.UTF-8 pt_BR.UTF-8 America/Sao_Paulo
  sed -i 's/^LC_TIME=.*/LC_TIME=en_GB.UTF-8/' "$d/etc/default/locale"
  run sh "$x"
  [ "$status" -eq 0 ]
  grep -qx 'LC_NUMERIC=pt_BR.UTF-8' "$d/etc/default/locale"
  # Sem arquivo: nunca falha a instalacao.
  rm -f "$d/etc/default/locale" "$d/etc/locale.conf"
  run sh "$x"
  [ "$status" -eq 0 ]
  # O passo esta logo depois do localecfg e roda no sistema instalado.
  run awk '/^- exec:/ { e = 1 } e && /^  - / { print $2 }' "$SET"
  [[ "$output" == *"localecfg"$'\n'"shellprocess@danos-formatos"$'\n'"luksbootkeyfile"* ]]
  grep -q '^dontChroot: false$' "$INC/etc/calamares/modules/shellprocess_danos-formatos.conf"
}

@test "T-CAL-31 (R29-3): o instalado herda o modelo do live (abnt2 no pt-BR), a English fica pc105, e escolha da pessoa fica" {
  x="$INC/usr/lib/danos/instalador/herdar-modelo-teclado"
  d="$BATS_TEST_TMPDIR/alvo"; mkdir -p "$d/etc/default" "$d/etc/X11/xorg.conf.d"
  export DANOS_TECLADO_LIVE="$BATS_TEST_TMPDIR/live-keyboard"
  export DANOS_XKB_LST="$BATS_TEST_TMPDIR/base.lst"
  printf '! model\n  pc104           Generic 104-key PC\n  pc105           Generic 105-key PC\n  abnt2           Brazilian ABNT2\n\n! layout\n  br              Portuguese (Brazil)\n  us              English (US)\n' > "$DANOS_XKB_LST"
  live() { printf 'XKBMODEL="%s"\nXKBLAYOUT="%s"\nXKBVARIANT=""\nXKBOPTIONS="lv3:ralt_switch"\nBACKSPACE="guess"\n' "$1" "$2" > "$DANOS_TECLADO_LIVE"; }
  # O que o passo keyboard do Calamares grava no destino (o modelo da lista, pc105 por padrao).
  alvo() { # modelo layout
    printf '# KEYBOARD CONFIGURATION FILE\nXKBMODEL="%s"\nXKBLAYOUT="%s"\nXKBVARIANT=""\nXKBOPTIONS=""\n\nBACKSPACE="guess"\n' "$1" "$2" > "$d/etc/default/keyboard"
    printf 'Section "InputClass"\n        Identifier "system-keyboard"\n        MatchIsKeyboard "on"\n        Option "XkbLayout" "%s"\n        Option "XkbModel" "%s"\nEndSection\n' "$2" "$1" > "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  }
  # Entrada pt-BR: o live tem abnt2 e o Calamares gravou pc105: passa a abnt2, no /etc/default/keyboard e no Xorg.
  live abnt2 br; alvo pc105 br
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  [[ "$output" == *"modelo do teclado herdado do live: abnt2"* ]]
  grep -qx 'XKBMODEL="abnt2"' "$d/etc/default/keyboard"
  grep -qx 'XKBLAYOUT="br"' "$d/etc/default/keyboard"
  grep -qx 'BACKSPACE="guess"' "$d/etc/default/keyboard"
  grep -q 'Option "XkbModel" "abnt2"' "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  grep -q 'Option "XkbLayout" "br"' "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  # Entrada English (US): o live tem pc105, nada muda.
  live pc105 us; alvo pc105 us
  cp "$d/etc/default/keyboard" "$BATS_TEST_TMPDIR/antes"
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  cmp "$d/etc/default/keyboard" "$BATS_TEST_TMPDIR/antes"
  grep -q 'Option "XkbModel" "pc105"' "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  # Layout trocado na tela (live br, instalado us): o modelo abnt2 nao vale para o layout us, fica pc105.
  live abnt2 br; alvo pc105 us
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="pc105"' "$d/etc/default/keyboard"
  # Modelo escolhido na tela (diferente de pc105): fica.
  live abnt2 br; alvo pc104 br
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="pc104"' "$d/etc/default/keyboard"
  # Sem o 00-keyboard.conf, sem o arquivo do live ou do destino, sem raiz, valor estranho: nunca falha a instalacao.
  live abnt2 br; alvo pc105 br; rm "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="abnt2"' "$d/etc/default/keyboard"
  alvo pc105 br
  DANOS_TECLADO_LIVE="$BATS_TEST_TMPDIR/nao-existe" run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="pc105"' "$d/etc/default/keyboard"
  rm "$d/etc/default/keyboard"
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  run sh "$x"
  [ "$status" -eq 0 ]
  live 'abnt2;reboot' br; alvo pc105 br
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="pc105"' "$d/etc/default/keyboard"
  # Modelo que nao e do XKB (fora da lista, com virgula, com caractere de shell): nao e gravado como root.
  for ruim in zzz9 'abnt2,pc105' 'abnt2&x' 'abnt2/x' 'abnt2\\1'; do
    live "$ruim" br; alvo pc105 br
    run sh "$x" "$d"
    [ "$status" -eq 0 ]
    grep -qx 'XKBMODEL="pc105"' "$d/etc/default/keyboard"
    grep -q 'Option "XkbModel" "pc105"' "$d/etc/X11/xorg.conf.d/00-keyboard.conf"
  done
  # Live em English (US) com um modelo da lista: o instalado nao e tocado.
  live pc104 us; alvo pc105 us
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="pc105"' "$d/etc/default/keyboard"
  # Sem a lista do XKB no live, vale o formato do nome (abnt2 passa).
  live abnt2 br; alvo pc105 br
  DANOS_XKB_LST="$BATS_TEST_TMPDIR/nao-existe.lst" run sh "$x" "$d"
  [ "$status" -eq 0 ]
  grep -qx 'XKBMODEL="abnt2"' "$d/etc/default/keyboard"
  # O passo vem logo depois do keyboard e roda no live, com a raiz do sistema novo.
  run awk '/^- exec:/ { e = 1 } e && /^  - / { print $2 }' "$SET"
  [[ "$output" == *"keyboard"$'\n'"shellprocess@danos-teclado"$'\n'"localecfg"* ]]
  grep -q '^dontChroot: true$' "$INC/etc/calamares/modules/shellprocess_danos-teclado.conf"
  grep -Fq 'command: "/usr/lib/danos/instalador/herdar-modelo-teclado ${ROOT}"' "$INC/etc/calamares/modules/shellprocess_danos-teclado.conf"
  # O hook reprova a build sem o script ou com o passo no chroot.
  rm "$RF/usr/lib/danos/instalador/herdar-modelo-teclado"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta /usr/lib/danos/instalador/herdar-modelo-teclado"* ]]
  cp "$INC/usr/lib/danos/instalador/herdar-modelo-teclado" "$RF/usr/lib/danos/instalador/"
  sed -i 's/^dontChroot: true$/dontChroot: false/' "$MOD/shellprocess_danos-teclado.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"dontChroot: true"* ]]
}

@test "T-CAL-32 (R29-3): o modelo herdado tambem vai para [Layout] Model= do /etc/xdg/kxkbrc (KWin), preservando o resto; English nao grava" {
  x="$INC/usr/lib/danos/instalador/herdar-modelo-teclado"
  d="$BATS_TEST_TMPDIR/alvo"; mkdir -p "$d/etc/default"
  export DANOS_TECLADO_LIVE="$BATS_TEST_TMPDIR/live-keyboard"
  export DANOS_XKB_LST="$BATS_TEST_TMPDIR/base.lst"
  printf '! model\n  pc105  Generic 105-key PC\n  abnt2  Brazilian ABNT2\n' > "$DANOS_XKB_LST"
  live() { printf 'XKBMODEL="%s"\nXKBLAYOUT="%s"\n' "$1" "$2" > "$DANOS_TECLADO_LIVE"; }
  alvo() { printf 'XKBMODEL="%s"\nXKBLAYOUT="%s"\n' "$1" "$2" > "$d/etc/default/keyboard"; }
  k="$d/etc/xdg/kxkbrc"
  # Sem kxkbrc (nem o diretorio): criado so com o modelo.
  live abnt2 br; alvo pc105 br
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  [ "$(cat "$k")" = $'[Layout]\nModel=abnt2' ]
  # Arquivo existente com outras chaves e secoes: so o Model entra, em [Layout].
  rm -rf "$d/etc/xdg"; mkdir -p "$d/etc/xdg"; alvo pc105 br
  printf '[General]\nA=1\n\n[Layout]\nLayoutList=br\nUse=true\n\n[Outra]\nB=2\n' > "$k"
  run sh "$x" "$d"
  [ "$status" -eq 0 ]
  [ "$(cat "$k")" = $'[General]\nA=1\n\n[Layout]\nLayoutList=br\nUse=true\n\nModel=abnt2\n[Outra]\nB=2' ]
  [ ! -e "$k.danos-novo" ]
  # Model= ja existente em [Layout]: trocado; [Layout] por ultimo sem Model: acrescentado no fim; sem [Layout]: secao nova.
  alvo pc105 br; printf '[Layout]\nModel=pc104\nUse=true\n' > "$k"
  run sh "$x" "$d"
  [ "$(cat "$k")" = $'[Layout]\nModel=abnt2\nUse=true' ]
  alvo pc105 br; printf '[Outra]\nB=2\n[Layout]\nUse=true\n' > "$k"
  run sh "$x" "$d"
  [ "$(cat "$k")" = $'[Outra]\nB=2\n[Layout]\nUse=true\nModel=abnt2' ]
  alvo pc105 br; printf '[Outra]\nModel=x\n' > "$k"
  run sh "$x" "$d"
  [ "$(cat "$k")" = $'[Outra]\nModel=x\n[Layout]\nModel=abnt2' ]
  # English (US), layout trocado, modelo escolhido ou modelo invalido: o kxkbrc nao e criado nem mexido.
  rm -rf "$d/etc/xdg"
  live pc105 us; alvo pc105 us
  run sh "$x" "$d"
  [ ! -e "$k" ]
  live abnt2 br; alvo pc105 us
  run sh "$x" "$d"
  [ ! -e "$k" ]
  alvo pc104 br
  run sh "$x" "$d"
  [ ! -e "$k" ]
  live 'abnt2;reboot' br; alvo pc105 br
  run sh "$x" "$d"
  [ ! -e "$k" ]
}

# --- LUKS (#48, RF04, T-INS-03) ---

@test "T-CAL-33 (#48): LUKS2 nas opcoes automaticas, caixa desmarcada, /boot separado ext4 sem cifra e raiz cifravel" {
  run hook
  [ "$status" -eq 0 ]
  grep -Eq '^enableLuksAutomatedPartitioning: true$' "$MOD/partition.conf"
  grep -Eq '^luksGeneration: luks2$' "$MOD/partition.conf"
  grep -Eq '^preCheckEncryption: false$' "$MOD/partition.conf"
  grep -Eq '^      noEncrypt: true$' "$MOD/partition.conf"
  grep -Eq '^      mountPoint: "/boot"$' "$MOD/partition.conf"
}

@test "T-CAL-34 (#48): sem /boot separado, ou /boot cifrado, ou nao ext4, ou sem tamanho, a build reprova" {
  for troca in '/^    - name: "boot"$/,/^      size: 2G$/d' 's/^      noEncrypt: true$/      noEncrypt: false/' \
    's/^      filesystem: "ext4"$/      filesystem: "btrfs"/' 's/^      size: 2G$/      size: 100%/'; do
    cp "$INC/etc/calamares/modules/partition.conf" "$MOD/"
    sed -i "$troca" "$MOD/partition.conf"
    run hook
    [ "$status" -ne 0 ]
    [[ "$output" == *"partition.conf"* ]]
  done
}

@test "T-CAL-35 (#48): a raiz com noEncrypt reprova (ela e o volume cifrado)" {
  cp "$INC/etc/calamares/modules/partition.conf" "$MOD/"
  sed -i '/^    - name: "DanOS"$/a\      noEncrypt: true' "$MOD/partition.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"a raiz nao pode ter noEncrypt"* ]]
}

@test "T-CAL-36 (#48): sem cryptsetup ou cryptsetup-initramfs na imagem a build reprova; Status nao instalado tambem" {
  for p in cryptsetup cryptsetup-initramfs; do
    cp "$STATUS" "$STATUS.ok"
    awk -v p="$p" 'BEGIN { RS = ""; ORS = "\n\n" } $0 !~ ("Package: " p "\n")' "$STATUS.ok" > "$STATUS"
    run hook
    [ "$status" -ne 0 ]
    [[ "$output" == *"o pacote $p nao esta instalado"* ]]
    cp "$STATUS.ok" "$STATUS"
  done
  sed -i '/^Package: cryptsetup-initramfs$/{n;s/install ok installed/deinstall ok config-files/}' "$STATUS"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"cryptsetup-initramfs nao esta instalado"* ]]
}

@test "T-CAL-37 (#48): o luksbootkeyfile fica na sequencia e o crypttab sai com luks; sem eles reprova" {
  grep -Eq '^  - luksbootkeyfile$' "$SET"
  sed -i 's/^crypttabOptions: luks$/crypttabOptions: discard/' "$MOD/fstab.conf"
  run hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"fstab.conf: precisa de 'crypttabOptions: luks'"* ]]
}

@test "T-CAL-38 (#48): a doc de LUKS existe com recuperacao, senha errada, LUKS2 e o roteiro de VM" {
  d="$RAIZ/docs/instalador-luks.md"
  [ -f "$d" ]
  for termo in 'luksOpen' 'luksAddKey' 'cryptsetup-initramfs' 'LUKS2' 'T-INS-03' 'UEFI' 'BIOS' 'btrfs' 'Se esquecer esta senha'; do
    grep -Fq -- "$termo" "$d"
  done
}
