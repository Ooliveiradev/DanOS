#!/usr/bin/env bats
# SPDX-License-Identifier: MIT
# Hook 0190-hardening e sonda danos-hardening-probe (#64, F3): a build reprova se a imagem enfraquecer os padroes de
# seguranca do Ubuntu, se faltar um ajuste de sysctl do DanOS, se houver servidor de rede ou conta insegura.
# Roda sobre um rootfs de mentira, sem root. O sysctl.d real do repositorio e copiado para o rootfs de teste.

RAIZ="$BATS_TEST_DIRNAME/../.."
HOOK="$RAIZ/iso/config/hooks/normal/0190-hardening.hook.chroot"
SYSCTL="$RAIZ/iso/config/includes.chroot/etc/sysctl.d/99-danos-seguranca.conf"
SONDA="$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-hardening-probe"

setup() {
  RF="$BATS_TEST_TMPDIR/rootfs"
  mkdir -p "$RF/etc/sysctl.d" "$RF/usr/lib/sysctl.d" "$RF/etc/sudoers.d" "$RF/etc/sddm.conf.d" "$RF/var/lib/dpkg" \
    "$RF/usr/lib/systemd/system" "$RF/etc/systemd/system/sockets.target.wants" "$BATS_TEST_TMPDIR/bin"
  : > "$RF/var/lib/dpkg/status"
  # dpkg-query de mentira: lista com estado "ii" cada nome de FAKE_PKGS que casa com o padrao pedido (ultimo argumento).
  cat > "$BATS_TEST_TMPDIR/bin/dpkg-query" << 'EOF'
#!/bin/sh
for a; do p="$a"; done
for n in ${FAKE_PKGS:-}; do
  case "$n" in $p) printf '%s  %s\n' "${FAKE_ESTADO:-ii}" "$n" ;; esac
done
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/dpkg-query"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  cp "$SYSCTL" "$RF/etc/sysctl.d/99-danos-seguranca.conf"
  # Padroes do Ubuntu (resumidos) em /usr/lib/sysctl.d.
  cat > "$RF/usr/lib/sysctl.d/10-ubuntu.conf" << 'EOF'
kernel.yama.ptrace_scope = 1
kernel.kptr_restrict = 1
kernel.dmesg_restrict = 1
kernel.unprivileged_bpf_disabled = 2
kernel.apparmor_restrict_unprivileged_userns = 1
kernel.randomize_va_space = 2
fs.protected_hardlinks = 1
net.ipv4.tcp_syncookies = 1
vm.mmap_min_addr = 65536
EOF
  printf 'root:*:19000:0:99999:7:::\nusuario:$6$hash:19000:0:99999:7:::\n' > "$RF/etc/shadow"
  chmod 640 "$RF/etc/shadow"
  printf 'Defaults\tenv_reset\nroot\tALL=(ALL:ALL) ALL\n%%sudo\tALL=(ALL:ALL) ALL\n' > "$RF/etc/sudoers"
  chmod 440 "$RF/etc/sudoers"
}

aplicar() { DANOS_HARDENING_ROOT="$RF" sh "$HOOK"; }

@test "T-HARD-01: imagem em ordem passa" {
  run aplicar
  [ "$status" -eq 0 ]
  [[ "$output" == *"sysctl do DanOS aplicado"* ]]
}

@test "T-HARD-02: sem o arquivo de sysctl do DanOS reprova" {
  rm "$RF/etc/sysctl.d/99-danos-seguranca.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.kexec_load_disabled deveria ser 1"* ]]
  [[ "$output" == *"net.ipv4.conf.all.accept_redirects deveria ser 0"* ]]
}

@test "T-HARD-03: um ajuste com valor errado reprova" {
  sed -i 's/^-net.ipv6.conf.default.accept_redirects = 0/net.ipv6.conf.default.accept_redirects = 1/' "$RF/etc/sysctl.d/99-danos-seguranca.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"net.ipv6.conf.default.accept_redirects deveria ser 0, mas vale '1'"* ]]
}

@test "T-HARD-04: arquivo posterior que desfaz um ajuste reprova (o ultimo vence)" {
  printf 'kernel.kexec_load_disabled = 0\n' > "$RF/etc/sysctl.d/99-zz-outro.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.kexec_load_disabled deveria ser 1, mas vale '0'"* ]]
}

@test "T-HARD-05: arquivo anterior nao desfaz o ajuste (o do DanOS vence)" {
  printf 'kernel.kexec_load_disabled = 0\n' > "$RF/etc/sysctl.d/50-antes.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-06: a restricao de user namespaces nao pode ser desligada" {
  printf 'kernel.apparmor_restrict_unprivileged_userns = 0\n' > "$RF/etc/sysctl.d/99-zz-userns.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.apparmor_restrict_unprivileged_userns deveria ser 1, mas vale '0'"* ]]
  [[ "$output" == *"enfraquece o padrao do Ubuntu"* ]]
}

@test "T-HARD-07: userns com a chave escrita com barra e prefixo - tambem e pego" {
  printf -- '-kernel/apparmor_restrict_unprivileged_userns=0\n' > "$RF/etc/sysctl.d/99-zz-userns.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"apparmor_restrict_unprivileged_userns"* ]]
}

@test "T-HARD-08: ptrace_scope 0 (solto) e 2 (quebra depurador) reprovam; 1 passa" {
  printf 'kernel.yama.ptrace_scope = 0\n' > "$RF/etc/sysctl.d/99-zz-ptrace.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.yama.ptrace_scope=0 enfraquece"* ]]
  printf 'kernel.yama.ptrace_scope = 2\n' > "$RF/etc/sysctl.d/99-zz-ptrace.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.yama.ptrace_scope=2"* ]]
  printf 'kernel.yama.ptrace_scope = 1\n' > "$RF/etc/sysctl.d/99-zz-ptrace.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-09: kptr_restrict, dmesg_restrict, bpf, ASLR, protecoes de link, syncookies e mmap_min_addr nao enfraquecem" {
  for par in kernel.kptr_restrict=0 kernel.dmesg_restrict=0 kernel.unprivileged_bpf_disabled=0 kernel.randomize_va_space=0 \
    kernel.randomize_va_space=1 fs.protected_hardlinks=0 net.ipv4.tcp_syncookies=0 vm.mmap_min_addr=0; do
    printf '%s\n' "$par" > "$RF/etc/sysctl.d/99-zz-fraco.conf"
    run aplicar
    [ "$status" -eq 1 ]
    [[ "$output" == *"${par%%=*}=${par#*=} enfraquece"* ]]
  done
}

@test "T-HARD-10: o padrao do Ubuntu com valor mais forte (kptr_restrict=2) nao reprova" {
  printf 'kernel.kptr_restrict = 2\n' > "$RF/etc/sysctl.d/99-zz-forte.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-11: arquivo de sysctl mascarado (link para /dev/null) nao conta" {
  printf 'kernel.kptr_restrict = 0\n' > "$RF/usr/lib/sysctl.d/99-fraco.conf"
  ln -s /dev/null "$RF/etc/sysctl.d/99-fraco.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-12: /etc/sysctl.conf e lido por ultimo e tambem reprova" {
  printf 'kernel.kptr_restrict = 0\n' > "$RF/etc/sysctl.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.kptr_restrict=0 enfraquece"* ]]
}

@test "T-HARD-13: linha comentada nao conta" {
  printf '# kernel.kptr_restrict = 0\n; kernel.dmesg_restrict = 0\n' > "$RF/etc/sysctl.d/99-zz-comentario.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-14: servidor SSH instalado reprova" {
  FAKE_PKGS="openssh-server openssh-client" run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"servidor de rede instalado (openssh-server)"* ]]
  [[ "$output" != *"openssh-client"* ]]
}

@test "T-HARD-15: outros servidores (samba, apache2, nfs, postfix) reprovam e pacote removido nao conta" {
  FAKE_PKGS="samba apache2 nfs-kernel-server postfix" run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"(samba)"* ]]
  [[ "$output" == *"(apache2)"* ]]
  [[ "$output" == *"(nfs-kernel-server)"* ]]
  [[ "$output" == *"(postfix)"* ]]
  FAKE_PKGS="samba" FAKE_ESTADO="rc" run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-16: /usr/sbin/sshd no disco reprova mesmo sem o pacote" {
  mkdir -p "$RF/usr/sbin"
  : > "$RF/usr/sbin/sshd"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/usr/sbin/sshd"* ]]
}

@test "T-HARD-17: unidade .socket habilitada com porta de rede reprova" {
  printf '[Socket]\nListenStream=0.0.0.0:22\n' > "$RF/usr/lib/systemd/system/ssh.socket"
  ln -s /usr/lib/systemd/system/ssh.socket "$RF/etc/systemd/system/sockets.target.wants/ssh.socket"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"ssh.socket habilitada abre porta de rede"* ]]
}

@test "T-HARD-18: .socket com porta mas nao habilitada, mascarada ou so de soquete Unix passa" {
  printf '[Socket]\nListenStream=22\n' > "$RF/usr/lib/systemd/system/ssh.socket"
  printf '[Socket]\nListenStream=[::]:631\n' > "$RF/usr/lib/systemd/system/cups.socket"
  printf '[Socket]\nListenStream=/run/cups/cups.sock\n' > "$RF/usr/lib/systemd/system/cups2.socket"
  ln -s /usr/lib/systemd/system/cups.socket "$RF/etc/systemd/system/sockets.target.wants/cups.socket"
  ln -s /dev/null "$RF/etc/systemd/system/cups.socket"
  ln -s /usr/lib/systemd/system/cups2.socket "$RF/etc/systemd/system/sockets.target.wants/cups2.socket"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-19: root com hash de senha reprova; travado com ! passa" {
  printf 'root:$6$abc$hash:19000:0:99999:7:::\n' > "$RF/etc/shadow"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"root tem senha de login"* ]]
  printf 'root:!:19000:0:99999:7:::\n' > "$RF/etc/shadow"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-20: root com senha vazia reprova" {
  printf 'root::19000:0:99999:7:::\n' > "$RF/etc/shadow"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"root sem senha"* ]]
}

@test "T-HARD-21: sem /etc/shadow reprova (nao passa em branco)" {
  rm "$RF/etc/shadow"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/shadow ilegivel"* ]]
}

@test "T-HARD-22: login automatico no SDDM reprova; sem User= ou comentado passa" {
  printf '[Autologin]\nUser=live\nSession=plasma\n' > "$RF/etc/sddm.conf.d/autologin.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"login automatico configurado em /etc/sddm.conf.d/autologin.conf"* ]]
  printf '[Autologin]\n#User=live\nUser=\nSession=plasma\n[Theme]\nUser=x\n' > "$RF/etc/sddm.conf.d/autologin.conf"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-23: sudo sem senha (NOPASSWD) reprova, no sudoers e em sudoers.d" {
  printf '%%sudo ALL=(ALL) NOPASSWD: ALL\n' > "$RF/etc/sudoers.d/90-live"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"NOPASSWD"* ]]
  [[ "$output" == *"/etc/sudoers.d/90-live"* ]]
}

@test "T-HARD-24: sem a linha do grupo sudo reprova" {
  rm -f "$RF/etc/sudoers"
  printf 'Defaults\tenv_reset\nroot\tALL=(ALL:ALL) ALL\n' > "$RF/etc/sudoers"
  chmod 440 "$RF/etc/sudoers"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"grupo sudo"* ]]
}

@test "T-HARD-25: shadow legivel por outros reprova" {
  chmod 644 "$RF/etc/shadow"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/shadow com modo 644"* ]]
}

@test "T-HARD-26: sudoers com modo diferente de 440 reprova" {
  chmod 660 "$RF/etc/sudoers"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"/etc/sudoers com modo 660"* ]]
}

@test "T-HARD-27: o 99-danos-seguranca.conf traz so ajustes comentados e nao mexe no arquivo de memoria" {
  # Toda linha ativa vem depois de um comentario (justificativa); o arquivo nao define chave de memoria.
  run grep -E '^[[:space:]]*-?(vm\.|kernel\.sysrq)' "$SYSCTL"
  [ "$status" -eq 1 ]
  [ "$(grep -cE '^[[:space:]]*#' "$SYSCTL")" -gt 20 ]
  [ "$(grep -cE '^[[:space:]]*-?[a-z0-9_.]+[[:space:]]*=' "$SYSCTL")" -eq 7 ]
}

@test "T-HARD-28: os ajustes do DanOS nao tocam em ptrace, kptr_restrict nem perf (depuradores)" {
  run grep -E '^[[:space:]]*-?(kernel\.yama|kernel\.kptr_restrict|kernel\.perf_event_paranoid|kernel\.dmesg_restrict)' "$SYSCTL"
  [ "$status" -eq 1 ]
}

# --- sonda do boot-test -------------------------------------------------------------------------------------

proc_falso() {
  P="$BATS_TEST_TMPDIR/proc"
  rm -rf "$P"
  mkdir -p "$P/kernel/yama" "$P/net/ipv4/conf/all" "$P/net/ipv4/conf/default" "$P/net/ipv6/conf/all" "$P/net/ipv6/conf/default"
  echo 1 > "$P/kernel/apparmor_restrict_unprivileged_userns"
  echo 1 > "$P/kernel/yama/ptrace_scope"
  echo 1 > "$P/kernel/kexec_load_disabled"
  for d in all default; do
    echo 0 > "$P/net/ipv4/conf/$d/accept_redirects"
    echo 0 > "$P/net/ipv4/conf/$d/send_redirects"
    echo 0 > "$P/net/ipv6/conf/$d/accept_redirects"
  done
}
# O runner tem sshd de verdade: o caminho do sshd e o pgrep sao de mentira.
sonda() {
  printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/bin/pgrep"
  # Sem usuario 1000 de mentira, a parte informativa (DANOS-USERNS) responde n/d e nao roda nada de verdade.
  printf '#!/bin/sh\nexit 2\n' > "$BATS_TEST_TMPDIR/bin/getent"
  chmod +x "$BATS_TEST_TMPDIR/bin/pgrep" "$BATS_TEST_TMPDIR/bin/getent"
  DANOS_HARDENING_PROC="$P" DANOS_HARDENING_SYSCTL="$SYSCTL" DANOS_HARDENING_SSHD="$BATS_TEST_TMPDIR/sshd" sh "$SONDA"
}

@test "T-HARD-29: sonda com tudo aplicado escreve sysctl=ok userns=1 ptrace=1 sshd=ausente" {
  proc_falso
  run sonda
  [ "$status" -eq 0 ]
  [[ "$output" == *"DANOS-HARDENING sysctl=ok userns=1 ptrace=1 sshd=ausente"* ]]
}

@test "T-HARD-30: sonda aponta o ajuste que o kernel nao aplicou" {
  proc_falso
  echo 1 > "$P/net/ipv4/conf/all/accept_redirects"
  run sonda
  [ "$status" -eq 0 ]
  [[ "$output" == *"sysctl=difere:net.ipv4.conf.all.accept_redirects=1(esperado 0)"* ]]
}

@test "T-HARD-31: sonda mostra userns=0 (sessao live, base) sem reprovar o sysctl do DanOS" {
  proc_falso
  echo 0 > "$P/kernel/apparmor_restrict_unprivileged_userns"
  run sonda
  [[ "$output" == *"DANOS-HARDENING sysctl=ok userns=0 ptrace=1 sshd=ausente"* ]]
}

@test "T-HARD-42: o 99-danos-seguranca.conf nao fixa a chave de user namespaces (o live a deixa em 0 na base)" {
  run grep -E '^[[:space:]]*-?kernel\.apparmor_restrict_unprivileged_userns' "$SYSCTL"
  [ "$status" -eq 1 ]
}

@test "T-HARD-43: imagem sem a restricao de user namespaces nos arquivos reprova (valor efetivo ausente)" {
  rm "$RF/usr/lib/sysctl.d/10-ubuntu.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"kernel.apparmor_restrict_unprivileged_userns deveria ser 1"* ]]
}

@test "T-HARD-32: sonda sem a chave do kernel (sem AppArmor ou sem IPv6) nao inventa diferenca" {
  proc_falso
  rm -rf "$P/net/ipv6"
  rm "$P/kernel/apparmor_restrict_unprivileged_userns"
  run sonda
  [[ "$output" == *"sysctl=ok userns=n/d"* ]]
}

@test "T-HARD-33: sonda sem o arquivo de sysctl escreve sysctl=ausente" {
  proc_falso
  SYSCTL="$BATS_TEST_TMPDIR/nao-existe.conf" run sonda
  [[ "$output" == *"sysctl=ausente"* ]]
}

@test "T-HARD-34: sonda marca sshd=presente quando existe o binario" {
  proc_falso
  : > "$BATS_TEST_TMPDIR/sshd"
  run sonda
  [[ "$output" == *"sshd=presente"* ]]
}

@test "T-HARD-35: o boot-test reprova pelos tres casos da sonda e a sonda do boot chama a sonda do hardening" {
  grep -q 'sh /usr/lib/danos/danos-hardening-probe' "$RAIZ/iso/config/includes.chroot/usr/lib/danos/danos-boot-session-probe"
  grep -q 'hardening-sem-sonda' "$RAIZ/scripts/boot-test.sh"
  grep -q 'hardening-padrao-fraco' "$RAIZ/scripts/boot-test.sh"
  grep -q 'hardening-sysctl' "$RAIZ/scripts/boot-test.sh"
}

@test "T-HARD-36: DANOS-USERNS e informativo: roda como o usuario do live e mostra ok, negado ou ausente" {
  proc_falso
  B="$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\necho "live:x:1000:1000"\n' > "$B/getent"
  printf '#!/bin/sh\nwhile [ "$1" != -- ]; do shift; done\nshift\nexec "$@"\n' > "$B/runuser"
  printf '#!/bin/sh\nshift\nexec "$@"\n' > "$B/timeout"
  printf '#!/bin/sh\nexit 0\n' > "$B/unshare"
  printf '#!/bin/sh\nexit 1\n' > "$B/bwrap"
  printf '#!/bin/sh\nexit 0\n' > "$B/podman"
  printf '#!/bin/sh\nexit 1\n' > "$B/pgrep"
  chmod +x "$B"/*
  # Chama o script direto (sonda() trocaria o getent de mentira acima).
  DANOS_HARDENING_PROC="$P" DANOS_HARDENING_SYSCTL="$SYSCTL" DANOS_HARDENING_SSHD="$BATS_TEST_TMPDIR/sshd" run sh "$SONDA"
  [ "$status" -eq 0 ]
  [[ "$output" == *"DANOS-USERNS unshare=ok bwrap=negado podman=ok"* ]]
}

@test "T-HARD-41: diagnostico do userns repete sem a restricao e devolve a chave ao valor anterior" {
  proc_falso
  B="$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\necho "live:x:1000:1000"\n' > "$B/getent"
  printf '#!/bin/sh\nwhile [ "$1" != -- ]; do shift; done\nshift\nexec "$@"\n' > "$B/runuser"
  printf '#!/bin/sh\nshift\nexec "$@"\n' > "$B/timeout"
  printf '#!/bin/sh\nexit 1\n' > "$B/unshare"
  printf '#!/bin/sh\nexit 1\n' > "$B/pgrep"
  chmod +x "$B"/*
  DANOS_HARDENING_PROC="$P" DANOS_HARDENING_SYSCTL="$SYSCTL" DANOS_HARDENING_SSHD="$BATS_TEST_TMPDIR/sshd" run sh "$SONDA"
  [ "$status" -eq 0 ]
  [[ "$output" == *"DANOS-USERNS-DIAG aa="* ]]
  [[ "$output" == *"perfis=bwrap-userns-restrict:"* ]]
  [[ "$output" == *"DANOS-USERNS-DIAG sem_restricao: unshare=negado"* ]]
  [[ "$output" == *"restaurado=1"* ]]
  [ "$(tr -d '[:space:]' < "$P/kernel/apparmor_restrict_unprivileged_userns")" = 1 ]
}
@test "T-HARD-37: sem o usuario do live o DANOS-USERNS responde n/d" {
  proc_falso
  run sonda
  [[ "$output" == *"DANOS-USERNS unshare=n/d"* ]]
}

@test "T-HARD-38: drop-in que acrescenta porta de rede a uma .socket habilitada reprova" {
  printf '[Socket]\nListenStream=/run/x.sock\n' > "$RF/usr/lib/systemd/system/x.socket"
  ln -s /usr/lib/systemd/system/x.socket "$RF/etc/systemd/system/sockets.target.wants/x.socket"
  run aplicar
  [ "$status" -eq 0 ]
  mkdir -p "$RF/etc/systemd/system/x.socket.d"
  printf '[Socket]\nListenStream=0.0.0.0:8080\n' > "$RF/etc/systemd/system/x.socket.d/porta.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"x.socket habilitada abre porta de rede"* ]]
  [[ "$output" == *"8080"* ]]
}

@test "T-HARD-39: Defaults !authenticate no sudo reprova, com ou sem escopo" {
  printf 'Defaults !authenticate\n' > "$RF/etc/sudoers.d/90-sem-senha"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"Defaults !authenticate"* ]]
  printf 'Defaults:usuario env_reset, ! authenticate\n' > "$RF/etc/sudoers.d/90-sem-senha"
  run aplicar
  [ "$status" -eq 1 ]
  printf '# Defaults !authenticate\nDefaults authenticate\n' > "$RF/etc/sudoers.d/90-sem-senha"
  run aplicar
  [ "$status" -eq 0 ]
}

@test "T-HARD-40: vm.mmap_min_addr abaixo de 65536 reprova; igual ou maior passa" {
  printf 'vm.mmap_min_addr = 4096\n' > "$RF/etc/sysctl.d/99-zz-mmap.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"vm.mmap_min_addr=4096 enfraquece"* ]]
  printf 'vm.mmap_min_addr = 131072\n' > "$RF/etc/sysctl.d/99-zz-mmap.conf"
  run aplicar
  [ "$status" -eq 0 ]
  printf 'vm.mmap_min_addr = abc\n' > "$RF/etc/sysctl.d/99-zz-mmap.conf"
  run aplicar
  [ "$status" -eq 1 ]
  [[ "$output" == *"nao e um numero"* ]]
}
