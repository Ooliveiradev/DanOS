#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Servico de segredos da sessao (#60): ativador D-Bus do org.freedesktop.secrets, /etc/xdg/kwalletrc, hook 0240-segredos e
# sonda do boot-test. Roda sobre um rootfs de mentira, sem root e sem D-Bus. A prova com o ksecretd real fica no workflow
# secrets-plasma.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0240-segredos.hook.chroot"
SONDA="$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-secrets-probe"
ATIVADOR="$RAIZ/iso/config/includes.chroot/usr/share/dbus-1/services/org.freedesktop.secrets.service"
KWALLETRC="$RAIZ/iso/config/includes.chroot/etc/xdg/kwalletrc"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/share/dbus-1/services" "$RF/usr/bin" "$RF/etc/xdg" "$BATS_TEST_TMPDIR/bin"
  cp "$ATIVADOR" "$RF/usr/share/dbus-1/services/"
  cp "$KWALLETRC" "$RF/etc/xdg/kwalletrc"
  printf '#!/bin/sh\n' > "$RF/usr/bin/ksecretd"
  chmod +x "$RF/usr/bin/ksecretd"
}

aplicar() { DANOS_SEGREDOS_ROOT="$RF" sh "$HOOK"; }

@test "T-SEG-01: o ativador da ISO declara o nome e executa o ksecretd" {
  grep -qx '\[D-BUS Service\]' "$ATIVADOR"
  grep -qx 'Name=org.freedesktop.secrets' "$ATIVADOR"
  grep -qx 'Exec=/usr/bin/ksecretd' "$ATIVADOR"
}

@test "T-SEG-02: hook passa com o ativador, o ksecretd e o kwalletrc da ISO" {
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-SEG-03: sem o ativador a build reprova e diz o motivo" {
  rm "$RF/usr/share/dbus-1/services/org.freedesktop.secrets.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"org.freedesktop.secrets"* ]]
}

@test "T-SEG-04: ativador com outro nome reprova" {
  sed -i 's/^Name=.*/Name=org.kde.secretservicecompat/' "$RF/usr/share/dbus-1/services/org.freedesktop.secrets.service"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-SEG-05: Exec que nao e o ksecretd reprova" {
  sed -i 's|^Exec=.*|Exec=/usr/bin/kwalletd6|' "$RF/usr/share/dbus-1/services/org.freedesktop.secrets.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"ksecretd"* ]]
}

@test "T-SEG-06: sem o binario ksecretd reprova (pacote kwallet6)" {
  rm "$RF/usr/bin/ksecretd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kwallet6"* ]]
}

@test "T-SEG-07: outro ativador com o mesmo nome reprova" {
  cp "$ATIVADOR" "$RF/usr/share/dbus-1/services/org.gnome.keyring.service"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"mesmo nome"* ]]
}

@test "T-SEG-08: /etc/xdg/kwalletrc com apiEnabled=false reprova" {
  printf '[Wallet]\nEnabled=true\n[KSecretD]\nEnabled=true\n[org.freedesktop.secrets]\napiEnabled=false\n' > "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"apiEnabled=false"* ]]
}

@test "T-SEG-09: kwalletrc com Enabled=false no skel reprova" {
  mkdir -p "$RF/etc/skel/.config"
  printf '[Wallet]\nEnabled = false\n' > "$RF/etc/skel/.config/kwalletrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"desliga"* ]]
}

@test "T-SEG-10: kwalletrc com espacos em volta do = e outras chaves passa" {
  printf '[Wallet]\nClose When Idle=false\nEnabled = true\n\n[KSecretD]\nEnabled=true\n' > "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-SEG-11: o kwallet6 (ksecretd) esta na lista de pacotes da ISO" {
  grep -Eq '^kwallet6[[:space:]]*(#.*)?$' "$RAIZ/iso/config/package-lists/dev.list.chroot"
}

@test "T-SEG-19: o kwalletrc da ISO liga a carteira, o ksecretd e a API" {
  grep -qx '\[Wallet\]' "$KWALLETRC"
  grep -qx '\[KSecretD\]' "$KWALLETRC"
  [ "$(grep -cx 'Enabled=true' "$KWALLETRC")" -eq 2 ]
  grep -qx 'apiEnabled=true' "$KWALLETRC"
}

@test "T-SEG-20: sem /etc/xdg/kwalletrc reprova e cita o kubuntu-default-settings" {
  rm "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kubuntu-default-settings"* ]]
}

@test "T-SEG-21: /etc/xdg/kwalletrc sem [Wallet] Enabled=true reprova (valeria o Enabled=false do Kubuntu)" {
  printf '[KSecretD]\nEnabled=true\n' > "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"[Wallet] Enabled=true"* ]]
}

@test "T-SEG-22: /etc/xdg/kwalletrc sem [KSecretD] Enabled=true reprova" {
  printf '[Wallet]\nEnabled=true\n' > "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"[KSecretD] Enabled=true"* ]]
}

@test "T-SEG-23: Enabled=false em outro grupo nao confunde a leitura do [Wallet]" {
  printf '[Wallet]\nEnabled=true\n[KSecretD]\nEnabled=true\n[Auto Allow]\nEnabled=false\n' > "$RF/etc/xdg/kwalletrc"
  run aplicar
  [ "$status" -eq 0 ]
}

# --- sonda do boot-test -------------------------------------------------------------------------------------

# getent, runuser, timeout e busctl de mentira; o barramento da sessao e um arquivo comum e o teste -S vira -e via uid inexistente.
# O busctl responde ao "list" com a lista de DANOS_FALSO_LISTA e ao "call" com o status de DANOS_FALSO_CALL.
sonda() {
  B="$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\necho "live:x:1000:1000"\n' > "$B/getent"
  printf '#!/bin/sh\nwhile [ "$1" != -- ]; do shift; done\nshift\nexec "$@"\n' > "$B/runuser"
  printf '#!/bin/sh\nshift\nexec "$@"\n' > "$B/timeout"
  cat > "$B/busctl" << 'EOF'
#!/bin/sh
for a in "$@"; do
  case "$a" in
    list) printf '%s\n' "$DANOS_FALSO_LISTA"; exit 0 ;;
    call) exit "${DANOS_FALSO_CALL:-0}" ;;
  esac
done
exit 1
EOF
  chmod +x "$B/getent" "$B/runuser" "$B/timeout" "$B/busctl"
  PATH="$B:$PATH" DANOS_SEGREDOS_DIAG=0 DANOS_SEGREDOS_SERVICO="$RF/usr/share/dbus-1/services/org.freedesktop.secrets.service" \
    DANOS_SEGREDOS_UID="$(id -u)" DANOS_SEGREDOS_BUS="$BATS_TEST_TMPDIR/bus" sh "$SONDA"
}

@test "T-SEG-12: sonda com tudo no lugar escreve servico=ok ativavel=ok sessao=ok" {
  : > "$BATS_TEST_TMPDIR/bus"
  DANOS_FALSO_LISTA="org.freedesktop.secrets activatable - -" run sonda
  [ "$status" -eq 0 ]
  [ "$output" = "DANOS-SEGREDOS servico=ok ativavel=ok sessao=ok" ]
}

@test "T-SEG-13: sem o ativador a sonda escreve servico=ausente" {
  : > "$BATS_TEST_TMPDIR/bus"
  rm "$RF/usr/share/dbus-1/services/org.freedesktop.secrets.service"
  DANOS_FALSO_LISTA="org.freedesktop.secrets activatable - -" run sonda
  [[ "$output" == "DANOS-SEGREDOS servico=ausente "* ]]
}

@test "T-SEG-14: nome fora dos ativaveis escreve ativavel=nao" {
  : > "$BATS_TEST_TMPDIR/bus"
  DANOS_FALSO_LISTA="org.kde.kwalletd6 activatable - -" run sonda
  [[ "$output" == *"ativavel=nao"* ]]
}

@test "T-SEG-15: OpenSession que falha escreve sessao=falha (por ultimo) sem diagnostico nos testes" {
  : > "$BATS_TEST_TMPDIR/bus"
  DANOS_FALSO_CALL=1 DANOS_FALSO_LISTA="org.freedesktop.secrets activatable - -" run sonda
  [ "${lines[-1]}" = "DANOS-SEGREDOS servico=ok ativavel=ok sessao=falha" ]
  [[ "$output" != *"DANOS-SEGREDOS-DIAG"* ]]
}

@test "T-SEG-16: sem barramento da sessao a sonda responde n/d" {
  DANOS_FALSO_LISTA="" run sonda
  [ "$output" = "DANOS-SEGREDOS servico=ok ativavel=n/d sessao=n/d" ]
}

@test "T-SEG-17: a sonda do boot chama a sonda dos segredos e o boot-test reprova pelos tres casos" {
  grep -q 'sh /usr/lib/danos/danos-secrets-probe' "$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  grep -q 'segredos-sem-sonda' "$RAIZ/scripts/boot-test.sh"
  grep -q 'segredos-sem-servico' "$RAIZ/scripts/boot-test.sh"
  grep -q 'segredos-sem-sessao' "$RAIZ/scripts/boot-test.sh"
  grep -q 'servico=ok ativavel=ok sessao=ok' "$RAIZ/scripts/boot-test.sh"
}

@test "T-SEG-18: o ambiente do Plasma usa o ksshaskpass, que fala com o org.freedesktop.secrets" {
  grep -q 'SSH_ASKPASS' "$RAIZ/iso/config/includes.chroot/etc/xdg/plasma-workspace/env/50-danos-ssh-agent.sh"
  grep -qx ksshaskpass "$RAIZ/iso/config/package-lists/dev.list.chroot"
}
