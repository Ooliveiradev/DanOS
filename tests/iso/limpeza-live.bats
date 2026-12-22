#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Limpeza pos-instalacao (#28): hook 0260-instalador-limpeza (confere que o settings.conf liga o modulo) e script limpar-live
# (remove o que so serve no live). Roda sobre um rootfs de mentira, sem root, com dpkg-query e apt-get de mentira.
# O settings.conf de teste tem a forma do do DanOS (#46: modulos e ordem), escrito aqui: nao e copia de arquivo do Kubuntu (GPL-3+).

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0260-instalador-limpeza.hook.chroot"
SCRIPT="$RAIZ/iso/config/includes.chroot/usr/lib/danos/instalador/limpar-live"
MODULO="$RAIZ/iso/config/includes.chroot/etc/calamares/modules/shellprocess_danos-limpeza.conf"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/calamares/modules" "$RF/usr/lib/danos/instalador" "$RF/etc/sddm.conf.d" "$RF/etc/skel/Desktop" \
    "$RF/etc/skel/.config" "$RF/home/ana/Desktop" "$RF/usr/share/danos" "$RF/etc/containers" \
    "$RF/usr/lib/systemd/system" "$RF/etc/systemd/system/multi-user.target.wants" "$BATS_TEST_TMPDIR/bin"
  cp "$SCRIPT" "$RF/usr/lib/danos/instalador/limpar-live"
  cp "$MODULO" "$RF/etc/calamares/modules/"
  cat > "$RF/etc/calamares/settings.conf" << 'EOF'
---
modules-search: [ local ]
instances:
- id: logs
  module: shellprocess
  config: shellprocess_logs.conf
- id: rmcdrom
  module: shellprocess
  config: shellprocess_rmcdrom.conf
- id: danos-limpeza
  module: shellprocess
  config: shellprocess_danos-limpeza.conf
sequence:
- show:
  - welcome
  - users
  - summary
- exec:
  - partition
  - unpackfs
  - users
  - displaymanager
  - bootloader
  - packages
  - shellprocess@danos-limpeza
  - shellprocess@rmcdrom
  - shellprocess@logs
  - umount
- show:
  - finished
branding: base
EOF
  printf -- '---\ndoAutologin: false\nsetRootPassword: false\n' > "$RF/etc/calamares/modules/users.conf"
  printf 'root:x:0:0:root:/root:/bin/bash\nana:x:1000:1000:Ana:/home/ana:/bin/bash\nsddm:x:120:120::/var/lib/sddm:/usr/sbin/nologin\n' > "$RF/etc/passwd"
  printf 'root:*:19000:0:99999:7:::\nana:$6$hash:19000:0:99999:7:::\nsddm:*:19000:0:99999:7:::\n' > "$RF/etc/shadow"
  : > "$RF/etc/sudoers"
  # Estado dos pacotes de mentira: "nome estado" por linha.
  ESTADO="$BATS_TEST_TMPDIR/pacotes"
  printf 'casper ii\ncalamares ii\ncalamares-data ii\ncalamares-settings-kubuntu ii\nlibcalamaresui3.3 ii\nkdeconnect-x ii\n' > "$ESTADO"
  : > "$BATS_TEST_TMPDIR/apt.log"
  export ESTADO APT_LOG="$BATS_TEST_TMPDIR/apt.log"
  # dpkg-query: imprime "Package<TAB>Status" dos pacotes do estado que casam com algum padrao (glob) dos argumentos.
  cat > "$BATS_TEST_TMPDIR/bin/dpkg-query" << 'EOF'
#!/bin/sh
shift 3
achou=0
while read -r n e; do
  for p; do
    case "$n" in $p) printf '%s\t%s\n' "$n" "$e"; achou=1; break ;; esac
  done
done < "$ESTADO"
[ "$achou" = 1 ]
EOF
  # apt-get: -s lista Remv de cada argumento mais FAKE_EXTRA; purge registra a chamada e tira os pacotes do estado.
  cat > "$BATS_TEST_TMPDIR/bin/apt-get" << 'EOF'
#!/bin/sh
if [ "$1" = -s ]; then
  [ -z "${FAKE_APT_ERRO_SIM:-}" ] || exit 100
  shift 2
  for p; do echo "Remv $p [1.0]"; done
  for e in ${FAKE_EXTRA:-}; do echo "Remv $e [1.0]"; done
  exit 0
fi
echo "apt-get $*" >> "$APT_LOG"
[ -z "${FAKE_APT_ERRO:-}" ] || exit 100
shift 2
[ -z "${FAKE_APT_FICA:-}" ] || exit 0
for p; do grep -vx "$p .*" "$ESTADO" > "$ESTADO.novo" || true; mv "$ESTADO.novo" "$ESTADO"; done
EOF
  # dpkg-divert: --list devolve o desvio de FAKE_DESVIO (como o hook 0130-marca cria); toda chamada fica em DIVERT_LOG.
  cat > "$BATS_TEST_TMPDIR/bin/dpkg-divert" << 'EOF'
#!/bin/sh
echo "dpkg-divert $*" >> "$DIVERT_LOG"
case " $* " in
  *" --list "*) [ -z "${FAKE_DESVIO:-}" ] || printf 'local diversion of %s to %s.distrib\n' "$FAKE_DESVIO" "$FAKE_DESVIO" ;;
  *" --remove "*) [ -z "${FAKE_DESVIO_ERRO:-}" ] || exit 2 ;;
esac
exit 0
EOF
  : > "$BATS_TEST_TMPDIR/divert.log"
  export DIVERT_LOG="$BATS_TEST_TMPDIR/divert.log"
  chmod +x "$BATS_TEST_TMPDIR/bin/"*
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  export DANOS_INSTALADOR_ROOT="$RF" DANOS_LIMPEZA_ROOT="$RF"
}

hook() { run sh "$HOOK"; }
limpar() { run sh "$RF/usr/lib/danos/instalador/limpar-live"; }

# ---- hook: confere que o settings.conf liga o modulo -------------------------------------------------------------

@test "T-LIMP-01: o hook passa com a instancia declarada e o modulo depois de packages e antes de umount" {
  hook
  [ "$status" -eq 0 ]
  run awk '/^- exec:/ { e = 1 } e && /^  - / { print $2 }' "$RF/etc/calamares/settings.conf"
  [[ "$output" == *"packages"$'\n'"shellprocess@danos-limpeza"$'\n'"shellprocess@rmcdrom"* ]]
  [[ "$output" == *"shellprocess@logs"$'\n'"umount"* ]]
}

@test "T-LIMP-02: o hook nao escreve no settings.conf (so confere) e roda duas vezes igual" {
  cp "$RF/etc/calamares/settings.conf" "$BATS_TEST_TMPDIR/antes"
  hook; [ "$status" -eq 0 ]
  hook; [ "$status" -eq 0 ]
  cmp "$BATS_TEST_TMPDIR/antes" "$RF/etc/calamares/settings.conf"
}
@test "T-LIMP-03: o hook imprime o settings.conf e os modulos da base no log" {
  hook
  [[ "$output" == *"modules-search: [ local ]"* ]]
  [[ "$output" == *"/etc/calamares/modules/users.conf"* ]]
}

@test "T-LIMP-04: sem o modulo packages na sequencia a build reprova" {
  sed -i '/^  - packages$/d' "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"faltam users, packages ou umount"* ]]
}

@test "T-LIMP-05: packages depois de umount (ordem errada) reprova" {
  sed -i -e '/^  - packages$/d' -e 's/^  - umount$/  - umount\n  - packages/' "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"ordem errada"* ]]
}

@test "T-LIMP-32: sem a instancia danos-limpeza, ou sem a linha na sequencia, ou com a linha repetida, a build reprova" {
  cp "$RF/etc/calamares/settings.conf" "$BATS_TEST_TMPDIR/ok"
  sed -i '/^- id: danos-limpeza$/,+2d' "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"nao declara a instancia 'danos-limpeza'"* ]]
  cp "$BATS_TEST_TMPDIR/ok" "$RF/etc/calamares/settings.conf"
  sed -i '/^  - shellprocess@danos-limpeza$/d' "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"nao tem shellprocess@danos-limpeza na sequencia"* ]]
  cp "$BATS_TEST_TMPDIR/ok" "$RF/etc/calamares/settings.conf"
  sed -i 's/^  - shellprocess@danos-limpeza$/  - shellprocess@danos-limpeza\n  - shellprocess@danos-limpeza/' "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"repetido"* ]]
}
@test "T-LIMP-06: doAutologin true ou setRootPassword true na base reprova" {
  printf -- '---\ndoAutologin: true\nsetRootPassword: false\n' > "$RF/etc/calamares/modules/users.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"doAutologin: false"* ]]
  printf -- '---\ndoAutologin: false\nsetRootPassword: true\n' > "$RF/etc/calamares/modules/users.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"setRootPassword: false"* ]]
}

@test "T-LIMP-07: sem settings.conf na imagem a build reprova" {
  rm "$RF/etc/calamares/settings.conf"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"falta"* ]]
}

@test "T-LIMP-08: a simulacao no hook reprova se o apt levaria um pacote que nao e do live" {
  export DANOS_INSTALADOR_SIMULAR=1 FAKE_EXTRA="kubuntu-desktop"
  hook
  [ "$status" -ne 0 ]
  [[ "$output" == *"kubuntu-desktop"* ]]
  [ ! -s "$APT_LOG" ]
}

@test "T-LIMP-09: a simulacao no hook passa e nao remove nada" {
  export DANOS_INSTALADOR_SIMULAR=1
  hook
  [ "$status" -eq 0 ]
  [ ! -s "$APT_LOG" ]
  grep -q '^casper ii$' "$ESTADO"
}

@test "T-LIMP-10: o modulo do Calamares roda no chroot e chama o script" {
  grep -q '^dontChroot: false$' "$MODULO"
  grep -q 'command: "/usr/lib/danos/instalador/limpar-live"' "$MODULO"
}

# ---- script: remove o que so serve no live ---------------------------------------------------------------------

@test "T-LIMP-11: remove casper e o instalador com apt-get purge e deixa o resto" {
  limpar
  [ "$status" -eq 0 ]
  grep -q '^apt-get purge -y ' "$APT_LOG"
  grep -q 'casper' "$APT_LOG"
  ! grep -Eq 'casper|calamares' "$ESTADO"
  grep -q '^kdeconnect-x ii$' "$ESTADO"
}

@test "T-LIMP-12: nao usa autoremove" {
  limpar
  ! grep -q autoremove "$APT_LOG"
}

@test "T-LIMP-13: pacote ja removido pela base (estado rc) ainda e expurgado" {
  printf 'calamares rc\ncasper ii\n' > "$ESTADO"
  limpar
  [ "$status" -eq 0 ]
  grep -q 'calamares' "$APT_LOG"
}

@test "T-LIMP-14: pacote ausente nao e erro" {
  printf 'kdeconnect-x ii\n' > "$ESTADO"
  limpar
  [ "$status" -eq 0 ]
  [[ "$output" == *"nenhum pacote do live"* ]]
  [ ! -s "$APT_LOG" ]
}

@test "T-LIMP-15: se o apt levaria outro pacote junto, nada e removido e a instalacao para" {
  FAKE_EXTRA="kubuntu-desktop" limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"kubuntu-desktop"* ]]
  [ ! -s "$APT_LOG" ]
  grep -q '^casper ii$' "$ESTADO"
}

@test "T-LIMP-16: erro do apt (simulacao ou remocao) nao e escondido" {
  FAKE_APT_ERRO_SIM=1 limpar
  [ "$status" -ne 0 ]
  FAKE_APT_ERRO=1 limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"apt-get purge falhou"* ]]
}

@test "T-LIMP-17: pacote que continua depois do purge reprova" {
  FAKE_APT_FICA=1 limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"continuam no sistema"* ]]
}

@test "T-LIMP-18: tira o atalho do instalador do skel e da pasta de quem instalou, e so ele" {
  printf '[Desktop Entry]\nExec=calamares\n' > "$RF/etc/skel/Desktop/kubuntu-calamares.desktop"
  printf '[Desktop Entry]\nExec=calamares -d\n' > "$RF/home/ana/Desktop/instalar.desktop"
  printf '[Desktop Entry]\nExec=dolphin\n' > "$RF/home/ana/Desktop/arquivos.desktop"
  limpar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/etc/skel/Desktop/kubuntu-calamares.desktop" ]
  [ ! -e "$RF/home/ana/Desktop/instalar.desktop" ]
  [ -e "$RF/home/ana/Desktop/arquivos.desktop" ]
}

@test "T-LIMP-19: tira o instalador da lista de lancadores do painel" {
  printf '[x]\nlaunchers=applications:firefox.desktop,applications:kubuntu-calamares.desktop,applications:org.kde.dolphin.desktop\n' \
    > "$RF/home/ana/.config-plasma"
  mkdir -p "$RF/home/ana/.config"
  mv "$RF/home/ana/.config-plasma" "$RF/home/ana/.config/plasma-org.kde.plasma.desktop-appletsrc"
  printf 'launchers=applications:kubuntu-calamares.desktop,applications:firefox.desktop\n' > "$RF/etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc"
  limpar
  [ "$status" -eq 0 ]
  grep -qx 'launchers=applications:firefox.desktop,applications:org.kde.dolphin.desktop' "$RF/home/ana/.config/plasma-org.kde.plasma.desktop-appletsrc"
  grep -qx 'launchers=applications:firefox.desktop' "$RF/etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc"
}

@test "T-LIMP-20: login automatico do usuario do live (que nao existe aqui) sai; o de quem existe fica" {
  printf '[Autologin]\nUser=live\nSession=plasma\n[Theme]\nCurrent=breeze\n' > "$RF/etc/sddm.conf.d/autologin.conf"
  printf '[Autologin]\nUser=ana\nSession=plasma\n' > "$RF/etc/sddm.conf.d/kde_settings.conf"
  limpar
  [ "$status" -eq 0 ]
  ! grep -Eq '^User=' "$RF/etc/sddm.conf.d/autologin.conf"
  grep -q '^Current=breeze$' "$RF/etc/sddm.conf.d/autologin.conf"
  grep -qx 'User=ana' "$RF/etc/sddm.conf.d/kde_settings.conf"
}

@test "T-LIMP-21: conta com shell e senha vazia reprova (T-INS-06); conta sem shell nao" {
  printf 'live:x:1001:1001::/home/live:/bin/bash\n' >> "$RF/etc/passwd"
  printf 'live::19000:0:99999:7:::\n' >> "$RF/etc/shadow"
  limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem senha: live"* ]]
  printf 'live:x:1001:1001::/home/live:/usr/sbin/nologin\n' > "$BATS_TEST_TMPDIR/p"
  grep -v '^live:' "$RF/etc/passwd" > "$BATS_TEST_TMPDIR/p2"
  cat "$BATS_TEST_TMPDIR/p" >> "$BATS_TEST_TMPDIR/p2"
  cp "$BATS_TEST_TMPDIR/p2" "$RF/etc/passwd"
  printf 'casper ii\n' > "$ESTADO"
  limpar
  [ "$status" -eq 0 ]
}

@test "T-LIMP-22: NOPASSWD no sudo reprova" {
  mkdir -p "$RF/etc/sudoers.d"
  printf 'live ALL=(ALL) NOPASSWD: ALL\n' > "$RF/etc/sudoers.d/live"
  limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOPASSWD"* ]]
}

@test "T-LIMP-23: storage.conf do Podman do live sai so se for a copia do live; o escrito a mao fica" {
  printf '[storage]\ndriver = "overlay"\n' > "$RF/usr/share/danos/containers-storage-live.conf"
  cp "$RF/usr/share/danos/containers-storage-live.conf" "$RF/etc/containers/storage.conf"
  printf '[Service]\n' > "$RF/usr/lib/systemd/system/danos-containers-live.service"
  ln -s ../../../../usr/lib/systemd/system/danos-containers-live.service "$RF/etc/systemd/system/multi-user.target.wants/danos-containers-live.service"
  limpar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/etc/containers/storage.conf" ]
  [ ! -e "$RF/usr/share/danos/containers-storage-live.conf" ]
  [ ! -e "$RF/usr/lib/systemd/system/danos-containers-live.service" ]
  [ ! -L "$RF/etc/systemd/system/multi-user.target.wants/danos-containers-live.service" ]
  printf '[storage]\ndriver = "overlay"\n' > "$RF/usr/share/danos/containers-storage-live.conf"
  printf '[storage]\ndriver = "vfs"\n' > "$RF/etc/containers/storage.conf"
  printf 'casper ii\n' > "$ESTADO"
  mkdir -p "$RF/usr/lib/danos/instalador"
  cp "$SCRIPT" "$RF/usr/lib/danos/instalador/limpar-live"
  limpar
  [ "$status" -eq 0 ]
  grep -q vfs "$RF/etc/containers/storage.conf"
}

@test "T-LIMP-24: sem os arquivos do Podman do live (PR sem eles) a limpeza passa" {
  limpar
  [ "$status" -eq 0 ]
}

@test "T-LIMP-25: tira o modulo do DanOS de /etc/calamares e o proprio script" {
  rm -rf "$RF/etc/calamares/settings.conf" "$RF/etc/calamares/modules/users.conf"
  limpar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/etc/calamares" ]
  [ ! -e "$RF/usr/lib/danos/instalador" ]
}

@test "T-LIMP-26: /etc/casper.conf que sobrou reprova" {
  printf 'export USERNAME=x\n' > "$RF/etc/casper.conf"
  limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"casper.conf"* ]]
}

@test "T-LIMP-27: DANOS_LIMPEZA_SIMULAR=1 so simula: nada muda no rootfs" {
  printf '[Desktop Entry]\nExec=calamares\n' > "$RF/etc/skel/Desktop/kubuntu-calamares.desktop"
  DANOS_LIMPEZA_SIMULAR=1 limpar
  [ "$status" -eq 0 ]
  [ -e "$RF/etc/skel/Desktop/kubuntu-calamares.desktop" ]
  [ -e "$RF/usr/lib/danos/instalador/limpar-live" ]
  [ ! -s "$APT_LOG" ]
}

@test "T-LIMP-28: nao mexe nos arquivos de /home (uma /home reaproveitada e da pessoa): historico e atalho de uma casa chamada calamares ficam" {
  mkdir -p "$RF/home/calamares/Desktop"
  printf 'ls\n' > "$RF/home/ana/.bash_history"
  printf '[Desktop Entry]\nExec=dolphin\n' > "$RF/home/calamares/Desktop/arquivos.desktop"
  printf 'ls\n' > "$RF/etc/skel/.bash_history"
  limpar
  [ "$status" -eq 0 ]
  [ -e "$RF/home/ana/.bash_history" ]
  [ -e "$RF/home/calamares/Desktop/arquivos.desktop" ]
  [ ! -e "$RF/etc/skel/.bash_history" ]
}

@test "T-LIMP-29: sem poder ler /etc/shadow ou /etc/passwd a conferencia reprova em vez de passar" {
  rm "$RF/etc/shadow"
  limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"nao consegui ler"* ]]
}

@test "T-LIMP-30: conta com shell e campo de senha vazio no passwd reprova" {
  printf 'live::1001:1001::/home/live:/bin/bash\n' >> "$RF/etc/passwd"
  printf 'live:*:19000:0:99999:7:::\n' >> "$RF/etc/shadow"
  limpar
  [ "$status" -ne 0 ]
  [[ "$output" == *"sem senha: live"* ]]
}

@test "T-LIMP-31: arquivo no diretorio atual que casa com os padroes dos pacotes nao muda o que e removido" {
  mkdir "$BATS_TEST_TMPDIR/cwd"
  : > "$BATS_TEST_TMPDIR/cwd/calamares-x"
  : > "$BATS_TEST_TMPDIR/cwd/live-x"
  : > "$BATS_TEST_TMPDIR/cwd/libcalamares-x"
  run sh -c 'cd "$1" && sh "$2"' _ "$BATS_TEST_TMPDIR/cwd" "$RF/usr/lib/danos/instalador/limpar-live"
  [ "$status" -eq 0 ]
  [ -z "$(grep -E '^(casper|calamares)' "$ESTADO" || true)" ]
}
@test "T-LIMP-33 (D4): o atalho Instalar DanOS sai do menu de aplicativos e o desvio do dpkg da marca sai junto" {
  mkdir -p "$RF/usr/share/applications"
  printf '[Desktop Entry]\nName=Install DanOS\nExec=sudo /usr/bin/calamares-launch-normal\n' > "$RF/usr/share/applications/kubuntu-calamares.desktop"
  printf '[Desktop Entry]\nName=Instalador\nExec=/usr/bin/calamares-launch-oem\n' > "$RF/usr/share/applications/instalador.desktop"
  printf '[Desktop Entry]\nName=Dolphin\nExec=dolphin\n' > "$RF/usr/share/applications/org.kde.dolphin.desktop"
  : > "$RF/usr/share/applications/kubuntu-calamares.desktop.distrib"
  FAKE_DESVIO=/usr/share/applications/kubuntu-calamares.desktop limpar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/usr/share/applications/kubuntu-calamares.desktop" ]
  [ ! -e "$RF/usr/share/applications/kubuntu-calamares.desktop.distrib" ]
  [ ! -e "$RF/usr/share/applications/instalador.desktop" ]
  [ -e "$RF/usr/share/applications/org.kde.dolphin.desktop" ]
  grep -q -- "--root=$RF --list /usr/share/applications/\*calamares\*" "$DIVERT_LOG"
  grep -q -- "--root=$RF --local --remove /usr/share/applications/kubuntu-calamares.desktop" "$DIVERT_LOG"
  [[ "$output" == *"desvio do dpkg removido: /usr/share/applications/kubuntu-calamares.desktop"* ]]
}

@test "T-LIMP-34 (D4): desvio do dpkg que nao sai so avisa; o atalho ja saiu e a instalacao segue" {
  mkdir -p "$RF/usr/share/applications"
  printf '[Desktop Entry]\nExec=sudo /usr/bin/calamares-launch-normal\n' > "$RF/usr/share/applications/kubuntu-calamares.desktop"
  FAKE_DESVIO=/usr/share/applications/kubuntu-calamares.desktop FAKE_DESVIO_ERRO=1 limpar
  [ "$status" -eq 0 ]
  [ ! -e "$RF/usr/share/applications/kubuntu-calamares.desktop" ]
  [[ "$output" == *"nao consegui remover o desvio"* ]]
}

@test "T-LIMP-35: a configuracao do Calamares do DanOS sai de /etc/calamares (so a com a marca do DanOS) e os passos do live saem" {
  for c in keyboard shellprocess_danos-gpu contextualprocess_danos-efi; do
    printf '# SPDX-''License-Identifier: MIT\n---\n' > "$RF/etc/calamares/modules/$c.conf"
  done
  printf '# Configuracao propria do instalador (#46, RF03)\n---\n' > "$RF/etc/calamares/settings.conf"
  printf '# SPDX-''License-Identifier: GPL-3.0-or-later\n---\n' > "$RF/etc/calamares/modules/bootloader.conf"
  mkdir -p "$RF/etc/xdg/autostart"
  : > "$RF/etc/xdg/autostart/danos-teclado-xwayland.desktop"
  : > "$RF/usr/lib/danos/instalador/teclado-xwayland"
  : > "$RF/usr/lib/danos/instalador/ajustar-formatos"
  : > "$RF/usr/lib/danos/instalador/herdar-modelo-teclado"
  limpar
  [ "$status" -eq 0 ]
  for c in keyboard shellprocess_danos-gpu contextualprocess_danos-efi shellprocess_danos-limpeza; do
    [ ! -e "$RF/etc/calamares/modules/$c.conf" ]
  done
  [ ! -e "$RF/etc/calamares/settings.conf" ]
  [ -e "$RF/etc/calamares/modules/bootloader.conf" ]
  [[ "$output" == *"/etc/calamares ficou com arquivos que nao sao do DanOS"* ]]
  [ ! -e "$RF/etc/xdg/autostart/danos-teclado-xwayland.desktop" ]
  [ ! -e "$RF/usr/lib/danos/instalador" ]
}