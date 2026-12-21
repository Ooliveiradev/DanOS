#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0220-atualizacoes (#26, RF35, T-SYS-03): atualizacoes pelo Discover sem reinicio forcado. O Discover, o notificador, o
# PackageKit e o fwupd estao na ISO; a atualizacao "ao reiniciar" e a automatica do Discover estao desligadas; a verificacao e
# diaria; a seguranca automatica (unattended-upgrades) vem DESLIGADA e, ligada, aceita so o canal de seguranca do Ubuntu, sem
# reinicio. Roda sobre um rootfs de mentira, sem root, com os arquivos REAIS do repositorio: reprova o CI se a configuracao faltar.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0220-atualizacoes.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"

# Executavel de mentira (com #!, para o teste -x tambem valer em sistemas de arquivos que so veem o bit pelo shebang).
exe() { printf '#!/bin/sh\n' > "$1"; chmod 0755 "$1"; }

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  L="$RF/usr/lib/x86_64-linux-gnu"
  mkdir -p "$RF/usr/bin" "$RF/usr/libexec/fwupd" "$L/qt6/plugins/discover" "$L/libexec" "$RF/etc/xdg/autostart" \
    "$RF/usr/lib/systemd/system" "$RF/usr/share/polkit-1/actions" "$RF/etc/systemd/system"
  for x in usr/bin/plasma-discover usr/bin/unattended-upgrade usr/libexec/packagekitd usr/libexec/fwupd/fwupd; do exe "$RF/$x"; done
  : > "$L/qt6/plugins/discover/packagekit-backend.so"
  : > "$L/qt6/plugins/discover/fwupd-backend.so"
  : > "$L/libexec/DiscoverNotifier"
  # notificador do pacote plasma-discover-notifier (6.6.7)
  printf '[Desktop Entry]\nType=Application\nExec=/usr/lib/x86_64-linux-gnu/libexec/DiscoverNotifier --check-delay 20\nX-KDE-autostart-phase=1\nOnlyShowIn=KDE\n' \
    > "$RF/etc/xdg/autostart/org.kde.discover.notifier.desktop"
  for t in apt-daily.timer apt-daily-upgrade.timer fwupd-refresh.timer update-notifier-download.timer; do : > "$RF/usr/lib/systemd/system/$t"; done
  # o que o repositorio entrega
  cp -r "$INC/etc/." "$RF/etc/"
  # o 20auto-upgrades do pacote unattended-upgrades (ligado) e o 50 dele, que o DanOS substitui
  printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' > "$RF/etc/apt/apt.conf.d/20auto-upgrades"
  cp "$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy" "$RF/usr/share/polkit-1/actions/"
  cp "$INC/usr/bin/danos-auto-seguranca" "$RF/usr/bin/"
  chmod 0755 "$RF/usr/bin/danos-auto-seguranca"
  export DANOS_ATUALIZACOES_ROOT="$RF"
}

aplicar() { sh "$HOOK"; }

# Troca (ou tira) uma linha de um arquivo do rootfs.
trocar() { sed -i "s|$2|$3|" "$RF/$1"; }

@test "T-SYS-03a: a configuracao do repositorio passa" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"seguranca automatica desligada"* ]]
}

@test "T-SYS-03b: repetir o hook da o mesmo resultado" {
  aplicar
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-SYS-03c: sem o Discover reprova" {
  rm "$RF/usr/bin/plasma-discover"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"plasma-discover"* ]]
}

@test "T-SYS-03d: sem o backend PackageKit do Discover reprova" {
  rm "$L/qt6/plugins/discover/packagekit-backend.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"backend PackageKit"* ]]
}

@test "T-SYS-03e: sem o backend de firmware (fwupd) do Discover reprova" {
  rm "$L/qt6/plugins/discover/fwupd-backend.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"backend de firmware"* ]]
}

@test "T-SYS-03f: sem o notificador reprova" {
  rm "$L/libexec/DiscoverNotifier"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"DiscoverNotifier"* ]]
}

@test "T-SYS-03g: notificador fora do autostart ou escondido reprova" {
  rm "$RF/etc/xdg/autostart/org.kde.discover.notifier.desktop"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"notificador"* ]]
  printf '[Desktop Entry]\nType=Application\nHidden=true\n' > "$RF/etc/xdg/autostart/org.kde.discover.notifier.desktop"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"desligado"* ]]
}

@test "T-SYS-03h: sem o PackageKit, o fwupd ou o unattended-upgrade reprova" {
  rm "$RF/usr/libexec/packagekitd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"packagekitd"* ]]
  exe "$RF/usr/libexec/packagekitd"
  rm "$RF/usr/libexec/fwupd/fwupd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"fwupd"* ]]
  exe "$RF/usr/libexec/fwupd/fwupd"
  rm "$RF/usr/bin/unattended-upgrade"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"unattended-upgrade"* ]]
}

@test "T-SYS-03i: atualizacao offline ('ao reiniciar') ligada reprova (sem reinicio forcado)" {
  trocar etc/xdg/discoverrc 'UseOfflineUpdates=false' 'UseOfflineUpdates=true'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"UseOfflineUpdates=false"* ]]
}

@test "T-SYS-03j: sem o discoverrc reprova (o padrao tem que estar escrito)" {
  rm "$RF/etc/xdg/discoverrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"UseOfflineUpdates=false"* ]]
}

@test "T-SYS-03k: o Discover aplicando sozinho reprova" {
  trocar etc/xdg/PlasmaDiscoverUpdates 'UseUnattendedUpdates=false' 'UseUnattendedUpdates=true'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"UseUnattendedUpdates=false"* ]]
}

@test "T-SYS-03l: aviso mais frequente que o diario reprova" {
  trocar etc/xdg/PlasmaDiscoverUpdates 'RequiredNotificationInterval=86400' 'RequiredNotificationInterval=3600'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"RequiredNotificationInterval=86400"* ]]
}

@test "T-SYS-03m: a chave do discoverrc em outra secao nao vale" {
  printf '[Outra]\nUseOfflineUpdates=false\n' > "$RF/etc/xdg/discoverrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"UseOfflineUpdates=false"* ]]
}

@test "T-SYS-03n: seguranca automatica ligada de fabrica reprova" {
  trocar etc/apt/apt.conf.d/21danos-atualizacoes 'Unattended-Upgrade "0"' 'Unattended-Upgrade "1"'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *'Unattended-Upgrade "0"'* ]]
}

@test "T-SYS-03o: sem verificacao diaria reprova" {
  trocar etc/apt/apt.conf.d/21danos-atualizacoes 'Update-Package-Lists "1"' 'Update-Package-Lists "0"'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"Update-Package-Lists"* ]]
}

@test "T-SYS-03p: sem o arquivo de origens reprova" {
  rm "$RF/etc/apt/apt.conf.d/52danos-unattended-upgrades"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"52danos-unattended-upgrades"* ]]
}

@test "T-SYS-03q: origem alem da de seguranca (o pocket da versao ou o ESM) reprova" {
  trocar etc/apt/apt.conf.d/52danos-unattended-upgrades 'Ubuntu:${distro_codename}-security";' 'Ubuntu:${distro_codename}-security";\n\t"Ubuntu:${distro_codename}";'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"exatamente uma origem"* ]]
}

@test "T-SYS-03r: origem com \${distro_id} reprova (no DanOS ele vale DanOS e nada seria instalado)" {
  trocar etc/apt/apt.conf.d/52danos-unattended-upgrades '"Ubuntu:' '"${distro_id}:'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"distro_id"* ]]
}

@test "T-SYS-03s: sem esvaziar a lista do pacote reprova" {
  sed -i '/^#clear Unattended-Upgrade::Allowed-Origins;$/d' "$RF/etc/apt/apt.conf.d/52danos-unattended-upgrades"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"#clear"* ]]
}

@test "T-SYS-03t: reinicio automatico ou instalar ao desligar reprova" {
  trocar etc/apt/apt.conf.d/52danos-unattended-upgrades 'Automatic-Reboot "false"' 'Automatic-Reboot "true"'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"Automatic-Reboot"* ]]
  cp "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" "$RF/etc/apt/apt.conf.d/"
  trocar etc/apt/apt.conf.d/52danos-unattended-upgrades 'InstallOnShutdown "false"' 'InstallOnShutdown "true"'
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"InstallOnShutdown"* ]]
}

@test "T-SYS-03u: arquivo do apt com numero maior que desfaz a configuracao reprova" {
  printf 'APT::Periodic::Unattended-Upgrade "1";\n' > "$RF/etc/apt/apt.conf.d/60outro"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"60outro"* ]]
  rm "$RF/etc/apt/apt.conf.d/60outro"
  printf 'Unattended-Upgrade::Allowed-Origins { "Ubuntu:${distro_codename}"; };\n' > "$RF/etc/apt/apt.conf.d/90outro"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"90outro"* ]]
}

@test "T-SYS-03v: o 20auto-upgrades do pacote (ligado) com numero menor nao atrapalha" {
  [ "$(grep -c 'Unattended-Upgrade "1"' "$RF/etc/apt/apt.conf.d/20auto-upgrades")" -eq 1 ]
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-SYS-03w: o fwupd-refresh volta a toda hora ou sem a condicao de tomada reprova" {
  rm "$RF/etc/systemd/system/fwupd-refresh.timer.d/danos.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"OnCalendar=daily"* ]]
  cp "$INC/etc/systemd/system/fwupd-refresh.timer.d/danos.conf" "$RF/etc/systemd/system/fwupd-refresh.timer.d/"
  rm "$RF/etc/systemd/system/fwupd-refresh.service.d/danos.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"ConditionACPower=true"* ]]
}

@test "T-SYS-03x: timer mascarado ou ausente reprova (apt, fwupd e update-notifier-download ficam ligados por decisao do dono)" {
  for t in apt-daily.timer apt-daily-upgrade.timer fwupd-refresh.timer update-notifier-download.timer; do
    ln -s /dev/null "$RF/etc/systemd/system/$t"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"$t esta mascarado"* ]]
    rm "$RF/etc/systemd/system/$t"
    rm "$RF/usr/lib/systemd/system/$t"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"falta $t"* ]]
    : > "$RF/usr/lib/systemd/system/$t"
  done
}

@test "T-SYS-03y: sem o programa ou a acao do polkit da seguranca automatica reprova" {
  rm "$RF/usr/bin/danos-auto-seguranca"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"danos-auto-seguranca"* ]]
  cp "$INC/usr/bin/danos-auto-seguranca" "$RF/usr/bin/"
  chmod 0755 "$RF/usr/bin/danos-auto-seguranca"
  rm "$RF/usr/share/polkit-1/actions/org.danos.autoseguranca.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"polkit"* ]]
  # Acao que pede senha fora da sessao ativa (allow_any ou allow_inactive diferente de no) reprova a build.
  cp "$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy" "$RF/usr/share/polkit-1/actions/"
  sed -i "s|<allow_any>no</allow_any>|<allow_any>auth_admin_keep</allow_any>|" "$RF/usr/share/polkit-1/actions/org.danos.autoseguranca.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"allow_any"* ]]
  cp "$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy" "$RF/usr/share/polkit-1/actions/"
  sed -i "s|<allow_inactive>no</allow_inactive>|<allow_inactive>auth_admin_keep</allow_inactive>|" "$RF/usr/share/polkit-1/actions/org.danos.autoseguranca.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"allow_inactive"* ]]
  cp "$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy" "$RF/usr/share/polkit-1/actions/"
  # O valor certo em comentario ou numa segunda acao nao basta: cada contexto aparece uma vez so.
  echo '<!-- <allow_any>no</allow_any> -->' >> "$RF/usr/share/polkit-1/actions/org.danos.autoseguranca.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"allow_any"* ]]
  cp "$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy" "$RF/usr/share/polkit-1/actions/"
}

@test "T-SYS-03z: o apt le os arquivos do repositorio: verificacao diaria, seguranca desligada, uma origem so (apt-config real)" {
  command -v apt-config > /dev/null || skip "sem apt-config"
  d="$BATS_TEST_TMPDIR/aptcfg"
  mkdir -p "$d/parts"
  cp "$RF"/etc/apt/apt.conf.d/20auto-upgrades "$RF"/etc/apt/apt.conf.d/21danos-atualizacoes "$RF"/etc/apt/apt.conf.d/52danos-unattended-upgrades "$d/parts/"
  # o 50unattended-upgrades do pacote (origens padrao), que o 52 do DanOS esvazia
  cat > "$d/parts/50unattended-upgrades" << 'EOF'
Unattended-Upgrade::Allowed-Origins {
	"${distro_id}:${distro_codename}";
	"${distro_id}:${distro_codename}-security";
	"${distro_id}ESMApps:${distro_codename}-apps-security";
	"${distro_id}ESM:${distro_codename}-infra-security";
};
Unattended-Upgrade::Automatic-Reboot "true";
EOF
  printf 'Dir::Etc::parts "%s";\nDir::Etc::main "/dev/null";\n' "$d/parts" > "$d/apt.conf"
  run env APT_CONFIG="$d/apt.conf" apt-config dump
  [ "$status" -eq 0 ]
  [[ "$output" == *'APT::Periodic::Unattended-Upgrade "0";'* ]]
  [[ "$output" == *'APT::Periodic::Update-Package-Lists "1";'* ]]
  [[ "$output" == *'Unattended-Upgrade::Automatic-Reboot "false";'* ]]
  [ "$(printf '%s\n' "$output" | grep -c '^Unattended-Upgrade::Allowed-Origins::')" -eq 1 ]
  [[ "$output" == *'Unattended-Upgrade::Allowed-Origins:: "Ubuntu:${distro_codename}-security";'* ]]
}

@test "T-SYS-03aa: o hook da marca mantem o codinome da base e o Origin do repositorio de seguranca e Ubuntu por extenso" {
  # DISTRIB_ID vira DanOS (hook 0130): por isso a origem nao pode usar \${distro_id}. O codinome continua o da base.
  grep -q '^DISTRIB_ID=\$DANOS_NAME$' "$RAIZ/iso/config/hooks/normal/0130-marca.hook.chroot"
  grep -q '^DISTRIB_CODENAME=\$CODENAME$' "$RAIZ/iso/config/hooks/normal/0130-marca.hook.chroot"
  if grep -v '^[[:space:]]*//' "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" | grep -q 'distro_id'; then false; fi
}

@test "T-SYS-03ab: sem telemetria: nada do que o hook entrega envia relatorio" {
  # a lista de arquivos do DanOS para atualizacoes nao liga relatorios nem e-mail do unattended-upgrades
  if grep -rEi 'Mail|Report|Telemetr|Feedback|apt_news' "$INC/etc/apt/apt.conf.d/21danos-atualizacoes" "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" \
    "$INC/etc/xdg/discoverrc" "$INC/etc/xdg/PlasmaDiscoverUpdates" | grep -v '^[^:]*:[[:space:]]*//' | grep -v ':#'; then false; fi
  # o hook 0170 segue desligando os coletores (apport, whoopsie, ...)
  [ -f "$RAIZ/iso/config/hooks/normal/0170-coletores-desligados.hook.chroot" ]
}

@test "T-SYS-03ac: a lista de pacotes declara os pacotes e o build-iso confere o rootfs final e ajusta o modo do programa" {
  for p in plasma-discover plasma-discover-notifier plasma-discover-backend-fwupd fwupd unattended-upgrades packagekit update-notifier-common; do
    grep -qx "$p" "$RAIZ/iso/config/package-lists/desktop.list.chroot"
  done
  grep -q 'DANOS_ATUALIZACOES_ROOT=.*0220-atualizacoes.hook.chroot' "$RAIZ/scripts/build-iso.sh"
  grep -q 'rootfs/usr/bin/danos-auto-seguranca' "$RAIZ/scripts/build-iso.sh"
  grep -q 'iso/config/includes.chroot/usr/bin/danos-auto-seguranca' "$RAIZ/.github/workflows/lint.yml"
}

@test "T-SYS-03ad: a sonda e o boot-test conferem a configuracao no boot real" {
  grep -q 'DANOS-ATUALIZACOES periodico=' "$INC/usr/lib/danos/danos-boot-session-probe"
  grep -q 'DANOS-ATUALIZACOES' "$RAIZ/scripts/boot-test.sh"
  grep -q 'atualizacoes-incompleto' "$RAIZ/scripts/boot-test.sh"
  grep -q 'atualizacoes-sem-sonda' "$RAIZ/scripts/boot-test.sh"
  grep -q 'periodico=1 auto=0 origens=1 seguranca=1 reboot=false offline=false unattended=false ' "$RAIZ/scripts/boot-test.sh"
}
