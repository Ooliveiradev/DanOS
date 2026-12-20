#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0230-rede-audio-bluetooth, sonda danos-boot-rede-audio-probe e bloco rede-audio-bluetooth do boot-test (#24, RF30, RF34):
# rede, audio e Bluetooth ligados por padrao. O hook e a sonda rodam sobre um rootfs de mentira, com comandos falsos, sem root.
# O teste T-RAB-01 confere os arquivos REAIS do repositorio: reprova o CI se sair da ISO.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0230-rede-audio-bluetooth.hook.chroot"
SONDA="$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-boot-rede-audio-probe"
UNIT="$RAIZ/iso/config/includes.chroot/usr/lib/systemd/system/danos-boot-rede-audio-probe.service"
LISTA="$RAIZ/iso/config/package-lists/desktop.list.chroot"
BOOT="$RAIZ/scripts/boot-test.sh"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN" "$RF/usr/sbin" "$RF/usr/bin" "$RF/usr/lib/systemd/system" "$RF/usr/lib/systemd/user" \
    "$RF/usr/lib/NetworkManager/VPN" "$RF/usr/libexec/bluetooth" "$RF/etc/bluetooth" \
    "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets"
  # Os applets do Plasma 6 sao plugins .so (conferido no Contents do resolute: plasma-nm, plasma-pa e bluedevil).
  for a in networkmanagement volume bluetooth; do : > "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.$a.so"; done
  for x in usr/sbin/NetworkManager usr/bin/pipewire usr/bin/pipewire-pulse usr/bin/wireplumber usr/libexec/bluetooth/bluetoothd; do
    printf '#!/bin/sh\n' > "$RF/$x"; chmod 0755 "$RF/$x"
  done
  for u in usr/lib/systemd/system/NetworkManager.service usr/lib/systemd/system/bluetooth.service \
           usr/lib/systemd/user/pipewire.socket usr/lib/systemd/user/pipewire-pulse.socket usr/lib/systemd/user/wireplumber.service; do
    : > "$RF/$u"
  done
  for v in openvpn vpnc openconnect; do : > "$RF/usr/lib/NetworkManager/VPN/nm-$v-service.name"; done
  # main.conf como o do bluez 5.85: AutoEnable comentado (vale o padrao, true).
  printf '[Policy]\n#AutoEnable=true\n' > "$RF/etc/bluetooth/main.conf"
  # systemctl falso: registra a chamada e responde is-enabled e is-active.
  cat > "$BIN/systemctl" << 'EOF'
#!/bin/sh
echo "$*" >> "$SCTL_LOG"
case "$*" in
  *is-enabled*) echo "${SCTL_ENABLED:-enabled}" ;;
  *is-active*) echo "${SCTL_ACTIVE:-active}" ;;
esac
EOF
  chmod +x "$BIN/systemctl"
  export SCTL_LOG="$BATS_TEST_TMPDIR/systemctl.log"
  : > "$SCTL_LOG"
}

aplicar() { PATH="$BIN:$PATH" DANOS_REDE_ROOT="$RF" sh "$HOOK"; }

@test "T-RAB-01: a ISO declara os pacotes e a build roda o hook e a sonda" {
  for p in network-manager plasma-nm network-manager-vpnc network-manager-openvpn network-manager-openconnect \
           pipewire pipewire-pulse pipewire-audio wireplumber plasma-pa bluez bluedevil; do
    grep -qx "$p" "$LISTA"
  done
  [ -f "$HOOK" ]
  [ -f "$SONDA" ]
  [ -f "$UNIT" ]
}

@test "T-RAB-02: o hook passa e habilita os servicos de sistema e de usuario" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"AutoEnable=padrao true"* ]]
  grep -q -- "--root=$RF enable NetworkManager.service bluetooth.service danos-boot-rede-audio-probe.service" "$SCTL_LOG"
  grep -q -- "--root=$RF --global enable pipewire.socket pipewire-pulse.socket wireplumber.service" "$SCTL_LOG"
}

@test "T-RAB-03: sem o plugin de VPN (vpnc) reprova com o pacote" {
  rm "$RF/usr/lib/NetworkManager/VPN/nm-vpnc-service.name"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"network-manager-vpnc"* ]]
}

@test "T-RAB-04: sem o NetworkManager reprova" {
  rm "$RF/usr/sbin/NetworkManager"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"network-manager"* ]]
}

@test "T-RAB-05: sem o applet de rede reprova" {
  rm "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.networkmanagement.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"plasma-nm"* ]]
}

@test "T-RAB-06: sem o wireplumber reprova" {
  rm "$RF/usr/bin/wireplumber"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"wireplumber"* ]]
}

@test "T-RAB-07: sem a unit de usuario do pipewire-pulse reprova" {
  rm "$RF/usr/lib/systemd/user/pipewire-pulse.socket"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"pipewire-pulse.socket"* ]]
}

@test "T-RAB-08: o daemon do PulseAudio instalado reprova" {
  printf '#!/bin/sh\n' > "$RF/usr/bin/pulseaudio"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"PulseAudio"* ]]
}

@test "T-RAB-09: sem o widget de volume reprova" {
  rm "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.volume.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"plasma-pa"* ]]
}

@test "T-RAB-10: sem o bluetoothd reprova" {
  rm "$RF/usr/libexec/bluetooth/bluetoothd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"bluez"* ]]
}

@test "T-RAB-11: sem o applet de Bluetooth reprova" {
  rm "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.bluetooth.so"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"bluedevil"* ]]
}

@test "T-RAB-11b: o applet como pacote QML antigo tambem vale" {
  rm "$RF/usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/applets/org.kde.plasma.bluetooth.so"
  mkdir -p "$RF/usr/share/plasma/plasmoids/org.kde.plasma.bluetooth"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-RAB-12: AutoEnable=false no main.conf reprova" {
  printf '[Policy]\nAutoEnable=false\n' > "$RF/etc/bluetooth/main.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"AutoEnable=false"* ]]
}

@test "T-RAB-13: AutoEnable=false num arquivo do main.conf.d reprova" {
  mkdir -p "$RF/etc/bluetooth/main.conf.d"
  printf '[Policy]\nAutoEnable=false\n' > "$RF/etc/bluetooth/main.conf.d/99-local.conf"
  run aplicar
  [ "$status" -eq 1 ]
}

@test "T-RAB-14: AutoEnable=true explicito passa e o ultimo valor vale" {
  printf '[Policy]\nAutoEnable=false\n' > "$RF/etc/bluetooth/main.conf"
  mkdir -p "$RF/etc/bluetooth/main.conf.d"
  printf '[Policy]\nAutoEnable=true\n' > "$RF/etc/bluetooth/main.conf.d/10-danos.conf"
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"AutoEnable=true"* ]]
}

@test "T-RAB-15: servico que nao fica habilitado reprova" {
  SCTL_ENABLED=disabled run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao ficou habilitado"* ]]
}

# ---- Sonda ----

# Comandos falsos da sonda: tudo certo por padrao. Cada teste estraga um campo.
sonda_setup() {
  printf '#!/bin/sh\nexit 1\n' > "$BIN/pgrep"
  printf '#!/bin/sh\necho "kubuntu:x:1000:1000::/home/kubuntu:/bin/bash"\n' > "$BIN/getent"
  printf '#!/bin/sh\nshift 3\nexec "$@"\n' > "$BIN/runuser"
  printf '#!/bin/sh\nshift\nexec "$@"\n' > "$BIN/timeout"
  printf '#!/bin/sh\necho "${NMCLI_ESTADO:-connected}"\n' > "$BIN/nmcli"
  printf '#!/bin/sh\nexit "${MODINFO_SAIDA:-0}"\n' > "$BIN/modinfo"
  cat > "$BIN/pactl" << 'EOF'
#!/bin/sh
case "$1" in
  info) echo "Server Name: ${PACTL_SERVIDOR:-PulseAudio (on PipeWire 1.6.2)}" ;;
  get-default-sink) echo "${PACTL_SAIDA-alsa_output.pci-0000_00_04.0.analog-stereo}" ;;
esac
EOF
  chmod +x "$BIN"/*
}

sonda() { env PATH="$BIN:$PATH" DANOS_PROBE_ROOT="$RF" DANOS_PROBE_LIMIT=0 DANOS_NM_LIMIT=0 sh "$SONDA"; }

TUDO_OK="DANOS-REDE-AUDIO nm=ativo conexao=ok plasma-nm=ok vpn=ok wireguard=ok pipewire=ok saida=ok wireplumber=ativo pulseaudio=ausente plasma-pa=ok bluez=ok bluedevil=ok autoenable=ok adaptadores=0"

@test "T-RAB-20: a sonda escreve a linha esperada com tudo no lugar" {
  sonda_setup
  run sonda
  [ "$status" -eq 0 ]
  [ "$output" = "$TUDO_OK" ]
}

@test "T-RAB-21: NetworkManager inativo e rede sem conexao aparecem na linha" {
  sonda_setup
  SCTL_ACTIVE=inactive NMCLI_ESTADO=disconnected run sonda
  [[ "$output" == *"nm=inativo conexao=falta"* ]]
  [[ "$output" == *"wireplumber=inativo"* ]]
}

@test "T-RAB-22: estado connected (site) conta como conectado" {
  sonda_setup
  NMCLI_ESTADO="connected (site)" run sonda
  [[ "$output" == *"conexao=ok"* ]]
}

@test "T-RAB-23: plugin de VPN faltando aparece na linha" {
  sonda_setup
  rm "$RF/usr/lib/NetworkManager/VPN/nm-vpnc-service.name"
  run sonda
  [[ "$output" == *"vpn=falta-vpnc"* ]]
}

@test "T-RAB-24: sem o modulo wireguard a linha diz ausente" {
  sonda_setup
  MODINFO_SAIDA=1 run sonda
  [[ "$output" == *"wireguard=ausente"* ]]
}

@test "T-RAB-25: servidor que nao e o PipeWire aparece na linha" {
  sonda_setup
  PACTL_SERVIDOR="pulseaudio 17.0" run sonda
  [[ "$output" == *"pipewire=outro-servidor"* ]]
}

@test "T-RAB-26: servidor de audio sem resposta e saida auto_null aparecem na linha" {
  sonda_setup
  printf '#!/bin/sh\nexit 1\n' > "$BIN/pactl"
  run sonda
  [[ "$output" == *"pipewire=sem-resposta saida=falta"* ]]
  sonda_setup
  PACTL_SAIDA=auto_null run sonda
  [[ "$output" == *"saida=falta"* ]]
}

@test "T-RAB-27: PulseAudio instalado aparece na linha" {
  sonda_setup
  printf '#!/bin/sh\n' > "$RF/usr/bin/pulseaudio"
  run sonda
  [[ "$output" == *"pulseaudio=presente"* ]]
}

@test "T-RAB-28: bluetooth.service desabilitado e AutoEnable=false aparecem na linha" {
  sonda_setup
  SCTL_ENABLED=disabled run sonda
  [[ "$output" == *"bluez=desabilitado"* ]]
  sonda_setup
  printf '[Policy]\nAutoEnable=false\n' > "$RF/etc/bluetooth/main.conf"
  run sonda
  [[ "$output" == *"autoenable=desligado"* ]]
}

@test "T-RAB-29: com adaptador, o bluetooth.service tem que estar ativo" {
  sonda_setup
  mkdir -p "$RF/sys/class/bluetooth/hci0"
  run sonda
  [[ "$output" == *"bluez=ok"* ]]
  [[ "$output" == *"adaptadores=1"* ]]
  SCTL_ACTIVE=inactive run sonda
  [[ "$output" == *"bluez=inativo"* ]]
}

# ---- boot-test.sh ----

# Roda so o bloco rede-audio-bluetooth do boot-test sobre um log serial de mentira e imprime o RESULT.
bloco() {
  local linha="$1"
  sed -n '/^# >>> rede-audio-bluetooth/,/^# <<< rede-audio-bluetooth/p' "$BOOT" > "$BATS_TEST_TMPDIR/bloco.sh"
  [ -s "$BATS_TEST_TMPDIR/bloco.sh" ]
  printf 'texto antes\n%s\ntexto depois\n' "$linha" > "$BATS_TEST_TMPDIR/serial.log"
  bash -c 'log() { :; }; RESULT=ok; SERIAL="$1"; QPID=$$; ACCEL_NAME=kvm; DANOS_REDE_AUDIO_LIMIT=0; . "$2"; echo "RESULT=$RESULT"' _ \
    "$BATS_TEST_TMPDIR/serial.log" "$BATS_TEST_TMPDIR/bloco.sh"
}

@test "T-RAB-30: o boot-test aprova a linha com tudo no lugar" {
  run bloco "$TUDO_OK"
  [ "$status" -eq 0 ]
  [[ "$output" == *"RESULT=ok" ]]
}

@test "T-RAB-31: o boot-test reprova sem a linha da sonda" {
  run bloco "nada aqui"
  [[ "$output" == *"RESULT=rede-audio-sem-sonda" ]]
}

@test "T-RAB-32: o boot-test reprova cada campo fora do esperado, com o resultado certo" {
  local par campo errado codigo
  for par in nm=ativo:nm=inativo:nm-inativo conexao=ok:conexao=falta:sem-rede plasma-nm=ok:plasma-nm=ausente:plasma-nm-ausente \
             vpn=ok:vpn=falta-vpnc:vpn-sem-plugin wireguard=ok:wireguard=ausente:wireguard-ausente \
             pipewire=ok:pipewire=outro-servidor:sem-pipewire saida=ok:saida=falta:sem-saida-de-audio \
             wireplumber=ativo:wireplumber=inativo:wireplumber-inativo pulseaudio=ausente:pulseaudio=presente:pulseaudio-presente \
             plasma-pa=ok:plasma-pa=ausente:plasma-pa-ausente bluez=ok:bluez=desabilitado:bluetooth-fora \
             bluedevil=ok:bluedevil=ausente:bluedevil-ausente autoenable=ok:autoenable=desligado:bluetooth-desligado-no-boot; do
    campo="${par%%:*}"; par="${par#*:}"; errado="${par%%:*}"; codigo="${par#*:}"
    run bloco "${TUDO_OK/ $campo / $errado }"
    [[ "$output" == *"RESULT=$codigo" ]] || { echo "campo $campo: $output"; false; }
  done
}

@test "T-RAB-33: o boot-test liga uma placa de som de mentira e a sonda esta documentada" {
  grep -q 'hda-duplex' "$BOOT"
  grep -q 'DANOS-REDE-AUDIO' "$BOOT"
}

@test "T-RAB-34: a unit da sonda so roda com danos.boot-test e espera o grafico" {
  grep -q '^ConditionKernelCommandLine=danos.boot-test$' "$UNIT"
  grep -q '^After=.*graphical.target' "$UNIT"
  grep -q '^ExecStart=/usr/lib/danos/danos-boot-rede-audio-probe$' "$UNIT"
}
