# Hardening básico do sistema

Issue [#64](https://github.com/Ooliveiradev/DanOS/issues/64) (F3, épico #6). Spec: [`docs/issues/seguranca/04-f3-hardening.md`](issues/seguranca/04-f3-hardening.md).

O Ubuntu já entrega padrões razoáveis (AppArmor, Yama, restrições de `kptr` e `dmesg`, BPF sem privilégio desligado, atualizações de segurança). O trabalho do DanOS é **não enfraquecer** esses padrões, ajustar o pouco que ajuda quem desenvolve e **medir**, sem afirmar mais do que se prova. Cada afirmação desta página aponta para um teste.

## O que o DanOS ajusta (`/etc/sysctl.d/99-danos-seguranca.conf`)

Arquivo comentado, linha a linha, em [`iso/config/includes.chroot/etc/sysctl.d/99-danos-seguranca.conf`](../iso/config/includes.chroot/etc/sysctl.d/99-danos-seguranca.conf). Os ajustes de memória (zram, swappiness) ficam em outro arquivo, `99-danos-memoria.conf`.

| Ajuste | Valor | Por que | Risco avaliado |
|---|---|---|---|
| `kernel.apparmor_restrict_unprivileged_userns` | `1` | Fixa a política de user namespaces (próxima seção). É o padrão do Ubuntu: a linha registra a política, não a muda. Com `-` na frente, kernel sem a chave não dá erro. | Nenhum: mesmo valor da base. |
| `net.ipv4.conf.{all,default}.accept_redirects` e `net.ipv6.conf.{all,default}.accept_redirects` | `0` | Um desktop não é roteador. Redirecionamento ICMP aceito deixa quem está na mesma rede (Wi-Fi público) mudar a rota da máquina. | NetworkManager, VPN, Podman rootless, Flatpak e Steam não usam redirecionamento ICMP. |
| `net.ipv4.conf.{all,default}.send_redirects` | `0` | Quem roda contêiner liga o encaminhamento (bridge do Podman, Docker, libvirt) e a máquina passaria a enviar redirecionamentos aos vizinhos. | O encaminhamento continua funcionando. |
| `kernel.kexec_load_disabled` | `1` | Quem ganha root não carrega outro kernel por `kexec` depois do boot. | Só quem usa `kdump` ou `systemctl kexec` perde a opção; nenhum dos dois vem na ISO. Volta ao normal no próximo boot. |

### Deixado de fora de propósito

| Ajuste | Motivo |
|---|---|
| `kernel.yama.ptrace_scope = 2` ou `3` | Quebra `gdb -p`, `strace -p` e depuradores que anexam a um processo. O DanOS mantém `1` (padrão do Ubuntu). |
| `kernel.kptr_restrict = 2` | Quebra `perf` e símbolos do kernel para quem desenvolve. |
| `kernel.perf_event_paranoid` | O Ubuntu já usa um valor restritivo; mexer só atrapalha o `perf`. |
| `dev.tty.ldisc_autoload = 0` | Não medido com adaptadores seriais e Bluetooth por UART; fica para quando houver hardware para testar. |
| `net.ipv4.conf.*.log_martians` | Enche o journal em redes domésticas sem melhorar a segurança. |
| `net.ipv4.tcp_syncookies`, `rp_filter`, `fs.protected_*`, `kernel.dmesg_restrict`, `unprivileged_bpf_disabled` | O Ubuntu já define; o hook só **impede** que alguém os enfraqueça. |

### Como a build impede o enfraquecimento

O hook [`0190-hardening`](../iso/config/hooks/normal/0190-hardening.hook.chroot) calcula o valor **efetivo** de cada chave na ordem do `systemd-sysctl` (por nome de arquivo, `/etc` antes de `/usr/lib` para o mesmo nome, link para `/dev/null` mascara, `/etc/sysctl.conf` por último) e reprova a build se:

- um ajuste do DanOS faltar ou tiver outro valor (inclusive por um arquivo posterior que o desfaça);
- um padrão do Ubuntu for enfraquecido: `ptrace_scope` em `0` (solto) ou em `2` ou mais (quebra depurador), `kptr_restrict`, `dmesg_restrict`, `unprivileged_bpf_disabled`, `apparmor_restrict_unprivileged_userns` em `0`, ASLR abaixo de `2`, `fs.protected_hardlinks` e `fs.protected_symlinks` em `0`, `tcp_syncookies` em `0` e `mmap_min_addr` abaixo de 65536 (mínimo do Ubuntu no x86).

No teste de boot, a sonda `DANOS-HARDENING` confere o valor **no kernel em execução** (`/proc/sys`) e reprova com `hardening-sysctl` ou `hardening-padrao-fraco`.

## Política de user namespaces

O Ubuntu restringe a criação de user namespaces por processos sem privilégio, via AppArmor. Isso protege contra uma classe de ataques de escalonamento local, mas quebra Podman, Docker rootless e alguns apps em sandbox que não tenham perfil.

**Decisão da spec, mantida:** a restrição fica **ativa**, e a permissão é concedida por **perfil do AppArmor de cada binário** (Podman, Buildah, `bwrap` do Flatpak e navegadores que precisem), nunca desligando a chave para o sistema todo.

| Parte | Onde | Estado |
|---|---|---|
| Restrição ativa e não desligável | `99-danos-seguranca.conf` + hook `0190` + sonda `DANOS-HARDENING userns=1` | Neste PR |
| Perfis por binário (Podman, Buildah, crun) | [#54](https://github.com/Ooliveiradev/DanOS/issues/54) (E2) | Pendente |
| Medição informativa como usuário comum (`unshare`, `bwrap`, `podman info`) | sonda `DANOS-USERNS`, só no log do CI | Neste PR |

A sonda `DANOS-USERNS` **não reprova** a build: ela registra, no log do `boot-test`, o que um usuário comum consegue (`ok` ou `negado`). Serve de dado para o #54 e para o critério "Podman rootless e Flatpak funcionam com a restrição ativa". Esse critério só se fecha com o roteiro abaixo, em máquina virtual.

**Medição do CI** (job `boot-test`, UEFI, imagem do PR): `DANOS-USERNS unshare=negado bwrap=negado podman=negado`, com `DANOS-HARDENING sysctl=ok userns=1 ptrace=1 sshd=ausente`. Ou seja, a restrição está ativa de verdade: um processo comum sem perfil do AppArmor não cria user namespace. O `bwrap` aqui foi chamado **direto**, sem passar pelo `flatpak`, que é o binário que tem perfil; por isso `bwrap=negado` não prova que o Flatpak falha. O `podman=negado` é o esperado até o #54 entregar os perfis. O que o Flatpak e o Podman fazem no uso real fica no roteiro abaixo.

### Roteiro de teste do dono (VM com a ISO instalada, usuário comum)

```sh
cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns     # esperado: 1
podman run --rm docker.io/library/alpine echo ok               # esperado: ok (depende dos perfis do #54)
distrobox create --yes -n teste-hard -i docker.io/library/alpine && distrobox enter teste-hard -- echo ok
flatpak install -y flathub org.gnome.Calculator && flatpak run org.gnome.Calculator   # abre a janela
gdb -p "$(pgrep -n -u "$USER" bash)" -batch -ex bt             # esperado: negado (só filho); com gdb ./app funciona
steam                                                          # abre (pressure-vessel usa user namespace)
```

Registre o resultado na #64. Se o `podman run` falhar com `operation not permitted`, é o perfil do #54 que falta, não um erro desta política.

## Serviços e superfície mínima

Nenhum servidor de rede ativo por padrão, sem `sshd`.

- **Na build:** o hook `0190` reprova se estiver instalado um servidor de rede (`openssh-server`, `telnetd`, `vsftpd`, `proftpd-core`, `apache2`, `nginx`, `lighttpd`, `samba`, `nfs-kernel-server`, `rpcbind`, `postfix`, `exim4-*`, `bind9`, `dnsmasq`, servidores de banco de dados, de VNC e RDP e outros listados no hook), se `/usr/sbin/sshd` existir ou se uma unidade `.socket` **habilitada** abrir porta de rede (`ListenStream` com número de porta, na unidade ou em drop-in `nome.socket.d/*.conf`; soquete Unix não conta). O `openssh-client` fica: é cliente.
- **Na imagem em execução:** a sonda `DANOS-HARDENING` confere `sshd=ausente`. O que escuta fora de `localhost` é conferido pela sonda de firewall do #63 (`DANOS-FIREWALL`, [firewall.md](firewall.md)), que aceita só o mDNS do avahi (`udp 5353`). CUPS e fala escutam só local (hooks `0140` e `0150`).
- **Inventário manual:** `scripts/lynis-relatorio.sh coletar <pasta>` guarda `ss -tuln` e os serviços ativos junto da medição.

## Contas e permissões

O hook `0190` reprova a build se:

- o `root` tiver senha de login em `/etc/shadow` (precisa estar travado, `!` ou `*`);
- houver login automático no SDDM (`[Autologin]` com `User=` em `/etc/sddm.conf`, `sddm.conf.d`). O live liga o dele pelo casper em tempo de boot, fora da imagem; o sistema instalado nasce sem (#28);
- houver `NOPASSWD` ou `Defaults !authenticate` em `/etc/sudoers` ou `/etc/sudoers.d` (o live ganha o dele em tempo de boot);
- `/etc/sudoers` não der permissão ao grupo `sudo` (o usuário do instalador entra nele);
- `/etc/shadow`, `/etc/gshadow` ou `/etc/sudoers` tiverem permissão para "outros", ou o `sudoers` não for `0440`.

## Atualizações

Atualizações de segurança com consentimento são da #26 (Discover). Esta issue não liga atualização automática.

## Sem antivírus e sem fail2ban por padrão

Para manter a leveza. Quem quiser instala, por conta própria:

```sh
sudo apt install fail2ban    # só faz sentido com um servidor de rede (por exemplo, sshd)
sudo apt install clamav      # varredura sob demanda; clamav-daemon fica ligado em memória
sudo apt install aide rkhunter
```

Ferramentas de auditoria que **existem** nas duas bases e não vêm instaladas: `lynis`, `debsums`, `needrestart`.

## Medição com o lynis (linha de base)

O `lynis` não vem na ISO (peso e superfície): instale só na VM de teste. O script [`scripts/lynis-relatorio.sh`](../scripts/lynis-relatorio.sh) roda a auditoria, guarda o relatório, as portas e os serviços, e compara duas medições. A comparação **sai com erro se o índice cair**.

```sh
sudo apt install lynis
# 1. Imagem recém-instalada SEM os ajustes (ISO da main antes deste PR, ou um Kubuntu 26.04.1 limpo): linha de base
scripts/lynis-relatorio.sh coletar ~/lynis-antes
# 2. Imagem recém-instalada com este PR
scripts/lynis-relatorio.sh coletar ~/lynis-depois
# 3. Comparação para colar na #64
scripts/lynis-relatorio.sh comparar ~/lynis-antes ~/lynis-depois
```

**Estado:** o relatório antes e depois **ainda não foi medido** (exige a imagem instalada em máquina virtual); por isso este PR é "Parte de #64" e não fecha a issue. Nenhum índice é afirmado aqui. A meta é não piorar a linha de base do Ubuntu; qualquer item "corrigido" fica registrado com justificativa na #64.

## Mapa de testes

| O que | Teste |
|---|---|
| Hook `0190` (sysctl efetivo, padrões não enfraquecidos, servidores, contas, modos) | `tests/iso/hardening.bats` (T-HARD-01 a T-HARD-28 e T-HARD-38 a T-HARD-40), no job `tests` |
| Sonda `DANOS-HARDENING` e `DANOS-USERNS` | `tests/iso/hardening.bats` (T-HARD-29 a T-HARD-37) |
| Kernel em execução com os valores certos | `scripts/boot-test.sh` (BIOS e UEFI), job `boot-test` |
| Hook roda de verdade na imagem | job `build-iso` (o hook roda no chroot e derruba a build) |
| Relatório do lynis | `tests/iso/lynis.bats` (T-LYNIS-01 a T-LYNIS-05) |
