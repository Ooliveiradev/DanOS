#!/bin/bash
# Prova com o ksecretd REAL (pacote kwallet6 do Ubuntu 26.04) de que o org.freedesktop.secrets responde numa sessao D-Bus
# com a configuracao da ISO (#60). Roda dentro de `dbus-run-session -- bash tests/segredos/ativacao-real.sh` no container
# do workflow secrets-plasma; nao toca no sistema alem de copiar o ativador para /usr/share/dbus-1/services.
#  1. sem o ativador: o nome nao e ativavel e o pedido falha com "was not provided by any .service files" (o defeito na VM);
#  2. com o ativador e o kwalletrc do Kubuntu ([Wallet] Enabled=false, como em kubuntu-default-settings/kf5-settings):
#     o ksecretd sobe e sai sem responder (o que o teste de boot mediu na ISO);
#  3. com o ativador e o /etc/xdg/kwalletrc da ISO antes no XDG_CONFIG_DIRS: OpenSession responde (sem carteira, sem janela).
# O XDG_CONFIG_DIRS do ksecretd ativado e o do ambiente de ativacao do dbus-daemon (UpdateActivationEnvironment).
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ATIVADOR="$RAIZ/iso/config/includes.chroot/usr/share/dbus-1/services/org.freedesktop.secrets.service"
KWALLETRC_ISO="$RAIZ/iso/config/includes.chroot/etc/xdg/kwalletrc"
DESTINO=/usr/share/dbus-1/services/org.freedesktop.secrets.service
NOME=org.freedesktop.secrets

HOME="$(mktemp -d)"
export HOME
XDG_RUNTIME_DIR="$(mktemp -d)"
chmod 700 "$XDG_RUNTIME_DIR"
export XDG_RUNTIME_DIR
KUBUNTU="$(mktemp -d)" # papel de /usr/share/kubuntu-default-settings/kf5-settings
ETCXDG="$(mktemp -d)"  # papel de /etc/xdg na ISO
printf '[Wallet]\nEnabled=false\n' > "$KUBUNTU/kwalletrc"
cp "$KWALLETRC_ISO" "$ETCXDG/kwalletrc"

dbus() { dbus-send --session --print-reply --reply-timeout=60000 "$@"; }
ativaveis() { dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ListActivatableNames; }
abrir_sessao() { dbus --dest="$NOME" /org/freedesktop/secrets org.freedesktop.Secret.Service.OpenSession string:plain variant:string:""; }
ambiente() { dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.UpdateActivationEnvironment "dict:string:string:XDG_CONFIG_DIRS,$1" > /dev/null; }
# Espera o nome sair do barramento (o ksecretd anterior terminou) antes do passo seguinte.
sem_dono() {
  for _ in $(seq 1 20); do
    dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner "string:$NOME" | grep -q 'boolean false' && return 0
    sleep 0.5
  done
  echo "ERRO: o $NOME continua no ar"
  exit 1
}

[ -x /usr/bin/ksecretd ] || { echo "ERRO: sem /usr/bin/ksecretd (pacote kwallet6)"; exit 1; }
if [ -e "$DESTINO" ]; then echo "ERRO: $DESTINO ja existe no container"; exit 1; fi

echo "== 1. Sem o ativador da ISO (o defeito do #60 na VM)"
if ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome ja e ativavel sem o ativador"; exit 1; fi
saida="$(abrir_sessao 2>&1 || true)"
echo "$saida"
if ! grep -q 'not provided by any .service files' <<< "$saida"; then
  echo "ERRO: esperava a falha 'was not provided by any .service files'"
  exit 1
fi

cp "$ATIVADOR" "$DESTINO"
# O dbus-daemon da sessao rele os ativadores sozinho (inotify); o ReloadConfig garante.
dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ReloadConfig > /dev/null || true
if ! ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome nao ficou ativavel"; exit 1; fi

echo "== 2. Com o ativador, mas so com o kwalletrc do Kubuntu (Enabled=false)"
ambiente "$KUBUNTU"
if saida="$(abrir_sessao 2>&1)"; then
  echo "$saida"
  echo "ERRO: com [Wallet] Enabled=false o ksecretd nao deveria responder (o teste nao reproduz o defeito)"
  exit 1
fi
echo "$saida"
sem_dono

echo "== 3. Com o ativador e o /etc/xdg/kwalletrc da ISO antes do kwalletrc do Kubuntu"
ambiente "$ETCXDG:$KUBUNTU"
saida="$(abrir_sessao 2>&1)" || { echo "$saida"; echo "ERRO: OpenSession falhou com a configuracao da ISO"; exit 1; }
echo "$saida"
grep -q 'object path "/org/freedesktop/secrets/session/' <<< "$saida" || { echo "ERRO: OpenSession nao devolveu uma sessao"; exit 1; }
echo "OK: org.freedesktop.secrets responde pelo ksecretd com a configuracao da ISO"
