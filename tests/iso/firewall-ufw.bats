#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0175-firewall-ufw (F2, #63): o firewall nasce ligado, entrada negada, saida liberada. Roda sobre um rootfs
# de mentira, sem root. Reprova a build (e este teste) se o firewall nao nascer ligado.

HOOK="$BATS_TEST_DIRNAME/../../iso/config/hooks/normal/0175-firewall-ufw.hook.chroot"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/ufw" "$RF/etc/default"
  # ufw.conf e /etc/default/ufw como o pacote 0.36.2 os entrega: desligado.
  printf '# comentario\nENABLED=no\nLOGLEVEL=low\n' > "$RF/etc/ufw/ufw.conf"
  cat > "$RF/etc/default/ufw" << 'EOF'
# IPV6=yes
IPV6=no
DEFAULT_INPUT_POLICY="ACCEPT"
DEFAULT_OUTPUT_POLICY="DROP"
DEFAULT_FORWARD_POLICY="ACCEPT"
DEFAULT_APPLICATION_POLICY="SKIP"
MANAGE_BUILTINS=yes
EOF
  cat > "$RF/etc/ufw/before.rules" << 'EOF'
*filter
:ufw-before-input - [0:0]
-A ufw-before-input -i lo -j ACCEPT
-A ufw-before-output -o lo -j ACCEPT
-A ufw-before-input -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
-A ufw-before-input -p udp --sport 67 --dport 68 -j ACCEPT
-A ufw-before-input -p udp -d 224.0.0.251 --dport 5353 -j ACCEPT
COMMIT
EOF
  cat > "$RF/etc/ufw/before6.rules" << 'EOF'
*filter
-A ufw6-before-input -i lo -j ACCEPT
-A ufw6-before-input -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
-A ufw6-before-input -p udp -s fe80::/10 --sport 547 -d fe80::/10 --dport 546 -j ACCEPT
COMMIT
EOF
  printf '*filter\n:ufw-user-input - [0:0]\nCOMMIT\n' > "$RF/etc/ufw/user.rules"
}

aplicar() { DANOS_UFW_ROOT="$RF" sh "$HOOK"; }

@test "T-UFW-01: liga o ufw: ENABLED=yes e servico habilitado" {
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'ENABLED=yes' "$RF/etc/ufw/ufw.conf"
  [ -L "$RF/etc/systemd/system/multi-user.target.wants/ufw.service" ]
}

@test "T-UFW-02: politica: entrada DROP, saida ACCEPT, encaminhamento DROP, IPv6 ligado" {
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'DEFAULT_INPUT_POLICY="DROP"' "$RF/etc/default/ufw"
  grep -qx 'DEFAULT_OUTPUT_POLICY="ACCEPT"' "$RF/etc/default/ufw"
  grep -qx 'DEFAULT_FORWARD_POLICY="DROP"' "$RF/etc/default/ufw"
  grep -qx 'IPV6=yes' "$RF/etc/default/ufw"
  grep -qx 'MANAGE_BUILTINS=no' "$RF/etc/default/ufw"
  # a linha comentada nao e tocada e nao ha chave duplicada
  [ "$(grep -c '^IPV6=' "$RF/etc/default/ufw")" -eq 1 ]
}

@test "T-UFW-03: e idempotente" {
  run aplicar
  [ "$status" -eq 0 ]
  cp "$RF/etc/default/ufw" "$BATS_TEST_TMPDIR/antes"
  run aplicar
  [ "$status" -eq 0 ]
  cmp "$RF/etc/default/ufw" "$BATS_TEST_TMPDIR/antes"
}

@test "T-UFW-04: chave ausente e acrescentada" {
  printf '# vazio\n' > "$RF/etc/ufw/ufw.conf"
  run aplicar
  [ "$status" -eq 0 ]
  grep -qx 'ENABLED=yes' "$RF/etc/ufw/ufw.conf"
}

@test "T-UFW-05: nao mexe nas regras do before.rules (mDNS multicast fica como o ufw traz)" {
  cp "$RF/etc/ufw/before.rules" "$BATS_TEST_TMPDIR/before.antes"
  run aplicar
  [ "$status" -eq 0 ]
  cmp "$RF/etc/ufw/before.rules" "$BATS_TEST_TMPDIR/before.antes"
}

@test "T-UFW-06: sem aceitar o trafego local (lo) reprova" {
  sed -i '/-i lo -j ACCEPT/d' "$RF/etc/ufw/before.rules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"trafego local"* ]]
}

@test "T-UFW-07: sem o DHCP reprova" {
  sed -i '/--sport 67/d' "$RF/etc/ufw/before.rules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"DHCP"* ]]
}

@test "T-UFW-08: sem o DHCPv6 reprova" {
  sed -i '/--dport 546/d' "$RF/etc/ufw/before6.rules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"DHCPv6"* ]]
}

@test "T-UFW-09: regra comentada nao conta" {
  sed -i 's/^-A ufw-before-input -m conntrack.*/# &/' "$RF/etc/ufw/before.rules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"respostas"* ]]
}

@test "T-UFW-10: porta aberta de fabrica no user.rules reprova" {
  printf '*filter\n-A ufw-user-input -p tcp --dport 22 -j ACCEPT\nCOMMIT\n' > "$RF/etc/ufw/user.rules"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"abre porta de entrada"* ]]
}

@test "T-UFW-11: sem o ufw instalado reprova" {
  rm "$RF/etc/ufw/ufw.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"ufw.conf"* ]]
}

@test "T-UFW-12: a ISO declara ufw e plasma-firewall e a build roda o hook" {
  grep -qx 'ufw' "$BATS_TEST_DIRNAME/../../iso/config/package-lists/desktop.list.chroot"
  grep -qx 'plasma-firewall' "$BATS_TEST_DIRNAME/../../iso/config/package-lists/desktop.list.chroot"
  [ -f "$HOOK" ]
}

# Roda so o trecho do firewall da sonda (de `ufwstatus=` ate o echo DANOS-FIREWALL) com ufw, ss e systemctl falsos.
sonda_firewall() {
  local sonda="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  sed -n '/^ufwstatus=/,/^echo "DANOS-FIREWALL/p' "$sonda" > "$BATS_TEST_TMPDIR/trecho.sh"
  [ -s "$BATS_TEST_TMPDIR/trecho.sh" ]
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\nprintf "Status: active\\nLogging: on (low)\\nDefault: deny (incoming), allow (outgoing), disabled (routed)\\n"\n' > "$BATS_TEST_TMPDIR/bin/ufw"
  printf '#!/bin/sh\necho enabled\n' > "$BATS_TEST_TMPDIR/bin/systemctl"
  chmod +x "$BATS_TEST_TMPDIR/bin/ufw" "$BATS_TEST_TMPDIR/bin/systemctl"
}

@test "T-UFW-13: a sonda lista so o que escuta fora de localhost" {
  sonda_firewall
  cat > "$BATS_TEST_TMPDIR/bin/ss" << 'EOF'
#!/bin/sh
cat << 'SAIDA'
udp UNCONN 0 0 0.0.0.0:5353 0.0.0.0:*
udp UNCONN 0 0 127.0.0.53%lo:53 0.0.0.0:*
tcp LISTEN 0 128 0.0.0.0:22 0.0.0.0:*
tcp LISTEN 0 5 [::1]:631 [::]:*
SAIDA
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/ss"
  run env PATH="$BATS_TEST_TMPDIR/bin:$PATH" sh "$BATS_TEST_TMPDIR/trecho.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "DANOS-FIREWALL ufw=ativo entrada=deny saida=allow servico=enabled escutando=udp:0.0.0.0:5353,tcp:0.0.0.0:22" ]
}

@test "T-UFW-14: sem o ss a sonda escreve ss-ausente, nunca nenhuma" {
  sonda_firewall
  for c in sh sed awk grep head tr cat; do ln -sf "$(command -v $c)" "$BATS_TEST_TMPDIR/bin/$c"; done
  run env PATH="$BATS_TEST_TMPDIR/bin" sh "$BATS_TEST_TMPDIR/trecho.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"escutando=ss-ausente" ]]
}

@test "T-UFW-15: a sonda do boot-test confere o firewall e o boot-test reprova se nao estiver ativo" {
  grep -q 'DANOS-FIREWALL' "$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  grep -q 'firewall-desligado' "$BATS_TEST_DIRNAME/../../scripts/boot-test.sh"
  grep -q 'porta-aberta' "$BATS_TEST_DIRNAME/../../scripts/boot-test.sh"
  grep -q 'firewall-sem-sonda' "$BATS_TEST_DIRNAME/../../scripts/boot-test.sh"
}
