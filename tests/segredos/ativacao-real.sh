#!/bin/bash
# Prova com o ksecretd REAL (pacote kwallet6 do Ubuntu 26.04) de que o org.freedesktop.secrets e ativado numa sessao D-Bus
# so com o ativador da ISO (#60). Roda dentro de `dbus-run-session -- bash tests/segredos/ativacao-real.sh` no container
# do workflow secrets-plasma; nao toca no sistema alem de copiar o ativador para /usr/share/dbus-1/services.
#  1. sem o ativador: o nome nao e ativavel e o pedido falha com "was not provided by any .service files" (o defeito);
#  2. com o ativador da ISO: o nome e ativavel e OpenSession responde (o ksecretd sobe sob demanda, sem carteira, sem janela).
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ATIVADOR="$RAIZ/iso/config/includes.chroot/usr/share/dbus-1/services/org.freedesktop.secrets.service"
DESTINO=/usr/share/dbus-1/services/org.freedesktop.secrets.service
NOME=org.freedesktop.secrets

export QT_QPA_PLATFORM=offscreen
HOME="$(mktemp -d)"
export HOME
XDG_RUNTIME_DIR="$(mktemp -d)"
chmod 700 "$XDG_RUNTIME_DIR"
export XDG_RUNTIME_DIR

dbus() { dbus-send --session --print-reply --reply-timeout=60000 "$@"; }
ativaveis() { dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ListActivatableNames; }
abrir_sessao() { dbus --dest="$NOME" /org/freedesktop/secrets org.freedesktop.Secret.Service.OpenSession string:plain variant:string:""; }

[ -x /usr/bin/ksecretd ] || { echo "ERRO: sem /usr/bin/ksecretd (pacote kwallet6)"; exit 1; }
if [ -e "$DESTINO" ]; then echo "ERRO: $DESTINO ja existe no container"; exit 1; fi

echo "== 1. Sem o ativador da ISO (o defeito do #60)"
if ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome ja e ativavel sem o ativador"; exit 1; fi
saida="$(abrir_sessao 2>&1 || true)"
echo "$saida"
if ! grep -q 'not provided by any .service files' <<< "$saida"; then
  echo "ERRO: esperava a falha 'was not provided by any .service files'"
  exit 1
fi

echo "== 2. Com o ativador da ISO"
cp "$ATIVADOR" "$DESTINO"
# O dbus-daemon da sessao relê os ativadores sozinho (inotify); o ReloadConfig garante.
dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ReloadConfig > /dev/null || true
if ! ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome nao ficou ativavel"; exit 1; fi
saida="$(abrir_sessao 2>&1)" || { echo "$saida"; echo "ERRO: OpenSession falhou com o ativador"; exit 1; }
echo "$saida"
grep -q 'object path "/org/freedesktop/secrets/session/' <<< "$saida" || { echo "ERRO: OpenSession nao devolveu uma sessao"; exit 1; }
echo "OK: org.freedesktop.secrets ativado pelo ksecretd"
