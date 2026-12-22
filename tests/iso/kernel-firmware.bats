#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0350-kernel-firmware (#69, T-HW-03): a imagem leva o kernel linux-generic da serie 7.0, o firmware completo (Wi-Fi, Bluetooth,
# GPU e audio das familias comuns), o microcode da Intel e da AMD, e nenhum parametro de kernel desliga mitigacao de CPU. Roda sobre
# um rootfs de mentira, sem root. Os testes sobre o iso/packages.lock e as listas conferem os arquivos REAIS do repositorio e reprovam
# o CI se o kernel ou o firmware esperados sairem da ISO.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0350-kernel-firmware.hook.chroot"
LOCK="$RAIZ/iso/packages.lock"
LISTAS="$RAIZ/iso/config/package-lists"
DOC="$RAIZ/docs/kernel-firmware.md"

# Pacotes que o dpkg precisa mostrar como instalados.
PACOTES="linux-generic linux-image-generic linux-firmware intel-microcode amd64-microcode wireless-regdb firmware-sof-signed"

# Um arquivo de cada familia (nomes de arquivo reais do linux-firmware 20260319, comprimidos em .zst como no Ubuntu).
# Cada linha: pacote do Ubuntu|arquivo em /usr/lib/firmware.
FIRMWARE="linux-firmware-intel-wireless|iwlwifi-cc-a0-77.ucode.zst
linux-firmware-intel-wireless|intel/iwlwifi/iwlwifi-so-a0-gf-a0-73.ucode.zst
linux-firmware-intel-wireless|intel/iwlwifi/iwlwifi-bz-b0-fm-c0-101.ucode.zst
linux-firmware-intel-wireless|intel/ibt-0041-0041.sfi.zst
linux-firmware-realtek|rtw88/rtw8822c_fw.bin.zst
linux-firmware-realtek|rtw89/rtw8852c_fw-2.bin.zst
linux-firmware-realtek|rtl_bt/rtl8822cu_fw.bin.zst
linux-firmware-realtek|rtl_nic/rtl8125b-2.fw.zst
linux-firmware-mediatek|mediatek/WIFI_RAM_CODE_MT7961_1.bin.zst
linux-firmware-mediatek|mediatek/mt7925/WIFI_RAM_CODE_MT7925_1_1.bin.zst
linux-firmware-mediatek|mediatek/BT_RAM_CODE_MT7961_1_2_hdr.bin.zst
linux-firmware-broadcom-wireless|brcm/brcmfmac4356-pcie.bin.zst
linux-firmware-broadcom-wireless|brcm/brcmfmac43455-sdio.bin.zst
linux-firmware-broadcom-wireless|brcm/BCM-0a5c-6410.hcd.zst
linux-firmware-amd-graphics|amdgpu/gc_11_0_0_pfp.bin.zst
linux-firmware-amd-graphics|amdgpu/renoir_pfp.bin.zst
linux-firmware-intel-graphics|i915/adlp_guc_70.bin.zst
linux-firmware-intel-graphics|xe/bmg_guc_70.bin.zst
linux-firmware-nvidia-graphics|nvidia/ga102/gsp/gsp-570.144.bin.zst
firmware-sof-signed|intel/sof-tplg/sof-acp.tplg"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/var/lib/dpkg" "$RF/usr/lib/modules/7.0.0-30-generic" "$RF/usr/lib/firmware" "$RF/usr/share/initramfs-tools/hooks" "$RF/etc/default"
  : > "$RF/var/lib/dpkg/status"
  for p in $PACOTES; do
    printf 'Package: %s\nStatus: install ok installed\nVersion: 1\n\n' "$p" >> "$RF/var/lib/dpkg/status"
  done
  : > "$RF/usr/lib/modules/7.0.0-30-generic/modules.dep"
  local linha
  while IFS= read -r linha; do
    mkdir -p "$RF/usr/lib/firmware/$(dirname "${linha#*|}")"
    : > "$RF/usr/lib/firmware/${linha#*|}"
  done <<< "$FIRMWARE"
  mkdir -p "$RF/usr/lib/firmware/intel-ucode" "$RF/usr/lib/firmware/amd-ucode"
  : > "$RF/usr/lib/firmware/intel-ucode/06-8c-01"
  : > "$RF/usr/lib/firmware/amd-ucode/microcode_amd.bin"
  : > "$RF/usr/lib/firmware/regulatory.db"
  : > "$RF/usr/share/initramfs-tools/hooks/intel_microcode"
  : > "$RF/usr/share/initramfs-tools/hooks/amd64_microcode"
  printf '# Padrao do Ubuntu\nGRUB_DEFAULT=0\nGRUB_CMDLINE_LINUX_DEFAULT="quiet splash"\nGRUB_CMDLINE_LINUX=""\n' > "$RF/etc/default/grub"
}

aplicar() { DANOS_KFW_ROOT="$RF" sh "$HOOK"; }

@test "T-HW-03a: a imagem completa passa e informa o tamanho do firmware" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"kernel-firmware: kernel 7.0 (linux-generic), firmware completo ("* ]]
}

@test "T-HW-03b: o hook so le o rootfs, nao escreve nada" {
  antes="$(cd "$RF" && find . -printf '%p %s %T@\n' | sort)"
  aplicar
  depois="$(cd "$RF" && find . -printf '%p %s %T@\n' | sort)"
  [ "$antes" = "$depois" ]
}

@test "T-HW-03c: sem cada pacote de kernel, firmware ou microcode reprova e nomeia o pacote" {
  for p in $PACOTES; do
    cp "$RF/var/lib/dpkg/status" "$BATS_TEST_TMPDIR/status.ok"
    awk -v p="$p" 'BEGIN { RS = ""; ORS = "\n\n" } $0 !~ ("^Package: " p "\n") { print }' "$BATS_TEST_TMPDIR/status.ok" > "$RF/var/lib/dpkg/status"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"falta o pacote $p "* ]]
    cp "$BATS_TEST_TMPDIR/status.ok" "$RF/var/lib/dpkg/status"
  done
}

@test "T-HW-03d: pacote removido mas com configuracao restante nao conta como instalado" {
  sed -i '/^Package: linux-generic$/,/^Version/ s/^Status: .*/Status: deinstall ok config-files/' "$RF/var/lib/dpkg/status"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta o pacote linux-generic "* ]]
}

@test "T-HW-03e: kernel de outra serie reprova" {
  mv "$RF/usr/lib/modules/7.0.0-30-generic" "$RF/usr/lib/modules/6.14.0-37-generic"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"fora da serie 7.0"* ]]
}

@test "T-HW-03f: kernel que nao e -generic (HWE, lowlatency) reprova" {
  mv "$RF/usr/lib/modules/7.0.0-30-generic" "$RF/usr/lib/modules/7.0.0-30-lowlatency"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao e do sabor -generic"* ]]
}

@test "T-HW-03g: sem kernel instalado, ou sem modules.dep, reprova" {
  rm "$RF/usr/lib/modules/7.0.0-30-generic/modules.dep"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"sem modules.dep"* ]]
  rm -rf "$RF/usr/lib/modules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nenhum kernel em /usr/lib/modules"* ]]
}

@test "T-HW-03h: sem o arquivo de firmware de cada familia reprova e nomeia a familia e o pacote" {
  while IFS= read -r linha; do
    arq="$RF/usr/lib/firmware/${linha#*|}"
    rm -f "$arq"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"falta o firmware de "* ]]
    [[ "$output" == *"pacote ${linha%%|*})"* ]]
    : > "$arq"
  done <<< "$FIRMWARE"
}

@test "T-HW-03i: firmware sem compressao e de outra versao do arquivo tambem vale" {
  mv "$RF/usr/lib/firmware/rtw88/rtw8822c_fw.bin.zst" "$RF/usr/lib/firmware/rtw88/rtw8822c_fw.bin"
  mv "$RF/usr/lib/firmware/intel/iwlwifi/iwlwifi-so-a0-gf-a0-73.ucode.zst" "$RF/usr/lib/firmware/intel/iwlwifi/iwlwifi-so-a0-gf-a0-99.ucode.zst"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HW-03j: sem o microcode da Intel, da AMD ou dos ganchos do initramfs reprova" {
  rm "$RF/usr/lib/firmware/intel-ucode/06-8c-01"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"microcode da Intel"* ]]
  : > "$RF/usr/lib/firmware/intel-ucode/06-8c-01"
  rm "$RF/usr/lib/firmware/amd-ucode/microcode_amd.bin"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"microcode da AMD"* ]]
  : > "$RF/usr/lib/firmware/amd-ucode/microcode_amd.bin"
  for g in intel_microcode amd64_microcode; do
    rm "$RF/usr/share/initramfs-tools/hooks/$g"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"gancho $g"* ]]
    : > "$RF/usr/share/initramfs-tools/hooks/$g"
  done
}

@test "T-HW-03k: parametro que desliga mitigacao de CPU reprova no grub, no grub.d e no cmdline do kernel" {
  for param in mitigations=off nospectre_v2 nopti spectre_v2=off l1tf=off mds=off retbleed=off nokaslr noibrs; do
    printf 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash %s"\n' "$param" > "$RF/etc/default/grub"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"desliga uma mitigacao de CPU"* ]]
  done
  # Valor entre aspas simples (o GRUB aceita) e parametro seguido de virgula (mitigations=off,nosmt).
  printf "GRUB_CMDLINE_LINUX_DEFAULT='quiet splash mitigations=off'\n" > "$RF/etc/default/grub"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"desliga uma mitigacao de CPU"* ]]
  printf "GRUB_CMDLINE_LINUX_DEFAULT='mitigations=off quiet splash'\n" > "$RF/etc/default/grub"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"desliga uma mitigacao de CPU"* ]]
  printf 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash mitigations=off,nosmt"\n' > "$RF/etc/default/grub"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"desliga uma mitigacao de CPU"* ]]
  printf 'GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"\n' > "$RF/etc/default/grub"
  mkdir -p "$RF/etc/default/grub.d" "$RF/etc/kernel"
  printf 'GRUB_CMDLINE_LINUX="mitigations=off"\n' > "$RF/etc/default/grub.d/50-rapido.cfg"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/default/grub.d/50-rapido.cfg desliga"* ]]
  rm "$RF/etc/default/grub.d/50-rapido.cfg"
  printf 'root=/dev/sda1 quiet mitigations=off\n' > "$RF/etc/kernel/cmdline"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/kernel/cmdline desliga"* ]]
}

@test "T-HW-03l: parametro comentado, ou so parecido com o nome, nao reprova" {
  printf '# mitigations=off\nGRUB_CMDLINE_LINUX_DEFAULT="quiet splash mitigations=auto nomodeset"\n' > "$RF/etc/default/grub"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HW-03m: GRUB_CMDLINE_LINUX_DEFAULT sem quiet ou sem splash reprova" {
  for v in 'splash' 'quiet' ''; do
    printf 'GRUB_CMDLINE_LINUX_DEFAULT="%s"\n' "$v" > "$RF/etc/default/grub"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"sem 'quiet splash'"* ]]
  done
  printf 'GRUB_CMDLINE_LINUX_DEFAULT="splash quiet"\n' > "$RF/etc/default/grub"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HW-03n: firmware acima do orcamento reprova" {
  truncate -s 851M "$RF/usr/lib/firmware/enorme.bin"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"acima do orcamento de 850 MiB"* ]]
  rm "$RF/usr/lib/firmware/enorme.bin"
  truncate -s 700M "$RF/usr/lib/firmware/grande.bin"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HW-03o: sem a base do dpkg reprova" {
  rm "$RF/var/lib/dpkg/status"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta "*"/var/lib/dpkg/status"* ]]
}

# ---- Arquivos reais do repositorio ----

@test "T-HW-03p: o hook 0350 existe, tem shebang sh e sintaxe valida" {
  [ -f "$HOOK" ]
  head -n 1 "$HOOK" | grep -qx '#!/bin/sh'
  run sh -n "$HOOK"
  [ "$status" -eq 0 ]
}

@test "T-HW-03q: o iso/packages.lock traz o kernel linux-generic da serie 7.0 e nenhum kernel HWE" {
  for p in linux-generic linux-image-generic; do
    grep -Eq "^$p 7\.0\." "$LOCK" || { echo "falta $p 7.0.x no packages.lock"; false; }
  done
  grep -Eq '^linux-image-7\.0\.[0-9]+-[0-9]+-generic 7\.0\.' "$LOCK"
  grep -Eq '^linux-modules-7\.0\.[0-9]+-[0-9]+-generic 7\.0\.' "$LOCK"
  run grep -E '^linux-(image|modules|generic|headers)[a-z0-9.-]*-hwe-' "$LOCK"
  [ "$status" -eq 1 ]
  # Um unico kernel instalado: o casper/vmlinuz da base e esse.
  [ "$(grep -Ec '^linux-image-[0-9]' "$LOCK")" -eq 1 ]
}

@test "T-HW-03r: o iso/packages.lock traz o firmware completo (todas as familias), o microcode e o SOF" {
  for p in linux-firmware linux-firmware-intel-wireless linux-firmware-realtek linux-firmware-mediatek linux-firmware-broadcom-wireless \
    linux-firmware-amd-graphics linux-firmware-intel-graphics linux-firmware-nvidia-graphics linux-firmware-intel-misc linux-firmware-misc \
    linux-firmware-amd-misc intel-microcode amd64-microcode wireless-regdb firmware-sof-signed fwupd; do
    grep -Eq "^$p [0-9]" "$LOCK" || { echo "falta $p no packages.lock"; false; }
  done
  # A versao do linux-firmware e a data do upstream (AAAAMMDD...): nao fixa o ano, para nao quebrar quando o instantaneo avancar.
  grep -Eq '^linux-firmware [0-9]{8}\.' "$LOCK"
}

@test "T-HW-03s: nenhum arquivo da ISO (listas, includes, scripts) desliga mitigacao de CPU" {
  ruim='(^|[[:space:]"=])(mitigations=(off|none)|nospectre_v1|nospectre_v2|nopti|pti=off|spectre_v2=off|l1tf=off|mds=off|tsx_async_abort=off|srbds=off|retbleed=off|nokaslr|noibrs|noibpb)([[:space:]"]|$)'
  run grep -rEn --exclude='0350-kernel-firmware.hook.chroot' "$ruim" "$RAIZ/iso/config" "$RAIZ/scripts"
  [ "$status" -eq 1 ]
}

@test "T-HW-03t: as listas de pacotes nao fixam kernel nem firmware (a ISO manda o hook 0350 e o packages.lock)" {
  # Todas as listas (a lista de verdade, nao quatro nomes), e a leitura tem de funcionar: sem isso o teste passaria vazio.
  ls "$LISTAS"/*.list.chroot > /dev/null
  run grep -Ev '^[[:space:]]*#' "$LISTAS"/*.list.chroot
  [ "$status" -eq 0 ]
  ! grep -Eq '^[^:]*:[[:space:]]*(linux-(image|generic|headers)|linux-firmware)' <<< "$output"
}

@test "T-HW-03u: o build-iso.sh confere o rootfs FINAL com o hook 0350" {
  grep -q 'DANOS_KFW_ROOT="\$WORK/rootfs" sh "\$CONFIG/hooks/normal/0350-kernel-firmware.hook.chroot"' "$RAIZ/scripts/build-iso.sh"
}

@test "T-HW-03v: a documentacao registra as decisoes e os numeros medidos" {
  [ -f "$DOC" ]
  for t in linux-generic linux-generic-hwe-26.04 linux-firmware intel-microcode amd64-microcode fwupd "quiet splash" '#212' 'Advanced options'; do
    grep -qF -- "$t" "$DOC" || { echo "falta '$t' em docs/kernel-firmware.md"; false; }
  done
}
