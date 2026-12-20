#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# danos-auto-seguranca (#26, RF35): liga, desliga e mostra a opcao "atualizacoes de seguranca automaticas", desligada de
# fabrica. Roda sobre um diretorio de mentira (DANOS_APT_CONF_DIR), sem root, com os arquivos REAIS do repositorio.

RAIZ="$BATS_TEST_DIRNAME/../.."
PROG="$RAIZ/iso/config/includes.chroot/usr/bin/danos-auto-seguranca"
INC="$RAIZ/iso/config/includes.chroot"

setup() {
  D="$BATS_TEST_TMPDIR/apt.conf.d"
  mkdir -p "$D"
  cp "$INC/etc/apt/apt.conf.d/21danos-atualizacoes" "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" "$D/"
  export DANOS_APT_CONF_DIR="$D"
}

@test "T-SYS-03-opcao-a: de fabrica a seguranca automatica esta desligada" {
  run sh "$PROG" estado
  [ "$status" -eq 0 ]
  [ "$output" = desligado ]
}

@test "T-SYS-03-opcao-b: ligar muda so a linha da opcao e estado diz ligado" {
  cp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
  run sh "$PROG" ligar
  [ "$status" -eq 0 ]
  [[ "$output" == *"ligadas"* ]]
  run sh "$PROG" estado
  [ "$output" = ligado ]
  grep -q '^APT::Periodic::Unattended-Upgrade "1";$' "$D/21danos-atualizacoes"
  # a verificacao diaria e os comentarios ficam
  grep -q '^APT::Periodic::Update-Package-Lists "1";$' "$D/21danos-atualizacoes"
  [ "$(diff "$BATS_TEST_TMPDIR/antes" "$D/21danos-atualizacoes" | grep -c '^[<>]')" -eq 2 ]
}

@test "T-SYS-03-opcao-c: desligar volta ao estado de fabrica; repetir da o mesmo resultado" {
  sh "$PROG" ligar
  run sh "$PROG" desligar
  [ "$status" -eq 0 ]
  run sh "$PROG" desligar
  [ "$status" -eq 0 ]
  cmp "$D/21danos-atualizacoes" "$INC/etc/apt/apt.conf.d/21danos-atualizacoes"
}

@test "T-SYS-03-opcao-d: nao deixa arquivo temporario e o arquivo fica 0644" {
  sh "$PROG" ligar
  [ "$(ls -A "$D" | wc -l)" -eq 2 ]
  [ "$(stat -c %a "$D/21danos-atualizacoes")" = 644 ]
}

@test "T-SYS-03-opcao-e: ligar sem a lista de origens do DanOS recusa e nada muda (so seguranca)" {
  rm "$D/52danos-unattended-upgrades"
  cp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  [[ "$output" == *"52danos-unattended-upgrades"* ]]
  cmp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
}

@test "T-SYS-03-opcao-f: ligar com a lista de origens alterada (sem #clear ou com reinicio) recusa" {
  sed -i '/^#clear Unattended-Upgrade::Allowed-Origins;$/d' "$D/52danos-unattended-upgrades"
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  cp "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" "$D/"
  sed -i 's/Automatic-Reboot "false"/Automatic-Reboot "true"/' "$D/52danos-unattended-upgrades"
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  [ "$(sh "$PROG" estado)" = desligado ]
}

@test "T-SYS-03-opcao-g: desligar funciona mesmo sem a lista de origens" {
  sh "$PROG" ligar
  rm "$D/52danos-unattended-upgrades"
  run sh "$PROG" desligar
  [ "$status" -eq 0 ]
  [ "$(sh "$PROG" estado)" = desligado ]
}

@test "T-SYS-03-opcao-h: arquivo de estado ausente ou com valor estranho da erro e nao inventa estado" {
  rm "$D/21danos-atualizacoes"
  run sh "$PROG" estado
  [ "$status" -eq 1 ]
  [[ "$output" == *"21danos-atualizacoes"* ]]
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  printf 'APT::Periodic::Unattended-Upgrade "talvez";\n' > "$D/21danos-atualizacoes"
  run sh "$PROG" estado
  [ "$status" -eq 1 ]
  [[ "$output" == *"desconhecido"* ]]
}

@test "T-SYS-03-opcao-i: argumento invalido ou ausente mostra o uso e sai com 2, sem mexer no arquivo" {
  cp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
  run sh "$PROG"
  [ "$status" -eq 2 ]
  [[ "$output" == *"uso:"* ]]
  run sh "$PROG" ligar-tudo
  [ "$status" -eq 2 ]
  run sh "$PROG" ligar extra
  [ "$status" -eq 2 ]
  cmp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
}

@test "T-SYS-03-opcao-j: a acao do polkit aponta para o programa e pede senha de administrador" {
  p="$INC/usr/share/polkit-1/actions/org.danos.autoseguranca.policy"
  grep -q '<action id="org.danos.autoseguranca.alterar">' "$p"
  grep -q 'key="org.freedesktop.policykit.exec.path">/usr/bin/danos-auto-seguranca<' "$p"
  # Senha de administrador so na sessao ativa e local, como a acao da Privacidade (R24-1): um mecanismo so (pkexec + exec.path)
  grep -q '<allow_any>no</allow_any>' "$p"
  grep -q '<allow_inactive>no</allow_inactive>' "$p"
  grep -q '<allow_active>auth_admin_keep</allow_active>' "$p"
  if grep -q 'yes</allow' "$p"; then false; fi
}

@test "T-SYS-03-opcao-l: segunda origem (-updates, ESM) ou instalar ao desligar na lista de origens recusa ligar" {
  cp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
  sed -i 's/^\(.*-security";\)$/\1\n\t"Ubuntu:${distro_codename}-updates";/' "$D/52danos-unattended-upgrades"
  [ "$(grep -c -- '-updates";' "$D/52danos-unattended-upgrades")" -eq 1 ]
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  cp "$INC/etc/apt/apt.conf.d/52danos-unattended-upgrades" "$D/"
  sed -i 's/InstallOnShutdown "false"/InstallOnShutdown "true"/' "$D/52danos-unattended-upgrades"
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  cmp "$D/21danos-atualizacoes" "$BATS_TEST_TMPDIR/antes"
}

@test "T-SYS-03-opcao-m: como administrador, DANOS_APT_CONF_DIR e recusado (nada e gravado fora do /etc)" {
  # Em usuario comum a variavel vale (as outras provas rodam assim); como root o programa recusa. So da para provar como root.
  [ "$(id -u)" -eq 0 ] || skip "so como administrador"
  run sh "$PROG" ligar
  [ "$status" -eq 1 ]
  [[ "$output" == *"DANOS_APT_CONF_DIR"* ]]
}

@test "T-SYS-03-opcao-n: ambiente do chamador nao vale (PATH, BASH_ENV, ENV, IFS, CDPATH, LC_ALL): nada do usuario e executado" {
  mkdir "$BATS_TEST_TMPDIR/falso"
  for p in sed grep tail mktemp chmod mv rm cat id; do
    printf '#!/bin/sh\ntouch "%s/usado-%s"\nexit 1\n' "$BATS_TEST_TMPDIR" "$p" > "$BATS_TEST_TMPDIR/falso/$p"
    chmod +x "$BATS_TEST_TMPDIR/falso/$p"
  done
  printf 'touch "%s/usado-env"\n' "$BATS_TEST_TMPDIR" > "$BATS_TEST_TMPDIR/env.sh"
  hostil() { env PATH="$BATS_TEST_TMPDIR/falso:$PATH" BASH_ENV="$BATS_TEST_TMPDIR/env.sh" ENV="$BATS_TEST_TMPDIR/env.sh" IFS=x CDPATH="$BATS_TEST_TMPDIR" LC_ALL=xx_XX sh "$PROG" "$@"; }
  run hostil ligar
  [ "$status" -eq 0 ]
  [[ "$output" == *"ligadas"* ]]
  run hostil estado
  [ "$output" = ligado ]
  [ -z "$(ls "$BATS_TEST_TMPDIR" | awk '/^usado-/')" ]
}

@test "T-SYS-03-opcao-k: o programa nao usa rede, systemctl, reboot nem apt" {
  if grep -Ev '^[[:space:]]*#' "$PROG" | grep -Eq '\b(curl|wget|systemctl|reboot|shutdown|apt-get|dpkg)\b'; then false; fi
}
