#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0200-flathub (#57, RF24, T-DEV-04): a ISO leva o Flatpak, o backend Flatpak do Discover, o portal do KDE, o
# flathub.flatpakrepo oficial (hash fixado) e a danos-flathub.service que registra o remoto no boot. Sem o backend Snap.
# Roda sobre um rootfs de mentira, sem root. Os testes conferem os arquivos REAIS do repositorio: reprovam o CI se
# o remoto ou o backend sairem da ISO.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0200-flathub.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"
REPO_SHA=3371dd250e61d9e1633630073fefda153cd4426f72f4afa0c3373ae2e8fea03a

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/bin" "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/discover" "$RF/usr/share/xdg-desktop-portal/portals" \
    "$RF/usr/share/danos" "$RF/usr/lib/systemd/system"
  printf '#!/bin/sh\necho "Flatpak 1.16.6"\n' > "$RF/usr/bin/flatpak"
  chmod 0755 "$RF/usr/bin/flatpak"
  : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/discover/flatpak-backend.so"
  : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/discover/packagekit-backend.so"
  : > "$RF/usr/share/xdg-desktop-portal/portals/kde.portal"
  cp "$INC/usr/share/danos/flathub.flatpakrepo" "$RF/usr/share/danos/"
  cp "$INC/usr/lib/systemd/system/danos-flathub.service" "$RF/usr/lib/systemd/system/"
}

aplicar() { DANOS_FLATHUB_ROOT="$RF" sh "$HOOK"; }

@test "T-DEV-04a: a configuracao do repositorio passa e habilita a unit" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"flatpak 1.16.6"* ]]
  [ -L "$RF/etc/systemd/system/multi-user.target.wants/danos-flathub.service" ]
}

@test "T-DEV-04b: repetir o hook da o mesmo resultado" {
  aplicar
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DEV-04c: sem o flatpak reprova" {
  rm "$RF/usr/bin/flatpak"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/usr/bin/flatpak"* ]]
}

@test "T-DEV-04d: sem o backend Flatpak do Discover reprova" {
  rm "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/discover/flatpak-backend.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"backend Flatpak do Discover"* ]]
}

@test "T-DEV-04e: com o backend Snap do Discover reprova (RF32)" {
  : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/discover/snap-backend.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"backend Snap"* ]]
}

@test "T-DEV-04f: sem o portal do KDE reprova" {
  rm "$RF/usr/share/xdg-desktop-portal/portals/kde.portal"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"xdg-desktop-portal-kde"* ]]
}

@test "T-DEV-04g: sem o flathub.flatpakrepo reprova" {
  rm "$RF/usr/share/danos/flathub.flatpakrepo"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"flathub.flatpakrepo"* ]]
}

@test "T-DEV-04h: flathub.flatpakrepo alterado (hash diferente) reprova" {
  sed -i 's|^Url=.*|Url=https://exemplo.invalido/repo/|' "$RF/usr/share/danos/flathub.flatpakrepo"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"SHA-256"* ]]
}

@test "T-DEV-04i: sem a unit reprova" {
  rm "$RF/usr/lib/systemd/system/danos-flathub.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"danos-flathub.service"* ]]
}

@test "T-DEV-04j: unit sem --system reprova" {
  sed -i 's| --system||' "$RF/usr/lib/systemd/system/danos-flathub.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"--system"* ]]
}

@test "T-DEV-04k: o arquivo do repositorio tem o SHA-256 fixado e a chave Flathub" {
  [ "$(sha256sum "$INC/usr/share/danos/flathub.flatpakrepo" | cut -d' ' -f1)" = "$REPO_SHA" ]
  grep -q "^SHA256_ESPERADO=$REPO_SHA\$" "$HOOK"
  grep -q '^Url=https://dl.flathub.org/repo/$' "$INC/usr/share/danos/flathub.flatpakrepo"
  command -v gpg > /dev/null || skip "sem gpg"
  gpg --batch --show-keys --with-colons --fingerprint <(sed -n 's/^GPGKey=//p' "$INC/usr/share/danos/flathub.flatpakrepo" | base64 -d) \
    | grep -q '^fpr:::::::::6E5C05D979C76DAF93C081354184DD4D907A7CAE:'
}

@test "T-DEV-04l: a unit nao precisa de rede e registra no escopo do sistema" {
  u="$INC/usr/lib/systemd/system/danos-flathub.service"
  if grep -Eqi 'network-online|After=.*network|Wants=.*network' "$u"; then false; fi
  grep -q '^ExecStart=/usr/bin/flatpak remote-add --system --if-not-exists flathub /usr/share/danos/flathub.flatpakrepo$' "$u"
  grep -q '^WantedBy=multi-user.target$' "$u"
}

@test "T-DEV-04p: a unit e de primeira execucao: so grava a marca se registrou e nao roda de novo com ela" {
  u="$INC/usr/lib/systemd/system/danos-flathub.service"
  grep -q '^ConditionPathExists=!/var/lib/danos/flathub-registrado$' "$u"
  grep -q '^StateDirectory=danos$' "$u"
  # a marca vem depois do remote-add e so em sucesso (ExecStartPost nao roda se o ExecStart falhar)
  grep -q '^ExecStartPost=/usr/bin/touch /var/lib/danos/flathub-registrado$' "$u"
  [ "$(grep -n '^ExecStart=' "$u" | cut -d: -f1)" -lt "$(grep -n '^ExecStartPost=' "$u" | cut -d: -f1)" ]
}
@test "T-DEV-04m: nenhum hook faz remote-add nem engole falha com || true" {
  if grep -rEq '^[[:space:]]*(/usr/bin/)?flatpak[[:space:]]+remote-add' "$RAIZ/iso/config/hooks"; then false; fi
  if grep -Ev '^[[:space:]]*#' "$HOOK" | grep -q '|| true'; then false; fi
  [ ! -e "$RAIZ/iso/config/hooks/normal/0100-flathub.hook.chroot" ]
}

@test "T-DEV-04n: as listas trazem flatpak, o backend e o portal; o purge tira o backend Snap" {
  grep -qx 'flatpak' "$RAIZ/iso/config/package-lists/dev.list.chroot"
  grep -qx 'plasma-discover-backend-flatpak' "$RAIZ/iso/config/package-lists/desktop.list.chroot"
  grep -qx 'xdg-desktop-portal-kde' "$RAIZ/iso/config/package-lists/desktop.list.chroot"
  grep -qx 'plasma-discover-backend-snap' "$RAIZ/iso/config/purge.list"
}

@test "T-DEV-04o: a sonda e o boot-test conferem o remoto no boot real" {
  grep -q 'DANOS-FLATPAK remoto=' "$INC/usr/lib/danos/danos-boot-session-probe"
  grep -q 'DANOS-FLATPAK' "$RAIZ/scripts/boot-test.sh"
  grep -q 'flathub-ausente' "$RAIZ/scripts/boot-test.sh"
  grep -q 'bwrap=\$fhbwrap' "$INC/usr/lib/danos/danos-boot-session-probe"
}
