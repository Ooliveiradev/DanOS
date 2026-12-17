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
      -serial "file:$SERIAL" -cdrom "$ISO" -boot d "${ACCEL[@]}")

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
    ARGS+=(-machine q35,smm=on
      -global driver=cfi.pflash01,property=secure,value=on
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
BAD_RE='Kernel panic|emergency mode|Failed to start Switch Root|BusyBox v|can.t find|unable to mount|Dependency failed for Local File Systems'
START=$(date +%s)
RESULT=timeout
while :; do
  NOW=$(( $(date +%s) - START ))
  if grep -Eq "$OK_RE" "$SERIAL"; then RESULT=ok; break; fi
  if grep -Eq "$BAD_RE" "$SERIAL"; then RESULT=falha; break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then RESULT=qemu-encerrou; break; fi
  if [ "$NOW" -ge "$LIMIT" ]; then RESULT=timeout; break; fi
  sleep 5
done
ELAPSED=$(( $(date +%s) - START ))
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
trap - EXIT

SB="desconhecido"
if grep -qi 'secure boot enabled' "$SERIAL"; then SB="ativo"; fi
if grep -qi 'secure boot disabled' "$SERIAL"; then SB="desativado"; fi

log "Trecho do log serial (primeiras 25 e ultimas 25 linhas)"
sed -n '1,25p' "$SERIAL"
echo "[...]"
tail -n 25 "$SERIAL"
echo "linhas no log: $(wc -l < "$SERIAL")"
echo "saida do QEMU:"; sed -n '1,10p' "$DIR/qemu.out"

LINE="RESULT mode=$MODE accel=$ACCEL_NAME result=$RESULT time=${ELAPSED}s secure_boot_no_kernel=$SB"
echo "$LINE"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "- $LINE" >> "$GITHUB_STEP_SUMMARY"; fi
[ "$RESULT" = ok ]
