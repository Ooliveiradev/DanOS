# Hardening básico do sistema

Issue [#64](https://github.com/Ooliveiradev/DanOS/issues/64) (F3, épico #6). Spec: [`docs/issues/seguranca/04-f3-hardening.md`](issues/seguranca/04-f3-hardening.md).

O Ubuntu já entrega padrões razoáveis (AppArmor, Yama, restrições de `kptr` e `dmesg`, BPF sem privilégio desligado, atualizações de segurança). O trabalho do DanOS é **não enfraquecer** esses padrões, ajustar o pouco que ajuda quem desenvolve e **medir**, sem afirmar mais do que se prova. Cada afirmação desta página aponta para um teste.

## O que o DanOS ajusta (`/etc/sysctl.d/99-danos-seguranca.conf`)

Arquivo comentado, linha a linha, em [`iso/config/includes.chroot/etc/sysctl.d/99-danos-seguranca.conf`](../iso/config/includes.chroot/etc/sysctl.d/99-danos-seguranca.conf). Os ajustes de memória (zram, swappiness) ficam em outro arquivo, `99-danos-memoria.conf`.

| Ajuste | Valor | Por que | Risco avaliado |
|---|---|---|---|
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
- um padrão do Ubuntu for enfraquecido: `ptrace_scope` em `0` (solto) ou em `2` ou mais (quebra depurador), `kptr_restrict`, `dmesg_restrict`, `unprivileged_bpf_disabled`, ASLR abaixo de `2`, `fs.protected_hardlinks` e `fs.protected_symlinks` em `0`, `tcp_syncookies` em `0` e `mmap_min_addr` abaixo de 65536 (mínimo do Ubuntu no x86).

No teste de boot, a sonda `DANOS-HARDENING` confere o valor **no kernel em execução** (`/proc/sys`) e reprova com `hardening-sysctl` ou `hardening-padrao-fraco`.

## Política de user namespaces

O pacote `apparmor` do Ubuntu restringe a criação de user namespaces por processos sem privilégio (`kernel.apparmor_restrict_unprivileged_userns=1`, em `/usr/lib/sysctl.d/10-apparmor.conf`): só cria user namespace o processo com perfil do AppArmor com a regra `userns`. Isso protege contra uma classe de escalonamento local, mas quebra o que não tem perfil: Podman, Distrobox, o `bwrap` do Flatpak e navegadores em sandbox.

**Situação da base (medida):** a imagem traz `/etc/sysctl.d/20-apparmor.conf` com `kernel.apparmor_restrict_unprivileged_userns = 0` (o `20` vence o `10`), então a restrição **já vem desligada** na base, no live e, no sistema instalado (a limpeza da #28 não o remove: `docs/instalador-limpeza.md`). O hook `0190` mostrou o arquivo ao ler o chroot da build. Além disso, no live o `apparmor.service` **não roda** (`ConditionPathExists=!/rofs/etc/apparmor.d`, "não iniciar no Ubuntu Live CD"; o live do DanOS usa o `casper`): o kernel tem 0 perfis carregados. Os perfis existem em `/etc/apparmor.d/` (`bwrap-userns-restrict`, `flatpak`, `podman`), vindos do pacote `apparmor`.

**Este PR não mexe nessa chave.** O primeiro rascunho fixava `1` em `99-danos-seguranca.conf`, o que vence o `20-apparmor.conf` e **piorava a base**: `bwrap` e `podman` passavam de `ok` para `negado` no live (achado **Alto** da revisão; a #206 já tinha medido a base: `bwrap=ok userns_restrito=0`). A linha saiu do arquivo, e o hook `0190` e a sonda deixam de exigir `1`.

### O que o CI mediu (job `boot-test`, BIOS e UEFI, uid 1000)

| Situação | `unshare --user` | `bwrap --unshare-user` | `podman info` |
|---|---|---|---|
| Base do live (chave em `0`, sem perfis carregados) | ok | ok | ok |
| Chave em `1` e nenhum perfil carregado (o que o primeiro rascunho forçava) | negado | negado | negado |
| Chave em `1` com os perfis `bwrap-userns-restrict`, `flatpak` e `podman` do pacote carregados na mão | negado (sem perfil, como em qualquer Ubuntu: o do `unshare` fica em `extra-profiles`) | **ok** | **ok** |

Cada medição usa um `HOME` novo, mas o `podman info` ainda pode herdar o processo `pause` do Podman que a medição anterior deixou em `/run/user/1000`, e então dá `ok` mesmo sem perfil: por isso o `podman` da linha 2 vem da primeira medição, limpa (com a chave em `1` desde o boot, `podman info` deu `negado`), e o da linha 3 só prova que `podman info` roda com o perfil. O teste de verdade do Podman é o `podman run` do roteiro abaixo. A sonda `DANOS-USERNS-DIAG` (só no log do CI) registra o estado do AppArmor, os arquivos que definem a chave (`dono_20=sem_pacote`: o `20-apparmor.conf` não pertence a nenhum pacote, foi criado na construção da imagem base) e as medições com a chave em `1`, sem e com os perfis. Ela liga a chave por instantes e carrega e descarrega os perfis só no `boot-test` (`danos.boot-test` no kernel) e a devolve ao valor anterior; a linha `DANOS-USERNS` que vale é medida **antes** disso. As linhas 2 e 3 da tabela foram medidas assim (com o primeiro rascunho e com a chave ligada pela sonda) e a sonda as repete a cada build.

**Risco para a #54, a #57 (Flathub) e o Distrobox:** ligar a restrição (valor `1`) só é seguro se os perfis estiverem carregados. A terceira linha mostra que os perfis do pacote bastam para `bwrap` e `podman`, mas faltam: a prova com um app Flatpak de verdade (sem rede nem app na ISO do CI), o Buildah e o `crun`, e saber se o `apparmor.service` sobe no sistema instalado e se o instalador remove o `20-apparmor.conf` (o instalador **não** remove: a #28 só tira o que é do live). A #54 mediu no live que, com a chave em `1` e esses perfis mais os do `passt` carregados, o `podman run` rootless e a rede `pasta` funcionam ([containers.md](containers.md)). Até a segunda etapa provar o mesmo no sistema instalado, a política do DanOS é **a da base** (restrição desligada), e a promessa de "restrição ativa com perfis por binário" da spec do F3 fica **aberta**, não cumprida. Recomendação: a #54 liga a restrição **só no sistema instalado** (removendo ou sobrepondo o `20-apparmor.conf` no instalador), depois de confirmar na VM `aa-status` com `bwrap`, `flatpak` e `podman` em `enforce` e um app Flatpak abrindo.

| Parte | Onde | Estado |
|---|---|---|
| Restrição de user namespaces ativa | decisão da #54 (instalado, com perfis) | **Aberta**: a base vem em `0` |
| Perfis por binário | pacote `apparmor` traz `bwrap-userns-restrict`, `flatpak` e `podman`; faltam Buildah e `crun` ([#54](https://github.com/Ooliveiradev/DanOS/issues/54)) | Parcial na base |
| Medição como usuário comum | sondas `DANOS-USERNS` e `DANOS-USERNS-DIAG`, só no log do CI (não reprovam a build) | Neste PR |
### Roteiro de teste do dono (VM com a ISO instalada, usuário comum)

```sh
cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns     # base: 0 (restrição desligada); aa-status mostra os perfis carregados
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
| Hook `0190` (sysctl efetivo, padrões não enfraquecidos, servidores, contas, modos) | `tests/iso/hardening.bats` (T-HARD-01 a T-HARD-28, T-HARD-38 a T-HARD-40 e T-HARD-42), no job `tests` |
| Sonda `DANOS-HARDENING` e `DANOS-USERNS` | `tests/iso/hardening.bats` (T-HARD-29 a T-HARD-37 e T-HARD-41) |
| Kernel em execução com os valores certos | `scripts/boot-test.sh` (BIOS e UEFI), job `boot-test` |
| Hook roda de verdade na imagem | job `build-iso` (o hook roda no chroot e derruba a build) |
| Relatório do lynis | `tests/iso/lynis.bats` (T-LYNIS-01 a T-LYNIS-05) |
