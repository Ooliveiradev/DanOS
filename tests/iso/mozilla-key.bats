#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# scripts/mozilla-key.sh (#22, RF31): a chave do repositorio da Mozilla so e aceita se a impressao digital confere.
# Usa chaves geradas na hora e file:// no lugar da rede; nao fala com a Mozilla.

SCRIPT="$BATS_TEST_DIRNAME/../../scripts/mozilla-key.sh"
FPR_MOZILLA=35BAA0B33E9EB396F59CA838C0BA5CE6DC6315A3

# file:// do arquivo. Fora do Linux (Git Bash no Windows, so para quem desenvolve) o curl nativo quer caminho com letra de unidade.
url_de() {
  if command -v cygpath > /dev/null 2>&1; then echo "file:///$(cygpath -m "$1")"; else echo "file://$1"; fi
}

gerar_chave() {
  # $1 = nome do arquivo .asc. Sai com a impressao digital em $FPR.
  local home
  home="$(mktemp -d)"
  GNUPGHOME="$home" gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
    --quick-generate-key "Teste $1 <teste@example.org>" ed25519 sign never 2> /dev/null
  GNUPGHOME="$home" gpg --batch --armor --export > "$BATS_TEST_TMPDIR/$1.asc" 2> /dev/null
  FPR="$(GNUPGHOME="$home" gpg --batch --with-colons --fingerprint 2> /dev/null | awk -F: '/^fpr:/ {print $10; exit}')"
  GNUPGHOME="$home" gpgconf --kill all 2> /dev/null || true
  rm -rf "$home"
}

setup() {
  DEST="$BATS_TEST_TMPDIR/keyrings/packages.mozilla.org.asc"
  export DANOS_MOZILLA_RETRY=0
}

@test "T-MOZKEY-01: chave com a impressao digital esperada e instalada (0644)" {
  gerar_chave a
  DANOS_MOZILLA_KEY_URL="$(url_de "$BATS_TEST_TMPDIR/a.asc")" DANOS_MOZILLA_FPR="$FPR" run bash "$SCRIPT" "$DEST"
  [ "$status" -eq 0 ]
  [[ "$output" == *"chave da Mozilla aceita (impressao digital $FPR)"* ]]
  cmp "$BATS_TEST_TMPDIR/a.asc" "$DEST"
  [ "$(stat -c %a "$DEST")" = 644 ]
}

@test "T-MOZKEY-02: chave trocada (outra impressao digital) reprova e nao instala nada" {
  gerar_chave a
  DANOS_MOZILLA_KEY_URL="$(url_de "$BATS_TEST_TMPDIR/a.asc")" run bash "$SCRIPT" "$DEST"
  [ "$status" -eq 1 ]
  [[ "$output" == *"NAO confere"* ]]
  [[ "$output" == *"esperada: $FPR_MOZILLA"* ]]
  [[ "$output" == *"recebida: $FPR"* ]]
  [ ! -e "$DEST" ]
}

@test "T-MOZKEY-03: arquivo que nao e chave OpenPGP reprova" {
  printf '<html>nao sou uma chave</html>\n' > "$BATS_TEST_TMPDIR/lixo.asc"
  DANOS_MOZILLA_KEY_URL="$(url_de "$BATS_TEST_TMPDIR/lixo.asc")" run bash "$SCRIPT" "$DEST"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao e uma chave OpenPGP valida"* ]]
  [ ! -e "$DEST" ]
}

@test "T-MOZKEY-04: duas chaves primarias no arquivo reprovam, mesmo com a esperada entre elas" {
  gerar_chave a
  FPR_A="$FPR"
  gerar_chave b
  cat "$BATS_TEST_TMPDIR/a.asc" "$BATS_TEST_TMPDIR/b.asc" > "$BATS_TEST_TMPDIR/duas.asc"
  DANOS_MOZILLA_KEY_URL="$(url_de "$BATS_TEST_TMPDIR/duas.asc")" DANOS_MOZILLA_FPR="$FPR_A" run bash "$SCRIPT" "$DEST"
  [ "$status" -eq 1 ]
  [[ "$output" == *"2 chaves primarias"* ]]
  [ ! -e "$DEST" ]
}

@test "T-MOZKEY-05: URL inacessivel reprova com mensagem clara" {
  DANOS_MOZILLA_KEY_URL="$(url_de "$BATS_TEST_TMPDIR/nao-existe.asc")" run bash "$SCRIPT" "$DEST"
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao foi possivel baixar a chave da Mozilla"* ]]
}

@test "T-MOZKEY-06: sem destino, uso e codigo 2" {
  run bash "$SCRIPT"
  [ "$status" -eq 2 ]
  [[ "$output" == *"uso: mozilla-key.sh"* ]]
}

@test "T-MOZKEY-07: o padrao do script e a impressao digital publicada pela Mozilla" {
  grep -q "DANOS_MOZILLA_FPR:-$FPR_MOZILLA}" "$SCRIPT"
  grep -q 'https://packages.mozilla.org/apt/repo-signing-key.gpg' "$SCRIPT"
}

@test "T-MOZKEY-08: fontes do apt e preferencias da Mozilla apontam para a chave e dao prioridade" {
  CFG="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/etc/apt"
  grep -qx 'Signed-By: /etc/apt/keyrings/packages.mozilla.org.asc' "$CFG/sources.list.d/mozilla.sources"
  grep -qx 'URIs: https://packages.mozilla.org/apt' "$CFG/sources.list.d/mozilla.sources"
  run grep -rq 'apt-key' "$BATS_TEST_DIRNAME/../../iso/config" "$SCRIPT"
  [ "$status" -eq 1 ]
  grep -qx 'Pin: origin packages.mozilla.org' "$CFG/preferences.d/mozilla.pref"
  grep -qx 'Pin-Priority: 1000' "$CFG/preferences.d/mozilla.pref"
  grep -qx 'Pin-Priority: -1' "$CFG/preferences.d/mozilla.pref"
}

@test "T-MOZKEY-09: o snapd segue impedido pelo nosnap.pref" {
  P="$BATS_TEST_DIRNAME/../../iso/config/includes.chroot/etc/apt/preferences.d/nosnap.pref"
  grep -qx 'Package: snapd' "$P"
  grep -qx 'Pin-Priority: -10' "$P"
}
