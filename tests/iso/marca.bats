#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Marca em texto da ISO (#11, ADR 0002 condicao 1): o hook 0130-marca, scripts/brand-tree.sh e
# scripts/check-brand.sh, sobre um rootfs e uma arvore de ISO de mentira (sem rede, sem root).

REPO="$BATS_TEST_DIRNAME/../.."
HOOK="$REPO/iso/config/hooks/normal/0130-marca.hook.chroot"
BRAND_TREE="$REPO/scripts/brand-tree.sh"
CHECK="$REPO/scripts/check-brand.sh"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  TREE="$BATS_TEST_TMPDIR/tree"
  mkdir -p "$RF/usr/lib" "$RF/etc/xdg" "$RF/usr/share/doc/base-files" \
    "$RF/usr/share/calamares/branding/kubuntu" "$RF/usr/share/plymouth/themes/kubuntu-logo" \
    "$RF/usr/share/danos" "$TREE/boot/grub" "$TREE/.disk"
  cp "$REPO/iso/branding.conf" "$RF/usr/share/danos/branding.conf"
  cp "$REPO/TRADEMARKS.md" "$RF/usr/share/danos/TRADEMARKS.md"
  cat > "$RF/usr/lib/os-release" << 'EOF'
PRETTY_NAME="Ubuntu 26.04.1 LTS"
NAME="Ubuntu"
VERSION_ID="26.04"
VERSION="26.04.1 LTS (Resolute Raccoon)"
VERSION_CODENAME=resolute
ID=ubuntu
ID_LIKE=debian
HOME_URL="https://www.ubuntu.com/"
LOGO=ubuntu-logo
UBUNTU_CODENAME=resolute
EOF
  ln -s ../usr/lib/os-release "$RF/etc/os-release"
  printf 'DISTRIB_ID=Ubuntu\nDISTRIB_RELEASE=26.04\nDISTRIB_CODENAME=resolute\nDISTRIB_DESCRIPTION="Ubuntu 26.04.1 LTS"\n' > "$RF/etc/lsb-release"
  printf 'Ubuntu 26.04.1 LTS \\n \\l\n\n' > "$RF/etc/issue"
  printf 'Ubuntu 26.04.1 LTS\n' > "$RF/etc/issue.net"
  printf 'kubuntu\n' > "$RF/etc/hostname"
  printf '127.0.0.1\tlocalhost\n127.0.1.1\tkubuntu\n' > "$RF/etc/hosts"
  printf '# USERNAME, HOST, FLAVOUR\nexport USERNAME="kubuntu"\nexport USERFULLNAME="Live session user"\nexport HOST="kubuntu"\nexport BUILD_SYSTEM="Ubuntu"\n\n# export FLAVOUR="Ubuntu"\n' > "$RF/etc/casper.conf"
  printf 'Kubuntu comes with ABSOLUTELY NO WARRANTY.\n' > "$RF/usr/share/doc/base-files/copyright"
  mkdir -p "$RF/etc/update-motd.d" "$RF/etc/default"
  printf '#!/bin/sh\nprintf " * Documentation:  https://help.ubuntu.com\\n"\n' > "$RF/etc/update-motd.d/10-help-text"
  printf 'ENABLED=1\n' > "$RF/etc/default/motd-news"
  mkdir -p "$RF/usr/share/applications" "$RF/usr/share/wayland-sessions"
  printf '[Desktop Entry]\nName=Install Kubuntu 26.04\nName[pt_BR]=Instalar o Kubuntu 26.04 LTS\nKeywords=kubuntu;installer;\nExec=sudo /usr/bin/calamares-launch-normal\nIcon=kubuntu-installer\n' > "$RF/usr/share/applications/kubuntu-calamares.desktop"
  printf '[Desktop Entry]\nName=Kubuntu Home\nType=Link\nURL=https://kubuntu.org\n' > "$RF/usr/share/applications/org.kubuntu.web.home.desktop"
  mkdir -p "$RF/etc/skel/Desktop"
  # Link relativo, como os do skel da base (no Linux do CI e um link simbolico de verdade).
  ln -s ../../../usr/share/applications/org.kubuntu.web.home.desktop "$RF/etc/skel/Desktop/org.kubuntu.web.home.desktop"
  printf '[Desktop Entry]\nName=HOW-TO Guides\nType=Link\nURL=https://kfocus.org/wf/\n' > "$RF/etc/skel/Desktop/org.kfocus.web.howtos.desktop"
  printf '[Desktop Entry]\nName=Kubuntu Live Environment\nExec=/usr/libexec/start-kubuntu-live-env\n' > "$RF/usr/share/wayland-sessions/kubuntu-live-environment.desktop"
  printf '[Desktop Entry]\nName=Konsole\nExec=konsole\n' > "$RF/usr/share/applications/org.kde.konsole.desktop"
  cat > "$RF/usr/share/calamares/branding/kubuntu/branding.desc" << 'EOF'
componentName:  kubuntu
strings:
    productName:         Kubuntu
    shortProductName:    Kubuntu
    productUrl:          https://kubuntu.org/
    releaseNotesUrl:     https://wiki.ubuntu.com/ReleaseNotes
    bootloaderEntryName: Kubuntu
EOF
  printf 'Text { font.family: "Ubuntu"; text: "Welcome to Kubuntu" }\nImage {\n    source: "01-welcome-to-kubuntu.png"\n}\n' > "$RF/usr/share/calamares/branding/kubuntu/show.qml"
  : > "$RF/usr/share/plymouth/themes/kubuntu-logo/kubuntu-logo.png"

  cat > "$TREE/boot/grub/grub.cfg" << 'EOF'
# Formato real do grub.cfg do Kubuntu 26.04.1 (log do CI, run 50216511759).
set timeout=30
menuentry "Try or Install Kubuntu" {
    linux  /casper/vmlinuz  --- quiet splash
	initrd	/casper/initrd
}
menuentry "Kubuntu (safe graphics)" {
    linux  /casper/vmlinuz nomodeset  --- quiet splash
}
EOF
  printf 'Kubuntu 26.04.1 LTS "Resolute Raccoon" - Release amd64 (20260415)\n' > "$TREE/.disk/info"
  printf 'http://www.ubuntu.com/getubuntu/releasenotes?os=ubuntu&ver=26.04&lang=pt\n' > "$TREE/.disk/release_notes_url"
  printf '#define DISKNAME  Kubuntu 26.04.1 LTS "Resolute Raccoon" - Release amd64\n#define ARCH  amd64\n' > "$TREE/README.diskdefines"
}

aplicar_hook() { DANOS_BRANDING_ROOT="$RF" sh "$HOOK"; }

@test "T-MARCA-01: rootfs de origem (Ubuntu) reprova e aponta o arquivo" {
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PROIBIDO: etc/lsb-release"* ]]
  [[ "$output" == *"PROIBIDO: etc/hostname"* ]]
  [[ "$output" == *"PENDENTE (arte, #40): /usr/share/plymouth/themes/kubuntu-logo"* ]]
}

@test "T-MARCA-02: depois do hook o rootfs passa, com o nome DanOS em texto" {
  run aplicar_hook
  [ "$status" -eq 0 ]
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"OK:"* ]]
  grep -qx 'NAME="DanOS"' "$RF/etc/os-release"
  grep -qx 'PRETTY_NAME="DanOS"' "$RF/etc/os-release"
  grep -qx 'ID=danos' "$RF/etc/os-release"
  grep -qx 'DISTRIB_ID=DanOS' "$RF/etc/lsb-release"
  grep -qx 'danos' "$RF/etc/hostname"
  grep -q 'DanOS' "$RF/etc/issue"
}

@test "T-MARCA-03: os-release mantem ID_LIKE com ubuntu, o codinome e o link, e nao traz logo" {
  aplicar_hook
  grep -qx 'ID_LIKE="ubuntu debian"' "$RF/etc/os-release"
  grep -qx 'UBUNTU_CODENAME=resolute' "$RF/etc/os-release"
  grep -qx 'VERSION_ID="26.04"' "$RF/etc/os-release"
  if grep -q '^LOGO=' "$RF/etc/os-release"; then false; fi
  [ -L "$RF/etc/os-release" ]
  grep -qF 'https://github.com/Ooliveiradev/DanOS' "$RF/etc/os-release"
}

@test "T-MARCA-04: hostname, hosts e sessao live (casper) usam o nome do DanOS" {
  aplicar_hook
  grep -qP '^127\.0\.1\.1\tdanos$' "$RF/etc/hosts"
  grep -qx 'export HOST="danos"' "$RF/etc/casper.conf"
  grep -qx 'export USERNAME="danos"' "$RF/etc/casper.conf"
  grep -qx 'export BUILD_SYSTEM="DanOS"' "$RF/etc/casper.conf"
  grep -qx 'export FLAVOUR="DanOS"' "$RF/etc/casper.conf"
  grep -qx 'export USERFULLNAME="Live session user"' "$RF/etc/casper.conf"
}

@test "T-MARCA-05: Calamares troca o texto, mantem componentName e a fonte e deixa a arte pendente" {
  aplicar_hook
  local d="$RF/usr/share/calamares/branding/kubuntu"
  grep -qx '    productName:         DanOS' "$d/branding.desc"
  grep -q 'componentName:  kubuntu' "$d/branding.desc"
  grep -q 'bootloaderEntryName: Kubuntu' "$d/branding.desc"
  grep -qF 'productUrl:' "$d/branding.desc"
  if grep -qi 'kubuntu.org' "$d/branding.desc"; then false; fi
  grep -q 'font.family: "Ubuntu"' "$d/show.qml"
  grep -q 'Welcome to DanOS' "$d/show.qml"
  grep -q 'source: "01-welcome-to-kubuntu.png"' "$d/show.qml"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PENDENTE (arte, #40)"* ]]
}

@test "T-MARCA-06: o aviso de marcas (baseado em Ubuntu, sem afiliacao) fica na documentacao" {
  aplicar_hook
  grep -q 'Canonical' "$RF/usr/share/doc/danos/TRADEMARKS.md"
  grep -q 'Kubuntu comes with' "$RF/usr/share/doc/base-files/copyright"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
}

@test "T-MARCA-07: rootfs sem os-release e uso errado dao codigo 2" {
  run bash "$CHECK" rootfs "$BATS_TEST_TMPDIR/vazio"
  [ "$status" -eq 2 ]
  mkdir "$BATS_TEST_TMPDIR/vazio"
  run bash "$CHECK" rootfs "$BATS_TEST_TMPDIR/vazio"
  [ "$status" -eq 2 ]
}

@test "T-MARCA-08: arvore da ISO de origem reprova; depois do brand-tree passa" {
  run bash "$CHECK" tree "$TREE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PROIBIDO: boot/grub/grub.cfg:3:menuentry"* ]]
  run bash "$BRAND_TREE" "$TREE" 0.1.0
  [ "$status" -eq 0 ]
  run bash "$CHECK" tree "$TREE"
  [ "$status" -eq 0 ]
  grep -qx 'menuentry "Try or Install DanOS" {' "$TREE/boot/grub/grub.cfg"
  grep -qx 'menuentry "DanOS (safe graphics)" {' "$TREE/boot/grub/grub.cfg"
}

@test "T-MARCA-09: brand-tree nao mexe em caminhos nem em parametros do kernel e mantem /.disk/info" {
  cp "$TREE/boot/grub/grub.cfg" "$BATS_TEST_TMPDIR/antes.cfg"
  bash "$BRAND_TREE" "$TREE" 0.1.0
  [ -f "$TREE/.disk/info" ]
  diff <(grep -v menuentry "$BATS_TEST_TMPDIR/antes.cfg" | sed 's/ hostname=danos username=danos//') \
       <(grep -v menuentry "$TREE/boot/grub/grub.cfg" | sed 's/ hostname=danos username=danos//')
  grep -qxF '    linux  /casper/vmlinuz  hostname=danos username=danos --- quiet splash' "$TREE/boot/grub/grub.cfg"
  grep -qxF '    linux  /casper/vmlinuz nomodeset  hostname=danos username=danos --- quiet splash' "$TREE/boot/grub/grub.cfg"
  # Idempotente: rodar de novo nao duplica os parametros.
  bash "$BRAND_TREE" "$TREE" 0.1.0
  [ "$(grep -c 'hostname=danos' "$TREE/boot/grub/grub.cfg")" -eq 2 ]
  grep -q '^DanOS 0.1.0 - Release amd64' "$TREE/.disk/info"
  grep -q '^#define DISKNAME  DanOS 0.1.0 - Release amd64$' "$TREE/README.diskdefines"
  grep -q '^#define ARCH  amd64$' "$TREE/README.diskdefines"
  [ -f "$TREE/TRADEMARKS.md" ]
}

@test "T-MARCA-10: menu do isolinux tambem e trocado (menu label)" {
  mkdir "$TREE/isolinux"
  printf 'label live\n  menu label ^Try or Install Kubuntu\n  kernel /casper/vmlinuz\n  append initrd=/casper/initrd quiet splash ---\n' > "$TREE/isolinux/txt.cfg"
  bash "$BRAND_TREE" "$TREE" 0.1.0
  grep -q 'menu label ^Try or Install DanOS' "$TREE/isolinux/txt.cfg"
  grep -q 'append initrd=/casper/initrd quiet splash hostname=danos username=danos ---' "$TREE/isolinux/txt.cfg"
  run bash "$CHECK" tree "$TREE"
  [ "$status" -eq 0 ]
}

@test "T-MARCA-11: arvore sem menu de boot da codigo 2 (a checagem nunca passa no vazio)" {
  rm -rf "$TREE/boot"
  run bash "$CHECK" tree "$TREE"
  [ "$status" -eq 2 ]
}

@test "T-MARCA-12: rotulo do volume precisa do nome do DanOS e sem Ubuntu/Kubuntu" {
  run bash "$CHECK" volume "DanOS 0.1.0 amd64"
  [ "$status" -eq 0 ]
  run bash "$CHECK" volume "Kubuntu 26.04.1 LTS amd64"
  [ "$status" -eq 1 ]
  run bash "$CHECK" volume "ISOIMAGE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SEM O NOME"* ]]
}

@test "T-MARCA-13: o repositorio nao traz Ubuntu/Kubuntu nos arquivos copiados para o sistema" {
  # Fonte da marca e includes.chroot (o que o usuario recebe) ficam limpos.
  # Unica excecao: 52danos-unattended-upgrades (#26). O filtro do unattended-upgrade compara o campo Origin do repositorio de
  # seguranca, que se chama "Ubuntu"; e um identificador tecnico, nao texto de marca (o ${distro_id} nao serve: vale DanOS).
  # Segunda excecao (#50): `ubuntu-drivers` e o nome do comando e do pacote que escolhe o driver da NVIDIA (e UBUNTU_DRIVERS_*, as variaveis de ambiente dele que o script limpa). So esses identificadores tecnicos,
  # e so nos dois arquivos que chamam o comando (usr/lib/danos/danos-gpu-setup e a danos-gpu-setup.service), e tirado antes da busca;
  # Terceira excecao (#46): em etc/calamares/settings.conf e modules/packages.conf, so as linhas inteiras "branding: kubuntu" (nome da pasta do branding da base,
  # provisorio ate a #45) e "- calamares-settings-(kubuntu|ubuntu-common|ubuntu-common-data)" e "- kubuntu-installer-prompt" (nomes de pacote que o modulo packages remove).
  # qualquer outro "ubuntu" nesses arquivos, e qualquer "ubuntu" nos demais, ainda reprova. O texto ao usuario (avisar) e conferido
  # a parte em tests/iso/nvidia-driver.bats (T-INS-05ag).
  achados="$(grep -rniE 'ubuntu' --exclude=52danos-unattended-upgrades "$REPO/iso/config/includes.chroot" "$REPO/iso/branding.conf" \
    | sed -E '\#/(danos-gpu-setup|danos-gpu-setup\.service):[0-9]+:# s/ubuntu[-_]drivers(_[a-z_]+)?//Ig' \
    | sed -E '\#/etc/calamares/(settings\.conf|modules/packages\.conf):[0-9]+:# s/^(.*:[0-9]+:)(branding: kubuntu|[[:space:]]+- (calamares-settings-(kubuntu|ubuntu-common(-data)?)|kubuntu-installer-prompt))$/\1/' \
    | grep -iE 'ubuntu' || true)"
  if [ -n "$achados" ]; then echo "$achados"; false; fi
}

@test "T-MARCA-14: motd do terminal sem o texto de ajuda do Ubuntu e sem motd-news (rede)" {
  run bash "$CHECK" rootfs "$RF"
  [[ "$output" == *"PROIBIDO: etc/update-motd.d/10-help-text"* ]]
  aplicar_hook
  [ ! -e "$RF/etc/update-motd.d/10-help-text" ]
  [ -f "$RF/etc/update-motd.d/10-help-text.distrib" ]
  grep -qx 'ENABLED=0' "$RF/etc/default/motd-news"
}

@test "T-MARCA-16: o prompt Try/Install do Kubuntu reprova e o atalho do instalador e exigido" {
  aplicar_hook
  mkdir -p "$RF/usr/bin"
  : > "$RF/usr/bin/kubuntu-installer-prompt"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PROIBIDO: usr/bin/kubuntu-installer-prompt"* ]]
  rm "$RF/usr/bin/kubuntu-installer-prompt" "$RF/usr/share/applications/kubuntu-calamares.desktop"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"AUSENTE: usr/share/applications/kubuntu-calamares.desktop"* ]]
}

@test "T-MARCA-18: os-release sem o nome DanOS reprova" {
  aplicar_hook
  rm "$RF/etc/os-release"
  printf 'NAME="Ubuntu"\nPRETTY_NAME="Ubuntu"\nID_LIKE="ubuntu debian"\n' > "$RF/etc/os-release"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"SEM O NOME: etc/os-release nao mostra DanOS (os-release NAME)"* ]]
}
@test "T-MARCA-17: a purge.list remove o prompt do Kubuntu" {
  grep -qx 'kubuntu-installer-prompt' "$REPO/iso/config/purge.list"
}

@test "T-MARCA-15: atalhos e sessoes (.desktop) mostram DanOS so no texto visivel" {
  run bash "$CHECK" rootfs "$RF"
  [[ "$output" == *"PROIBIDO: usr/share/applications/kubuntu-calamares.desktop:2:Name=Install Kubuntu 26.04"* ]]
  [[ "$output" == *"PROIBIDO: usr/share/wayland-sessions/kubuntu-live-environment.desktop:2:"* ]]
  [[ "$output" == *"PROIBIDO: atalho na area de trabalho para outro projeto: etc/skel/Desktop/org.kfocus.web.howtos.desktop"* ]]
  [[ "$output" == *"PROIBIDO: atalho na area de trabalho para outro projeto: etc/skel/Desktop/org.kubuntu.web.home.desktop"* ]]
  cp "$RF/usr/share/applications/org.kde.konsole.desktop" "$BATS_TEST_TMPDIR/konsole.antes"
  aplicar_hook
  local a="$RF/usr/share/applications"
  grep -qx 'Name=Install DanOS' "$a/kubuntu-calamares.desktop"
  grep -qx 'Name\[pt_BR\]=Instalar o DanOS' "$a/kubuntu-calamares.desktop"
  grep -qx 'Exec=sudo /usr/bin/calamares-launch-normal' "$a/kubuntu-calamares.desktop"
  grep -qx 'Icon=kubuntu-installer' "$a/kubuntu-calamares.desktop"
  grep -qx 'Keywords=kubuntu;installer;' "$a/kubuntu-calamares.desktop"
  [ ! -e "$a/org.kubuntu.web.home.desktop" ]
  [ ! -e "$RF/etc/skel/Desktop/org.kubuntu.web.home.desktop" ]
  [ ! -L "$RF/etc/skel/Desktop/org.kubuntu.web.home.desktop" ]
  [ -z "$(ls -A "$RF/etc/skel/Desktop")" ]
  [ ! -e "$RF/etc/skel/Desktop/org.kfocus.web.howtos.desktop" ]
  grep -qx 'Name=DanOS Live Environment' "$RF/usr/share/wayland-sessions/kubuntu-live-environment.desktop"
  cmp "$BATS_TEST_TMPDIR/konsole.antes" "$a/org.kde.konsole.desktop"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
}

@test "T-MARCA-19: Sobre (kcm-about-distrorc) traz nome, versao do DanOS, base e site, sem logo, e passa no check-brand" {
  printf '0.2.0\n' > "$RF/usr/share/danos/version"
  aplicar_hook
  local rc="$RF/etc/xdg/kcm-about-distrorc"
  grep -qx '\[General\]' "$rc"
  grep -qx 'Name=DanOS' "$rc"
  grep -qx 'Version=0.2.0' "$rc"
  grep -qx 'Variant=Base: Kubuntu 26.04.1 LTS' "$rc"
  grep -qx 'Website=https://github.com/Ooliveiradev/DanOS' "$rc"
  # Sem logo nem arte (#40): nada de LogoPath.
  if grep -q 'LogoPath' "$rc"; then false; fi
  # A versao do DanOS esta no os-release (campo proprio) e o VERSION_ID continua o da base.
  grep -qx 'DANOS_VERSION="0.2.0"' "$RF/etc/os-release"
  grep -qx 'VERSION_ID="26.04"' "$RF/etc/os-release"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
}

@test "T-MARCA-20: sem arquivo de versao o Sobre nao inventa versao" {
  aplicar_hook
  if grep -q '^Version=' "$RF/etc/xdg/kcm-about-distrorc"; then false; fi
  if grep -q '^DANOS_VERSION=' "$RF/etc/os-release"; then false; fi
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 0 ]
}

@test "T-MARCA-20b: versao com caractere fora do padrao (injecao de campo) e descartada" {
  printf '1.0";ID=x\n' > "$RF/usr/share/danos/version"
  aplicar_hook
  if grep -q '^Version=' "$RF/etc/xdg/kcm-about-distrorc"; then false; fi
  if grep -q '^DANOS_VERSION=' "$RF/etc/os-release"; then false; fi
  grep -qx 'ID=danos' "$RF/etc/os-release"
}
@test "T-MARCA-21: licencas e marca (TRADEMARKS, THIRD-PARTY, LICENSE) vao para /usr/share/doc/danos, iguais aos do repositorio" {
  cp "$REPO/THIRD-PARTY.md" "$RF/usr/share/danos/THIRD-PARTY.md"
  cp "$REPO/LICENSE" "$RF/usr/share/danos/LICENSE"
  aplicar_hook
  for doc in TRADEMARKS.md THIRD-PARTY.md LICENSE; do
    cmp "$REPO/$doc" "$RF/usr/share/doc/danos/$doc"
  done
  grep -q 'afiliado' "$RF/usr/share/doc/danos/TRADEMARKS.md"
}

@test "T-MARCA-22: o Variant do Sobre so passa no check-brand com a forma 'Base: Kubuntu <versao>'" {
  aplicar_hook
  printf 'Variant=Kubuntu Linux\n' >> "$RF/etc/xdg/kcm-about-distrorc"
  run bash "$CHECK" rootfs "$RF"
  [ "$status" -eq 1 ]
  [[ "$output" == *"PROIBIDO: etc/xdg/kcm-about-distrorc"* ]]
}