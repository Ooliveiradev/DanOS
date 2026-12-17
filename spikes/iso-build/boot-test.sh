#!/usr/bin/env bash
# Inicia uma ISO no QEMU e decide aprovado/reprovado pelo log serial.
# Uso: boot-test.sh <iso> <bios|uefi|uefi-sb> [limite_em_segundos]
# Saida: uma linha "RESULT ..." e codigo 0 se chegou ao alvo grafico.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HERE/common.sh"

ISO="${1:?uso: boot-test.sh <iso> <bios|uefi|uefi-sb> [limite]}"
MODE="${2:?informe o modo: bios, uefi ou uefi-sb}"
LIMIT="${3:-900}"

DIR="$WORK/boot-$MODE"
rm -rf "$DIR"
mkdir -p "$DIR"
SERIAL="$DIR/serial.log"
: > "$SERIAL"

if [ -e /dev/kvm ]; then sudo chmod 666 /dev/kvm || true; fi
if [ -w /dev/kvm ]; then
  ACCEL=(-accel kvm -cpu host)
  ACCEL_NAME=kvm
else
  ACCEL=(-accel tcg -cpu max)
  ACCEL_NAME=tcg
  LIMIT=$((LIMIT * 4))
fi

ARGS=(-m 4096 -smp 2 -display none -vga std -no-reboot
      -serial "file:$SERIAL" -cdrom "$ISO" -boot d "${ACCEL[@]}"
      -qmp "unix:$DIR/qmp.sock,server=on,wait=off")

case "$MODE" in
  bios)
    ARGS+=(-machine q35)
    ;;
  uefi)
    cp /usr/share/OVMF/OVMF_VARS_4M.fd "$DIR/vars.fd"
    ARGS+=(-machine q35
      -drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd"
      -drive "if=pflash,format=raw,file=$DIR/vars.fd")
    ;;
  uefi-sb)
    cp /usr/share/OVMF/OVMF_VARS_4M.ms.fd "$DIR/vars.fd"
    ARGS+=(-machine "q35,smm=on"
      -global "driver=cfi.pflash01,property=secure,value=on"
      -drive "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd"
      -drive "if=pflash,format=raw,file=$DIR/vars.fd")
    ;;
  *)
    echo "modo invalido: $MODE" >&2
    exit 2
    ;;
esac

log "QEMU ($MODE, $ACCEL_NAME, limite ${LIMIT}s)"
qemu-system-x86_64 "${ARGS[@]}" > "$DIR/qemu.out" 2>&1 &
QPID=$!
trap 'kill "$QPID" 2>/dev/null || true' EXIT

OK_RE='Reached target.*(Graphical Interface|graphical)'
# Somente falhas do sistema (kernel, initramfs, systemd). Mensagens do firmware nao contam.
BAD_RE='Kernel panic|You are in emergency mode|Failed to start .*Switch Root|\(initramfs\) |Dependency failed for Local File Systems'
START=$(date +%s)
RESULT="timeout"
while :; do
  NOW=$(( $(date +%s) - START ))
  if grep -Eq "$OK_RE" "$SERIAL"; then
    # Com MARKER definido, o sucesso exige tambem o marcador (espera ate 60 s apos o alvo).
    if [ -z "${MARKER:-}" ] || grep -q "$MARKER" "$SERIAL"; then RESULT=ok; break; fi
    if [ -z "${OK_AT:-}" ]; then OK_AT=$NOW; fi
    if [ $((NOW - OK_AT)) -ge 60 ]; then RESULT=sem-marcador; break; fi
  fi
  if grep -Eq "$BAD_RE" "$SERIAL"; then RESULT=falha; break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then RESULT=qemu-encerrou; break; fi
  if [ "$NOW" -ge "$LIMIT" ]; then RESULT="timeout"; break; fi
  sleep 5
done
ELAPSED=$(( $(date +%s) - START ))

# Captura de tela via QMP e estatistica simples (fracao de pixels nao pretos).
# Serve para saber se ha imagem na tela mesmo quando o log serial esta vazio.
screen_stats() {
  python3 - "$DIR/qmp.sock" "$DIR/screen.ppm" <<'PY' || echo "screendump indisponivel"
import json, socket, sys, time
sock_path, out = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX)
s.settimeout(10)
s.connect(sock_path)
f = s.makefile("rw")
f.readline()
def cmd(c):
    f.write(json.dumps(c) + "\n"); f.flush()
    while True:
        r = json.loads(f.readline())
        if "return" in r or "error" in r:
            return r
cmd({"execute": "qmp_capabilities"})
print("screendump:", cmd({"execute": "screendump", "arguments": {"filename": out}}))
time.sleep(1)
data = open(out, "rb").read()
parts = data.split(b"\n", 3)
w, h = map(int, parts[1].split())
px = parts[3]
nz = sum(1 for i in range(0, len(px), 3) if px[i] or px[i + 1] or px[i + 2])
print(f"tela {w}x{h}, pixels nao pretos: {100.0 * nz / (len(px) // 3):.1f}%")
PY
}
if kill -0 "$QPID" 2>/dev/null; then screen_stats; fi
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
trap - EXIT

SB="desconhecido"
# O kernel do Ubuntu registra o lockdown quando inicia sob Secure Boot.
if grep -q 'locked down from EFI Secure Boot mode' "$SERIAL"; then SB="ativo"; else SB="inativo"; fi

log "Trecho do log serial (primeiras 25 e ultimas 25 linhas)"
sed -n '1,25p' "$SERIAL"
echo "[...]"
tail -n 25 "$SERIAL"
echo "linhas no log: $(wc -l < "$SERIAL")"
echo "saida do QEMU:"; sed -n '1,10p' "$DIR/qemu.out"

LINE="RESULT mode=$MODE accel=$ACCEL_NAME result=$RESULT time=${ELAPSED}s secure_boot_no_kernel=$SB marcador=${MARKER:+$(grep -q "$MARKER" "$SERIAL" && echo sim || echo nao)}"
echo "$LINE"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $LINE" >> "$GITHUB_STEP_SUMMARY"; fi
[ "$RESULT" = ok ]
