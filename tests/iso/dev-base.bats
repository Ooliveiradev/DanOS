#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0280-dev-base (#53, RF20, T-DEV-01): a ISO leva as ferramentas de desenvolvimento da base (git, build-essential, cmake, Python
# com pip, venv e pipx, curl, wget, jq, rg, fd, bat, fzf, zoxide, tmux, nvim, zsh, htop, ssh, gpg), com `fd` e `bat` funcionando, sem
# sshd e sem as ferramentas pesadas do danos-dev (#56). Roda sobre um rootfs de mentira, sem root. Os testes de lista conferem o
# arquivo REAL do repositorio.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0280-dev-base.hook.chroot"
LISTA="$RAIZ/iso/config/package-lists/dev.list.chroot"

# Cada par e executavel:pacote.
BINARIOS="git:git gcc:build-essential g++:build-essential make:build-essential cmake:cmake python3:python3 pip3:python3-pip pipx:pipx
curl:curl wget:wget jq:jq rg:ripgrep fdfind:fd-find batcat:bat fzf:fzf zoxide:zoxide tmux:tmux nvim:neovim zsh:zsh htop:htop
ssh:openssh-client gpg:gnupg"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/usr/bin" "$RF/usr/lib/python3.14/ensurepip"
  for par in $BINARIOS; do
    printf '#!/bin/sh\n' > "$RF/usr/bin/${par%%:*}"
    chmod 0755 "$RF/usr/bin/${par%%:*}"
  done
  : > "$RF/usr/lib/python3.14/ensurepip/__init__.py"
}

aplicar() { DANOS_DEVBASE_ROOT="$RF" sh "$HOOK"; }

@test "T-DEV-01a: a imagem completa passa e cria os comandos fd e bat" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"dev-base: git, build-essential"* ]]
  [ "$(readlink "$RF/usr/local/bin/fd")" = "/usr/bin/fdfind" ]
  [ "$(readlink "$RF/usr/local/bin/bat")" = "/usr/bin/batcat" ]
}

@test "T-DEV-01b: repetir o hook da o mesmo resultado" {
  aplicar
  run aplicar
  [ "$status" -eq 0 ]
  [ "$(readlink "$RF/usr/local/bin/fd")" = "/usr/bin/fdfind" ]
}

@test "T-DEV-01c: sem cada executavel reprova e nomeia o pacote" {
  for par in $BINARIOS; do
    rm -f "$RF/usr/bin/${par%%:*}"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"falta ${par%%:*} (pacote ${par#*:}"* ]]
    printf '#!/bin/sh\n' > "$RF/usr/bin/${par%%:*}"
    chmod 0755 "$RF/usr/bin/${par%%:*}"
  done
}

@test "T-DEV-01d: sem o modulo venv do Python reprova" {
  rm -rf "$RF/usr/lib/python3.14"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"falta o modulo venv do Python"* ]]
}

@test "T-DEV-01e: o zsh em /bin tambem vale (usrmerge)" {
  rm -f "$RF/usr/bin/zsh"
  mkdir -p "$RF/bin"
  printf '#!/bin/sh\n' > "$RF/bin/zsh"
  chmod 0755 "$RF/bin/zsh"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-DEV-01f: sshd na imagem reprova (sem porta de rede)" {
  mkdir -p "$RF/usr/sbin"
  printf '#!/bin/sh\n' > "$RF/usr/sbin/sshd"
  chmod 0755 "$RF/usr/sbin/sshd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"openssh-server"* ]]
}

@test "T-DEV-01g: SSH habilitado como servico ou soquete reprova" {
  for u in ssh.service sshd.service ssh.socket; do
    mkdir -p "$RF/etc/systemd/system/multi-user.target.wants" "$RF/etc/systemd/system/sockets.target.wants"
    ln -sf "/usr/lib/systemd/system/$u" "$RF/etc/systemd/system/multi-user.target.wants/$u"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"SSH habilitado"* ]]
    rm -f "$RF/etc/systemd/system/multi-user.target.wants/$u"
  done
}

@test "T-DEV-01h: um arquivo alheio em /usr/local/bin/fd reprova e nao e apagado" {
  mkdir -p "$RF/usr/local/bin"
  printf 'outro\n' > "$RF/usr/local/bin/fd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/usr/local/bin/fd ja existe"* ]]
  [ "$(cat "$RF/usr/local/bin/fd")" = "outro" ]
}

@test "T-DEV-01i: o dev.list.chroot lista cada pacote da base por nome" {
  for par in $BINARIOS; do
    grep -qx "${par#*:}" "$LISTA" || { echo "falta ${par#*:} no dev.list.chroot"; false; }
  done
  for p in python3-venv python3-pip curl wget jq ripgrep fd-find bat fzf zoxide pipx tmux neovim zsh htop openssh-client gnupg; do
    grep -qx "$p" "$LISTA" || { echo "falta $p no dev.list.chroot"; false; }
  done
}

@test "T-DEV-01j: o dev.list.chroot nao traz as ferramentas pesadas do danos-dev (#56) nem servidor SSH" {
  for p in gdb clang valgrind gh shellcheck git-lfs direnv nodejs golang-go rustup default-jdk rustc cargo openssh-server; do
    if grep -Ev '^[[:space:]]*#' "$LISTA" | tr -d ' ' | grep -qx "$p"; then
      echo "$p nao pertence a base (#56 ou porta de rede)"
      false
    fi
  done
}

@test "T-DEV-01k: o hook 0280 existe e tem sintaxe valida" {
  [ -f "$HOOK" ]
  head -n 1 "$HOOK" | grep -qx '#!/bin/sh'
  run sh -n "$HOOK"
  [ "$status" -eq 0 ]
}

@test "T-DEV-01l: se um pacote trouxer o proprio fd ou bat em /usr/bin, o link nao e criado" {
  printf '#!/bin/sh\n' > "$RF/usr/bin/fd"
  chmod 0755 "$RF/usr/bin/fd"
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"/usr/bin/fd existe"* ]]
  [ ! -e "$RF/usr/local/bin/fd" ]
  [ ! -L "$RF/usr/local/bin/fd" ]
  [ "$(readlink "$RF/usr/local/bin/bat")" = "/usr/bin/batcat" ]
}
