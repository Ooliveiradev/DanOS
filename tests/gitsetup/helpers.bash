# Ambiente isolado para os testes do danos-git-setup: HOME temporario, sem
# tocar em ~/.ssh, ~/.gnupg ou na configuracao global do git de quem testa.
ROOT="$BATS_TEST_DIRNAME/../.."
SCRIPT="$ROOT/iso/config/includes.chroot/usr/bin/danos-git-setup"

setup() {
  REAL_SSH_KEYGEN=$(command -v ssh-keygen); export REAL_SSH_KEYGEN
  REAL_GPG=$(command -v gpg); export REAL_GPG
  TMPD=$(mktemp -d)
  export HOME="$TMPD/home"
  export GNUPGHOME="$HOME/.gnupg"
  export GIT_CONFIG_NOSYSTEM=1
  export OPEN_LOG="$TMPD/open.log" STUB_COUNT="$TMPD/count"
  unset STUB_SSH_PASSES STUB_GPG_PASS SSH_AUTH_SOCK DISPLAY
  mkdir -p "$HOME" "$TMPD/bin"
  touch "$OPEN_LOG"
  for t in ssh-keygen gpg gpg-loopback xdg-open pinentry-qt; do
    cp "$BATS_TEST_DIRNAME/stubs/$t" "$TMPD/bin/$t"
    chmod +x "$TMPD/bin/$t"
  done
  export PATH="$TMPD/bin:$PATH"
  # shellcheck disable=SC2034  # usado pelos testes que carregam este arquivo
  KEY="$HOME/.ssh/id_ed25519"
}

teardown() {
  gpgconf --kill all >/dev/null 2>&1 || true
  rm -rf "$TMPD"
}

# Roda o assistente sem GPG, com nome e e-mail de teste.
setup_basico() { run bash "$SCRIPT" --name "Ana Teste" --email ana@exemplo.com --no-gpg "$@"; }

# Sucesso se a chave $1 abre com senha vazia (isto e, nao tem senha).
sem_senha() { "$REAL_SSH_KEYGEN" -y -P '' -f "$1" >/dev/null 2>&1; }

perm() { stat -c %a "$1"; }