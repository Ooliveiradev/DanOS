#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Confere o app de Configuracoes ja instalado (por exemplo, a partir do .deb): --version,
# --help e --page em pt-BR, segunda execucao que entrega o pedido a primeira, e encerramento sem
# processo residente (CF22, #149). Roda dentro do conteiner do CI (scripts/build-settings.sh),
# sob `dbus-run-session`, com a localidade pt_BR.UTF-8 gerada.
# Uso: scripts/check-settings-installed.sh <executavel>
set -euo pipefail

APP="${1:?uso: check-settings-installed.sh <executavel>}"
NAME="$(basename "$APP")"
# KDBusService (modo Unique, sem dominio de organizacao): "local." mais o nome do app.
SERVICE="local.${NAME}"

export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
export LC_ALL=pt_BR.UTF-8 LANG=pt_BR.UTF-8 LANGUAGE=pt_BR

fail() {
  echo "check-settings-installed: $*" >&2
  exit 1
}

# Vivo e nao zumbi: o processo em segundo plano continua na tabela ate o `wait`, e `kill -0`
# tambem acerta um zumbi.
alive() {
  [ -r "/proc/$1/status" ] && ! grep -q "^State:[[:space:]]*Z" "/proc/$1/status"
}

registered() {
  dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
    org.freedesktop.DBus.NameHasOwner "string:${SERVICE}" | grep -q 'boolean true'
}

wait_registered() {
  local want="$1"
  for _ in $(seq 1 100); do
    if [ "$want" = yes ] && registered; then return 0; fi
    if [ "$want" = no ] && ! registered; then return 0; fi
    sleep 0.3
  done
  fail "o nome ${SERVICE} nao ficou '${want}' no barramento"
}

# --version e --help saem sem abrir janela nem registrar o app.
version="$("$APP" --version)"
grep -q "^${NAME} " <<<"$version" || fail "--version inesperado: ${version}"
help="$("$APP" --help | tr -s ' \n' '  ')"
grep -q "Abre a página com este id em vez da primeira" <<<"$help" || fail "--help sem o texto em pt-BR: ${help}"
grep -q -- "--page" <<<"$help" || fail "--help sem --page"
grep -q "appearance" <<<"$help" || fail "--help sem a lista de paginas"
registered && fail "--help ou --version registrou o app"

# Primeira execucao com um id invalido: aviso em pt-BR e a janela abre mesmo assim.
first_err="$(mktemp)"
"$APP" --page nao-existe 2>"$first_err" &
first_pid=$!
wait_registered yes
grep -q 'Página "nao-existe" desconhecida' "$first_err" || fail "aviso em pt-BR ausente: $(cat "$first_err")"
alive "$first_pid" || fail "a primeira instancia nao ficou aberta"

# Segunda execucao: termina com 0, entrega o pedido e nao deixa outro processo.
second_err="$(mktemp)"
timeout 60 "$APP" --page outro-id 2>"$second_err" || fail "a segunda execucao falhou (codigo $?)"
grep -q 'Página "outro-id" desconhecida' "$second_err" || fail "aviso da segunda execucao ausente"
alive "$first_pid" || fail "a primeira instancia morreu"
count="$(pgrep -c -x "${NAME:0:15}" || true)"
[ "$count" = 1 ] || fail "esperava 1 processo, ha ${count}"

# Encerra pelo D-Bus (QCoreApplication::quit, exportado pelo KDBusService) e confere que nada fica.
# O app pode sair antes de responder: o erro de resposta nao conta.
dbus-send --session --print-reply --reply-timeout=5000 --dest="$SERVICE" /MainApplication org.qtproject.Qt.QCoreApplication.quit || true
for _ in $(seq 1 100); do
  alive "$first_pid" || break
  sleep 0.3
done
if alive "$first_pid"; then
  echo "DIAG estado:"; head -5 "/proc/$first_pid/status" || true
  echo "DIAG stderr:"; cat "$first_err" || true
  kill "$first_pid"
  fail "o app nao encerrou depois do quit"
fi
wait "$first_pid" || fail "o app terminou com erro"
wait_registered no
count="$(pgrep -c -x "${NAME:0:15}" || true)"
[ "$count" = 0 ] || fail "sobrou ${count} processo(s) do app"
echo "check-settings-installed: ok"
