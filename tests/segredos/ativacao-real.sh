#!/bin/bash
# Prova com o ksecretd REAL (pacote kwallet6 do Ubuntu 26.04) de que o org.freedesktop.secrets responde SO SOB DEMANDA numa
# sessao D-Bus com a configuracao da ISO (#60; decisao do dono: a carteira nao abre nem e criada no login). Roda dentro de
# `dbus-run-session -- bash tests/segredos/ativacao-real.sh` no container do workflow secrets-plasma; nao toca no sistema alem
# de copiar o ativador, o danos-ksecretd e a pasta do kwalletrc para os caminhos da ISO.
#  1. sem o ativador: o nome nao e ativavel e o pedido falha com "was not provided by any .service files" (o defeito na VM);
#  2. o ksecretd iniciado como no login (sem a pasta do DanOS, so com o kwalletrc do Kubuntu: [Wallet] Enabled=false) sai sem
#     responder, sem dono do nome e sem criar a carteira (o que o pam_kwallet5 provoca no login);
#  3. com o ativador: antes do pedido o nome nao tem dono; OpenSession ativa o danos-ksecretd, que poe a pasta do DanOS na frente
#     do XDG_CONFIG_DIRS (com o do Kubuntu depois), o ksecretd responde e ainda nao existe carteira (so o assistente cria, no uso).
# O XDG_CONFIG_DIRS do ksecretd ativado e o do ambiente de ativacao do dbus-daemon (UpdateActivationEnvironment).
set -euo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
INC="$RAIZ/iso/config/includes.chroot"
ATIVADOR="$INC/usr/share/dbus-1/services/org.freedesktop.secrets.service"
DESTINO=/usr/share/dbus-1/services/org.freedesktop.secrets.service
NOME=org.freedesktop.secrets

HOME="$(mktemp -d)"
export HOME
XDG_RUNTIME_DIR="$(mktemp -d)"
chmod 700 "$XDG_RUNTIME_DIR"
export XDG_RUNTIME_DIR
KUBUNTU="$(mktemp -d)" # papel de /usr/share/kubuntu-default-settings/kf5-settings
ETCXDG="$(mktemp -d)"  # papel de /etc/xdg (sem kwalletrc: a ISO nao tem /etc/xdg/kwalletrc)
printf '[Wallet]\nEnabled=false\n' > "$KUBUNTU/kwalletrc"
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
[ ! -e "$INC/etc/xdg/kwalletrc" ] || { echo "ERRO: a ISO nao pode ter /etc/xdg/kwalletrc (carteira so sob demanda)"; exit 1; }

echo "== 1. Sem o ativador da ISO (o defeito do #60 na VM)"
if ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome ja e ativavel sem o ativador"; exit 1; fi
saida="$(abrir_sessao 2>&1 || true)"
echo "$saida"
if ! grep -q 'not provided by any .service files' <<< "$saida"; then
  echo "ERRO: esperava a falha 'was not provided by any .service files'"
  exit 1
fi

echo "== 2. ksecretd iniciado como no login (so o kwalletrc do Kubuntu, Enabled=false): sai sem responder e sem criar a carteira"
rc=0
XDG_CONFIG_DIRS="$ETCXDG:$KUBUNTU" QT_QPA_PLATFORM=offscreen timeout 60 /usr/bin/ksecretd || rc=$?
if [ "$rc" -eq 0 ] || [ "$rc" -eq 124 ]; then
  echo "ERRO: com [Wallet] Enabled=false o ksecretd deveria sair com erro na hora, saiu com $rc (o teste nao reproduz o login)"
  exit 1
fi
sem_dono
if [ -e "$HOME/.local/share/kwalletd/kdewallet.kwl" ]; then echo "ERRO: a carteira foi criada sem pedido de app"; exit 1; fi

# Instala o ativador da ISO: danos-ksecretd, a pasta do kwalletrc e o .service.
install -D -m 0755 "$INC/usr/lib/danos/danos-ksecretd" /usr/lib/danos/danos-ksecretd
install -D -m 0644 "$INC/usr/share/danos/ksecretd-xdg/kwalletrc" /usr/share/danos/ksecretd-xdg/kwalletrc
cp "$ATIVADOR" "$DESTINO"
# O dbus-daemon da sessao rele os ativadores sozinho (inotify); o ReloadConfig garante.
dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.ReloadConfig > /dev/null || true
if ! ativaveis | grep -q "\"$NOME\""; then echo "ERRO: o nome nao ficou ativavel"; exit 1; fi

echo "== 3. Com o ativador: sem dono antes do pedido, OpenSession ativa o ksecretd, ainda sem carteira"
ambiente "$ETCXDG:$KUBUNTU"
dono="$(dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner "string:$NOME")"
grep -q 'boolean false' <<< "$dono" || { echo "ERRO: o $NOME tinha dono antes de qualquer pedido"; exit 1; }
saida="$(abrir_sessao 2>&1)" || { echo "$saida"; echo "ERRO: OpenSession falhou com a configuracao da ISO"; exit 1; }
echo "$saida"
grep -q 'object path "/org/freedesktop/secrets/session/' <<< "$saida" || { echo "ERRO: OpenSession nao devolveu uma sessao"; exit 1; }
dono="$(dbus --dest=org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus.NameHasOwner "string:$NOME")"
grep -q 'boolean true' <<< "$dono" || { echo "ERRO: o $NOME nao tem dono depois do pedido"; exit 1; }
if [ -e "$HOME/.local/share/kwalletd/kdewallet.kwl" ]; then echo "ERRO: OpenSession criou a carteira (so o assistente, no uso, deveria criar)"; exit 1; fi
echo "OK: org.freedesktop.secrets so sobe sob demanda (danos-ksecretd), responde pelo ksecretd e nao cria carteira sozinho"