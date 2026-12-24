#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Compatibilidade com Docker (#59, RF21): hook 0340-docker-compat (docker e docker compose sobre o Podman, sem Docker Engine na ISO) e
# danos-docker (troca A para B e volta, aviso do grupo docker, polkit). Roda sobre um rootfs e comandos de mentira, sem root, com os
# arquivos REAIS do repositorio.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0340-docker-compat.hook.chroot"
INC="$RAIZ/iso/config/includes.chroot"
FRENTE="$INC/usr/bin/danos-docker"
HELPER="$INC/usr/lib/danos/danos-docker-helper"
POLICY="$INC/usr/share/polkit-1/actions/org.danos.docker.policy"
LISTA="$RAIZ/iso/config/package-lists/dev.list.chroot"

setup() {
  [ "$(id -u)" -ne 0 ] || skip "os testes recusam rodar como root"
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/bin" "$RF/usr/lib/danos" "$RF/usr/share/polkit-1/actions" "$RF/etc/systemd/system"
  printf '#!/bin/sh\n' > "$RF/usr/bin/podman"
  printf '#!/bin/sh\n' > "$RF/usr/bin/podman-compose"
  chmod 0755 "$RF/usr/bin/podman" "$RF/usr/bin/podman-compose"
  ln -s podman "$RF/usr/bin/docker"
  cp "$FRENTE" "$RF/usr/bin/danos-docker"
  cp "$HELPER" "$RF/usr/lib/danos/danos-docker-helper"
  cp "$POLICY" "$RF/usr/share/polkit-1/actions/"
  chmod 0755 "$RF/usr/bin/danos-docker" "$RF/usr/lib/danos/danos-docker-helper"

  # Mundo de mentira do helper: pacotes instalados = arquivos em $T/pkg, usuario ana (uid 1000), grupos de ana em $T/grupos.
  T="$BATS_TEST_TMPDIR/teste"
  mkdir -p "$T/bin" "$T/pkg" "$T/root"
  : > "$T/pkg/podman-docker"
  : > "$T/grupos"
  echo ana > "$T/usuario"
  cat > "$T/bin/dpkg-query" << 'EOF'
#!/bin/sh
for a in "$@"; do p="$a"; done
if [ -e "$DANOS_DOCKER_TESTE/pkg/$p" ]; then printf 'install ok installed'; else exit 1; fi
EOF
  cat > "$T/bin/apt-get" << 'EOF'
#!/bin/sh
echo "$*" >> "$DANOS_DOCKER_TESTE/apt.log"
[ ! -e "$DANOS_DOCKER_TESTE/apt-falha" ] || { echo "E: sem rede" >&2; exit 100; }
for a in "$@"; do
  case "$a" in
    -*) ;;
    install) ;;
    *-) rm -f "$DANOS_DOCKER_TESTE/pkg/${a%-}" ;;
    *) : > "$DANOS_DOCKER_TESTE/pkg/$a" ;;
  esac
done
if [ -e "$DANOS_DOCKER_TESTE/pkg/docker.io" ]; then : > "$DANOS_DOCKER_TESTE/grupo-docker"; fi
EOF
  cat > "$T/bin/getent" << 'EOF'
#!/bin/sh
case "$1 $2" in
  "passwd 1000") echo "ana:x:1000:1000::/home/ana:/bin/bash" ;;
  "group docker") [ -e "$DANOS_DOCKER_TESTE/grupo-docker" ] && echo "docker:x:999:" ;;
  *) exit 2 ;;
esac
EOF
  cat > "$T/bin/id" << 'EOF'
#!/bin/sh
case "$1" in
  -nG) cat "$DANOS_DOCKER_TESTE/grupos" ;;
  *) exec /usr/bin/id "$@" ;;
esac
EOF
  cat > "$T/bin/usermod" << 'EOF'
#!/bin/sh
echo "usermod $*" >> "$DANOS_DOCKER_TESTE/acoes.log"
echo "ana docker" > "$DANOS_DOCKER_TESTE/grupos"
EOF
  cat > "$T/bin/gpasswd" << 'EOF'
#!/bin/sh
echo "gpasswd $*" >> "$DANOS_DOCKER_TESTE/acoes.log"
echo "ana" > "$DANOS_DOCKER_TESTE/grupos"
EOF
  cat > "$T/bin/systemctl" << 'EOF'
#!/bin/sh
echo "systemctl $*" >> "$DANOS_DOCKER_TESTE/acoes.log"
EOF
  chmod 0755 "$T"/bin/*
  export DANOS_DOCKER_TESTE="$T"
}

aplicar() { DANOS_DOCKER_ROOT="$RF" sh "$HOOK"; }
helper() { sh "$HELPER" "$@"; }

@test "T-DOCKER-01: a imagem completa passa e cria o nodocker" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"docker e docker compose sobre o Podman"* ]]
  [ -f "$RF/etc/containers/nodocker" ]
}

@test "T-DOCKER-02: repetir o hook da o mesmo resultado" {
  aplicar
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DOCKER-03: sem o docker, ou com um docker que nao e o do Podman, reprova" {
  rm "$RF/usr/bin/docker"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"podman-docker"* ]]
  : > "$RF/usr/bin/outro"
  ln -s outro "$RF/usr/bin/docker"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao aponta para o Podman"* ]]
  rm "$RF/usr/bin/docker"
  printf '#!/bin/sh\necho oi\n' > "$RF/usr/bin/docker"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao chama o Podman"* ]]
  printf '#!/bin/sh\nexec /usr/bin/podman "$@"\n' > "$RF/usr/bin/docker"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DOCKER-04: sem o podman-compose reprova" {
  rm "$RF/usr/bin/podman-compose"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"podman-compose"* ]]
}

@test "T-DOCKER-05: com o dockerd (docker.io) na imagem reprova" {
  : > "$RF/usr/bin/dockerd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"dockerd"* ]]
}

@test "T-DOCKER-06: docker.socket, docker.service ou podman.socket habilitados reprovam" {
  for u in docker.socket docker.service podman.socket; do
    mkdir -p "$RF/etc/systemd/system/sockets.target.wants"
    ln -s "/usr/lib/systemd/system/$u" "$RF/etc/systemd/system/sockets.target.wants/$u"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"$u"* ]]
    rm "$RF/etc/systemd/system/sockets.target.wants/$u"
  done
}

@test "T-DOCKER-07: sem o danos-docker, o helper ou a acao do polkit reprova" {
  for f in usr/bin/danos-docker usr/lib/danos/danos-docker-helper usr/share/polkit-1/actions/org.danos.docker.policy; do
    mv "$RF/$f" "$RF/$f.x"
    run aplicar
    [ "$status" -eq 1 ]
    mv "$RF/$f.x" "$RF/$f"
  done
}

@test "T-DOCKER-08: o polkit so pede senha (auth_admin) na sessao ativa; outra regra reprova" {
  sed -i 's|<allow_active>auth_admin</allow_active>|<allow_active>yes</allow_active>|' "$RF/usr/share/polkit-1/actions/org.danos.docker.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"auth_admin"* ]]
  cp "$POLICY" "$RF/usr/share/polkit-1/actions/"
  sed -i 's|<allow_any>no</allow_any>|<allow_any>auth_admin</allow_any>|' "$RF/usr/share/polkit-1/actions/org.danos.docker.policy"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"allow_any"* ]]
}

@test "T-DOCKER-09: um comando a mais no helper, ou sem o aviso no danos-docker, reprova" {
  sed -i 's|^  disable) cmd_disable ;;$|  disable) cmd_disable ;;\n  shell) sh ;;|' "$RF/usr/lib/danos/danos-docker-helper"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"comando alem de status"* ]]
  cp "$HELPER" "$RF/usr/lib/danos/danos-docker-helper"
  sed -i 's|privilegio de root|privilegio comum|' "$RF/usr/bin/danos-docker"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"aviso do grupo docker"* ]]
}

@test "T-DOCKER-10: a lista leva podman-docker e podman-compose e nao leva o Docker Engine" {
  grep -qx 'podman-docker' "$LISTA"
  grep -qx 'podman-compose' "$LISTA"
  if grep -Ev '^[[:space:]]*#' "$LISTA" | grep -Eqx 'docker\.io|docker-ce|docker-ce-cli|docker-compose-v2|docker-buildx|containerd\.io'; then false; fi
}

@test "T-DOCKER-11: status mostra o modo A de fabrica" {
  run helper status
  [ "$status" -eq 0 ]
  [ "$output" = "modo=podman" ]
}

@test "T-DOCKER-12: enable troca numa unica transacao, grava o daemon.json, poe o usuario no grupo e o disable desfaz" {
  run helper enable
  [ "$status" -eq 0 ]
  [[ "$output" == *"entrou no grupo docker"* ]]
  [ "$(grep -c . "$T/apt.log")" -eq 1 ]
  grep -q 'docker.io docker-compose-v2 docker-buildx podman-docker-$' "$T/apt.log"
  [ ! -e "$T/pkg/podman-docker" ]
  [ -e "$T/pkg/docker.io" ]
  grep -q '"ip": "127.0.0.1"' "$T/root/etc/docker/daemon.json"
  grep -q 'usermod -aG docker ana' "$T/acoes.log"
  run helper status
  [ "$output" = "modo=docker" ]

  run helper disable
  [ "$status" -eq 0 ]
  grep -q 'podman-docker docker.io- docker-compose-v2- docker-buildx-$' "$T/apt.log"
  [ -e "$T/pkg/podman-docker" ]
  [ ! -e "$T/pkg/docker.io" ]
  [ ! -e "$T/root/etc/docker/daemon.json" ]
  grep -q 'gpasswd -d ana docker' "$T/acoes.log"
  [ ! -e "$T/root/var/lib/danos/docker-modo" ]
  run helper status
  [ "$output" = "modo=podman" ]
}

@test "T-DOCKER-13: apt que falha deixa o modo A como estava e remove o daemon.json criado" {
  : > "$T/apt-falha"
  run helper enable
  [ "$status" -eq 1 ]
  [[ "$output" == *"continua como estava"* ]]
  [ -e "$T/pkg/podman-docker" ]
  [ ! -e "$T/root/etc/docker/daemon.json" ]
  [ ! -e "$T/acoes.log" ]
}

@test "T-DOCKER-14: daemon.json do usuario ganha so o ip, com as outras chaves, e o disable tira so o ip" {
  mkdir -p "$T/root/etc/docker"
  printf '{"debug": true, "log-driver": "journald", "dns": ["1.1.1.1"]}\n' > "$T/root/etc/docker/daemon.json"
  chmod 0600 "$T/root/etc/docker/daemon.json"
  run helper enable
  [ "$status" -eq 0 ]
  d="$T/root/etc/docker/daemon.json"
  [ "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d["ip"], d["debug"], d["log-driver"], d["dns"][0])' "$d")" = "127.0.0.1 True journald 1.1.1.1" ]
  # atomico: nenhum temporario ficou na pasta e o modo do arquivo foi mantido
  [ "$(ls -A "$T/root/etc/docker")" = "daemon.json" ]
  [ "$(stat -c %a "$d")" = "600" ]
  grep -q 'daemon_json=mesclado' "$T/root/var/lib/danos/docker-modo"
  run helper disable
  [ "$status" -eq 0 ]
  [ "$(python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(sorted(d))' "$d")" = "['debug', 'dns', 'log-driver']" ]
  [ "$(ls -A "$T/root/etc/docker")" = "daemon.json" ]
}

@test "T-DOCKER-24: daemon.json que ja define o ip nao e alterado, avisa, e o disable nao o apaga" {
  mkdir -p "$T/root/etc/docker"
  printf '{"ip": "0.0.0.0"}\n' > "$T/root/etc/docker/daemon.json"
  run helper enable
  [ "$status" -eq 0 ]
  [[ "$output" == *"AVISO"* ]]
  [ "$(cat "$T/root/etc/docker/daemon.json")" = '{"ip": "0.0.0.0"}' ]
  run helper disable
  [ "$status" -eq 0 ]
  [ "$(cat "$T/root/etc/docker/daemon.json")" = '{"ip": "0.0.0.0"}' ]
}

@test "T-DOCKER-25: daemon.json que nao e JSON valido recusa o enable antes do apt, sem alterar nada" {
  mkdir -p "$T/root/etc/docker"
  printf '{"debug": true,\n' > "$T/root/etc/docker/daemon.json"
  run helper enable
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao e um objeto JSON valido"* ]]
  [ ! -e "$T/apt.log" ]
  [ ! -e "$T/acoes.log" ]
  [ "$(cat "$T/root/etc/docker/daemon.json")" = '{"debug": true,' ]
  printf '[1, 2]\n' > "$T/root/etc/docker/daemon.json"
  run helper enable
  [ "$status" -eq 1 ]
  [ ! -e "$T/apt.log" ]
}

@test "T-DOCKER-26: apt que falha desfaz o ip acrescentado ao daemon.json do usuario" {
  mkdir -p "$T/root/etc/docker"
  printf '{"debug": true}\n' > "$T/root/etc/docker/daemon.json"
  : > "$T/apt-falha"
  run helper enable
  [ "$status" -eq 1 ]
  [ "$(python3 -c 'import json,sys; print(sorted(json.load(open(sys.argv[1]))))' "$T/root/etc/docker/daemon.json")" = "['debug']" ]
  [ -e "$T/pkg/podman-docker" ]
}

@test "T-DOCKER-27: o link /run/docker.sock do podman-docker sai e o docker.socket e reiniciado no enable" {
  mkdir -p "$T/root/run"
  ln -s /run/podman/podman.sock "$T/root/run/docker.sock"
  run helper enable
  [ "$status" -eq 0 ]
  [ ! -e "$T/root/run/docker.sock" ]
  [ ! -L "$T/root/run/docker.sock" ]
  grep -q 'systemctl restart docker.socket' "$T/acoes.log"
}

@test "T-DOCKER-28: o danos-docker avisa do DOCKER_HOST que apontaria o docker para o Podman" {
  printf '#!/bin/sh\n' > "$T/pkexec"
  chmod 0755 "$T/pkexec"
  run env DOCKER_HOST=unix:///run/user/1000/podman/podman.sock DANOS_DOCKER_PKEXEC="$T/pkexec" DANOS_DOCKER_HELPER=/h sh "$FRENTE" enable --sim
  [ "$status" -eq 0 ]
  [[ "$output" == *"DOCKER_HOST esta definida"* ]]
  run env -u DOCKER_HOST DANOS_DOCKER_PKEXEC="$T/pkexec" DANOS_DOCKER_HELPER=/h sh "$FRENTE" enable --sim
  [[ "$output" != *"DOCKER_HOST esta definida"* ]]
}

@test "T-DOCKER-29: o hook reprova um helper sem PKEXEC_UID, sem PATH fixo ou sem limpar o ambiente" {
  sed -i 's|PKEXEC_UID|OUTRO_UID|g' "$RF/usr/lib/danos/danos-docker-helper"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"PKEXEC_UID"* ]]
  cp "$HELPER" "$RF/usr/lib/danos/danos-docker-helper"
  sed -i 's|^PATH=/usr/sbin:/usr/bin:/sbin:/bin$|PATH=$PATH|' "$RF/usr/lib/danos/danos-docker-helper"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"PATH"* ]]
  cp "$HELPER" "$RF/usr/lib/danos/danos-docker-helper"
  sed -i 's|^unset ENV BASH_ENV CDPATH.*$|true|' "$RF/usr/lib/danos/danos-docker-helper"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"BASH_ENV"* ]]
}
@test "T-DOCKER-15: usuario que ja estava no grupo docker nao e removido dele no disable" {
  echo "ana docker" > "$T/grupos"
  run helper enable
  [ "$status" -eq 0 ]
  [[ "$output" == *"ja estava no grupo docker"* ]]
  run helper disable
  [ "$status" -eq 0 ]
  [ ! -e "$T/acoes.log" ]
}

@test "T-DOCKER-16: o Docker oficial (docker-ce) ou um estado misto recusam sem alterar" {
  : > "$T/pkg/docker-ce"
  run helper enable
  [ "$status" -eq 1 ]
  [[ "$output" == *"docker-ce"* ]]
  [ ! -e "$T/apt.log" ]
  rm "$T/pkg/docker-ce"
  : > "$T/pkg/docker.io"
  run helper status
  [ "$output" = "modo=indefinido" ]
  : > "$T/pkg/podman-docker"
  run helper enable
  [ "$status" -eq 1 ]
  [ ! -e "$T/apt.log" ]
}

@test "T-DOCKER-17: o helper so aceita status, enable e disable" {
  for a in "" shell "status extra" ligar; do
    run sh "$HELPER" $a
    [ "$status" -eq 2 ]
  done
}

@test "T-DOCKER-18: sem usuario do pkexec o helper recusa, e root (uid 0) tambem" {
  run env DANOS_DOCKER_UID=0 sh "$HELPER" enable
  [ "$status" -eq 1 ]
  [[ "$output" == *"usuario comum"* ]]
  run env DANOS_DOCKER_UID=abc sh "$HELPER" enable
  [ "$status" -eq 1 ]
  [ ! -e "$T/apt.log" ]
}

@test "T-DOCKER-19: sem o ambiente de teste e sem root o helper recusa enable e disable" {
  run env -u DANOS_DOCKER_TESTE sh "$HELPER" enable
  [ "$status" -eq 1 ]
  [[ "$output" == *"administrador"* ]]
  run env -u DANOS_DOCKER_TESTE sh "$HELPER" disable
  [ "$status" -eq 1 ]
}

@test "T-DOCKER-20: o danos-docker mostra o aviso do grupo docker antes de pedir a senha e cancela sem confirmacao" {
  printf '#!/bin/sh\necho CHAMOU > "%s/pkexec.log"\n' "$T" > "$T/pkexec"
  chmod 0755 "$T/pkexec"
  run env DANOS_DOCKER_PKEXEC="$T/pkexec" sh "$FRENTE" enable < /dev/null
  # sem terminal: recusa e nao chama o pkexec
  [ "$status" -eq 1 ]
  [[ "$output" == *"privilegio de root"* ]]
  [[ "$output" == *"0.0.0.0:8080:80"* ]]
  [ ! -e "$T/pkexec.log" ]
}

@test "T-DOCKER-21: com --sim o danos-docker chama o pkexec com o helper; enable e disable, nada mais" {
  printf '#!/bin/sh\necho "$*" > "%s/pkexec.log"\n' "$T" > "$T/pkexec"
  chmod 0755 "$T/pkexec"
  run env DANOS_DOCKER_PKEXEC="$T/pkexec" DANOS_DOCKER_HELPER=/h sh "$FRENTE" enable --sim
  [ "$status" -eq 0 ]
  [ "$(cat "$T/pkexec.log")" = "/h enable" ]
  run env DANOS_DOCKER_PKEXEC="$T/pkexec" DANOS_DOCKER_HELPER=/h sh "$FRENTE" disable --sim
  [ "$(cat "$T/pkexec.log")" = "/h disable" ]
  for a in "" "enable --x" "status --sim" "shell" "disable --sim extra"; do
    run env DANOS_DOCKER_PKEXEC="$T/pkexec" sh "$FRENTE" $a
    [ "$status" -eq 2 ]
  done
}

@test "T-DOCKER-22: a sonda e o boot-test exigem docker=ok e compose=ok" {
  P="$INC/usr/lib/danos/danos-boot-containers-probe"
  grep -q 'docker run --rm --network none --rootfs' "$P"
  grep -q 'docker compose version' "$P"
  grep -q 'compose_up=' "$P"
  grep -q 'construir=ok docker=ok compose=ok' "$RAIZ/scripts/boot-test.sh"
  grep -q 'containers-sem-docker' "$RAIZ/scripts/boot-test.sh"
  # a sonda nao baixa imagem
  if grep -Ev '^[[:space:]]*#' "$P" | grep -Eq 'docker (pull|create)'; then false; fi
}

@test "T-DOCKER-23: o hook roda na faixa 0340 a 0349" {
  [ -f "$HOOK" ]
  n="$(basename "$HOOK" | cut -c1-4)"
  [ "$n" -ge 340 ] && [ "$n" -le 349 ]
}
