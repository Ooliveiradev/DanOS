#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0250-containers-rootless (#54, RF21, T-DEV-02 e T-DEV-03): a ISO leva o Podman rootless com tudo que o Ubuntu marca como
# recomendado (uidmap, rede rootless, catatonit), o Distrobox, subuid e subgid de 65536 por usuario novo, nomes curtos que
# resolvem sem pergunta, sem buildah e sem servico de conteiner ligado. Roda sobre um rootfs de mentira, sem root. Os testes de
# lista e de sonda conferem os arquivos REAIS do repositorio.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0250-containers-rootless.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"
LISTA="$RAIZ/iso/config/package-lists/dev.list.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/bin" "$RF/usr/lib/podman" "$RF/usr/libexec/podman" "$RF/etc/containers/registries.conf.d" \
    "$RF/usr/lib/systemd/system" "$RF/etc/systemd/system"
  for b in crun conmon pasta slirp4netns catatonit distrobox fuse-overlayfs; do
    printf '#!/bin/sh\n' > "$RF/usr/bin/$b"
    chmod 0755 "$RF/usr/bin/$b"
  done
  printf '#!/bin/sh\necho "podman version 5.7.0"\n' > "$RF/usr/bin/podman"
  chmod 0755 "$RF/usr/bin/podman"
  for b in newuidmap newgidmap; do
    printf '#!/bin/sh\n' > "$RF/usr/bin/$b"
    chmod 4755 "$RF/usr/bin/$b"
  done
  for b in netavark aardvark-dns; do
    printf '#!/bin/sh\n' > "$RF/usr/lib/podman/$b"
    chmod 0755 "$RF/usr/lib/podman/$b"
  done
  printf 'SUB_UID_MIN 100000\nSUB_UID_MAX 600100000\nSUB_UID_COUNT 65536\nSUB_GID_MIN 100000\nSUB_GID_MAX 600100000\nSUB_GID_COUNT 65536\n' \
    > "$RF/etc/login.defs"
  printf '[aliases]\n  "alpine" = "docker.io/library/alpine"\n  "debian" = "docker.io/library/debian"\n  "ubuntu" = "docker.io/library/ubuntu"\n' \
    > "$RF/etc/containers/registries.conf.d/shortnames.conf"
  printf '{"default":[{"type":"insecureAcceptAnything"}]}\n' > "$RF/etc/containers/policy.json"
  cp "$INC/usr/lib/systemd/system/danos-boot-containers-probe.service" "$INC/usr/lib/systemd/system/danos-containers-live.service" \
    "$RF/usr/lib/systemd/system/"
  mkdir -p "$RF/usr/share/danos"
  cp "$INC/usr/share/danos/containers-storage-live.conf" "$RF/usr/share/danos/"
  mkdir -p "$RF/usr/lib/danos"
  cp "$INC/usr/lib/danos/danos-containers-live" "$RF/usr/lib/danos/"
  chmod 0755 "$RF/usr/lib/danos/danos-containers-live"
}

aplicar() { DANOS_CONTAINERS_ROOT="$RF" sh "$HOOK"; }

@test "T-DEV-02a: a imagem completa passa e habilita a sonda" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"Podman 5.7.0 rootless"* ]]
  [ -L "$RF/etc/systemd/system/graphical.target.wants/danos-boot-containers-probe.service" ]
  [ -L "$RF/etc/systemd/system/multi-user.target.wants/danos-containers-live.service" ]
}

@test "T-DEV-02b: repetir o hook da o mesmo resultado" {
  aplicar
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DEV-02c: sem cada binario reprova e nomeia o que falta" {
  for par in podman:podman crun:crun conmon:conmon pasta:pasta slirp4netns:slirp4netns catatonit:catatonit distrobox:distrobox fuse-overlayfs:fuse-overlayfs; do
    rm -f "$RF/usr/bin/${par%%:*}"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"falta ${par#*:}"* ]]
    printf '#!/bin/sh\n' > "$RF/usr/bin/${par%%:*}"
    chmod 0755 "$RF/usr/bin/${par%%:*}"
  done
}

@test "T-DEV-02d: sem netavark ou aardvark-dns (rede e DNS entre conteineres) reprova" {
  rm "$RF/usr/lib/podman/netavark"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta netavark"* ]]
  : > "$RF/usr/lib/podman/netavark"
  chmod 0755 "$RF/usr/lib/podman/netavark"
  rm "$RF/usr/lib/podman/aardvark-dns"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta aardvark-dns"* ]]
}

@test "T-DEV-02e: aceita o conmon, o netavark e o catatonit no libexec" {
  rm "$RF/usr/bin/conmon" "$RF/usr/bin/catatonit" "$RF/usr/lib/podman/netavark"
  for b in conmon catatonit netavark; do
    printf '#!/bin/sh\n' > "$RF/usr/libexec/podman/$b"
    chmod 0755 "$RF/usr/libexec/podman/$b"
  done
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DEV-02f: newuidmap sem setuid reprova (Podman rootless so mapearia um uid)" {
  chmod 0755 "$RF/usr/bin/newuidmap"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"newuidmap nao e setuid"* ]]
}

@test "T-DEV-02g: sem newgidmap reprova" {
  rm "$RF/usr/bin/newgidmap"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"newgidmap"* ]]
}

@test "T-DEV-02h: com buildah reprova (122 MiB)" {
  printf '#!/bin/sh\n' > "$RF/usr/bin/buildah"
  chmod 0755 "$RF/usr/bin/buildah"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"buildah"* ]]
}

@test "T-DEV-02i: login.defs sem SUB_UID_COUNT, ou abaixo de 65536, reprova" {
  sed -i '/^SUB_UID_COUNT/d' "$RF/etc/login.defs"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"SUB_UID_COUNT"* ]]
  printf 'SUB_UID_COUNT 65536\n' >> "$RF/etc/login.defs"
  sed -i 's/^SUB_GID_COUNT.*/SUB_GID_COUNT 1000/' "$RF/etc/login.defs"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"SUB_GID_COUNT=1000"* ]]
}

@test "T-DEV-02j: sem o shortnames.conf, ou sem o nome alpine, reprova" {
  sed -i '/"alpine"/d' "$RF/etc/containers/registries.conf.d/shortnames.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *'"alpine"'* ]]
  rm "$RF/etc/containers/registries.conf.d/shortnames.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"shortnames.conf"* ]]
}

@test "T-DEV-02k: nome curto que aponta para outro registro reprova" {
  sed -i 's|docker.io/library/ubuntu|quay.io/outro/ubuntu|' "$RF/etc/containers/registries.conf.d/shortnames.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *'"ubuntu"'* ]]
}

@test "T-DEV-02l: podman.socket ou outro servico do Podman habilitado reprova" {
  mkdir -p "$RF/etc/systemd/system/sockets.target.wants"
  ln -s /usr/lib/systemd/system/podman.socket "$RF/etc/systemd/system/sockets.target.wants/podman.socket"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"servico do Podman habilitado"* ]]
  rm "$RF/etc/systemd/system/sockets.target.wants/podman.socket"
  mkdir -p "$RF/etc/systemd/user/default.target.wants"
  ln -s /usr/lib/systemd/user/podman-restart.service "$RF/etc/systemd/user/default.target.wants/podman-restart.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"podman-restart.service"* ]]
}

@test "T-DEV-02m: sem a unit da sonda, ou sem a condicao do boot-test, reprova" {
  sed -i '/^ConditionKernelCommandLine=/d' "$RF/usr/lib/systemd/system/danos-boot-containers-probe.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"danos.boot-test"* ]]
  rm "$RF/usr/lib/systemd/system/danos-boot-containers-probe.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"danos-boot-containers-probe.service"* ]]
}

@test "T-DEV-02n: o dev.list.chroot lista cada pacote do Podman rootless por nome, sem buildah" {
  for p in podman distrobox uidmap passt slirp4netns dbus-user-session netavark aardvark-dns crun catatonit fuse-overlayfs; do
    grep -qx "$p" "$LISTA"
  done
  if grep -Ev '^[[:space:]]*#' "$LISTA" | grep -qx 'buildah'; then false; fi
}

@test "T-DEV-02o: o hook roda no numero reservado (0250) e nao mexe na restricao de user namespaces" {
  [ -f "$HOOK" ]
  # Nenhuma linha de codigo (fora comentario) escreve a chave nem o sysctl.
  if grep -Ev '^[[:space:]]*#' "$HOOK" | grep -Eq 'apparmor_restrict_unprivileged_userns|sysctl'; then false; fi
}

@test "T-DEV-02p: a sonda e o boot-test exigem pacotes, subid, rodar e construir" {
  P="$INC/usr/lib/danos/danos-boot-containers-probe"
  grep -q 'DANOS-CONTAINERS pacotes=\$pacotes subid=\$subid rodar=\$rodar' "$P"
  # --rootfs e interruptor: depois dele so o caminho e o comando (opcao depois dele vira o comando do conteiner).
  grep -q 'podman run --rm --network "\$1" --rootfs "\$mini/rootfs" /usr/bin/true' "$P"
  grep -q 'useradd -m -s /bin/bash -U' "$P"
  grep -q 'pacotes=ok subid=ok rodar=ok' "$RAIZ/scripts/boot-test.sh"
  grep -q 'containers-pacotes' "$RAIZ/scripts/boot-test.sh"
  grep -q 'containers-nao-roda' "$RAIZ/scripts/boot-test.sh"
  grep -q 'containers-sem-subid' "$RAIZ/scripts/boot-test.sh"
  grep -q 'containers-sem-build' "$RAIZ/scripts/boot-test.sh"
  grep -q 'podman build --no-cache' "$P"
  grep -q 'FROM scratch' "$P"
}

@test "T-DEV-02q: a sonda nao baixa imagem (sem pull, sem create, so build local, sem nome de imagem de registro)" {
  P="$INC/usr/lib/danos/danos-boot-containers-probe"
  if grep -Ev '^[[:space:]]*#' "$P" | grep -Eq 'podman (pull|create)|distrobox (create|enter)|docker\.io|quay\.io'; then false; fi
}

@test "T-DEV-02r: a sonda devolve a chave de user namespaces ao valor anterior" {
  P="$INC/usr/lib/danos/danos-boot-containers-probe"
  grep -q 'anterior="\$(tr -d' "$P"
  grep -q 'echo "\$anterior" > "\$CHAVE"' "$P"
  grep -q 'chave_restaurada' "$P"
  # o boot-test espera pela ultima linha, que a sonda escreve sempre (tambem sem a chave gravavel)
  [ "$(grep -v '^[[:space:]]*#' "$P" | grep -v '^[[:space:]]*$' | tail -n 1)" = 'echo "DANOS-CONTAINERS-DIAG fim"' ]
  grep -q "DANOS-CONTAINERS-DIAG fim" "$RAIZ/scripts/boot-test.sh"
}

@test "T-DEV-03a: o Distrobox vem da lista e a sonda confere o comando" {
  grep -qx 'distrobox' "$LISTA"
  grep -q 'distrobox list' "$INC/usr/lib/danos/danos-boot-containers-probe"
}

@test "T-DEV-02s: a imagem com /etc/containers/storage.conf reprova (o instalado herdaria o fuse-overlayfs do live)" {
  printf '[storage]\ndriver = "overlay"\n' > "$RF/etc/containers/storage.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"storage.conf existe na imagem"* ]]
}

@test "T-DEV-02t: a unit do live fica so no live e chama o script" {
  u="$INC/usr/lib/systemd/system/danos-containers-live.service"
  grep -qx 'ConditionPathExists=/rofs/etc' "$u"
  grep -qx 'ExecStart=/usr/lib/danos/danos-containers-live' "$u"
  grep -qx 'mount_program = "/usr/bin/fuse-overlayfs"' "$INC/usr/share/danos/containers-storage-live.conf"
  sed -i '/^ConditionPathExists=\/rofs\/etc$/d' "$RF/usr/lib/systemd/system/danos-containers-live.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"so no live"* ]]
}

@test "T-DEV-02u: sem o arquivo de armazenamento do live, ou com storage.conf no /etc/skel, reprova" {
  mkdir -p "$RF/etc/skel/.config/containers"
  : > "$RF/etc/skel/.config/containers/storage.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/skel"* ]]
  rm "$RF/etc/skel/.config/containers/storage.conf"
  rm "$RF/usr/share/danos/containers-storage-live.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"containers-storage-live.conf"* ]]
}

@test "T-DEV-02v: o script do live grava o storage.conf do usuario de /home e nao sobrescreve o que existe" {
  [ "$(id -u)" -ne 0 ] || skip "como root o install -o muda o dono de verdade"
  eu="$(id -u)"; grupo="$(id -g)"
  mkdir -p "$RF/home/ana" "$RF/home/bia/.config/containers" "$RF/var/lib/sis"
  printf 'meu\n' > "$RF/home/bia/.config/containers/storage.conf"
  printf 'root:x:0:0::/root:/bin/sh\nana:x:%s:%s::/home/ana:/bin/bash\nbia:x:%s:%s::/home/bia:/bin/bash\nsis:x:%s:%s::/var/lib/sis:/bin/false\n' \
    "$eu" "$grupo" "$eu" "$grupo" "$eu" "$grupo" > "$RF/etc/passwd"
  [ "$eu" -ge 1000 ] || skip "o teste precisa de um uid de usuario comum"
  run env DANOS_LIVE_ROOT="$RF" sh "$INC/usr/lib/danos/danos-containers-live"
  [ "$status" -eq 0 ]
  grep -qx 'mount_program = "/usr/bin/fuse-overlayfs"' "$RF/home/ana/.config/containers/storage.conf"
  [ "$(cat "$RF/home/bia/.config/containers/storage.conf")" = meu ]
  [ ! -e "$RF/var/lib/sis/.config/containers/storage.conf" ]
  [[ "$output" == *"ana usa fuse-overlayfs"* ]]
  [[ "$output" != *"bia"* ]]
}