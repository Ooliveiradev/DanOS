# Podman rootless e Distrobox

Issue [#54](https://github.com/Ooliveiradev/DanOS/issues/54) (RF21, T-DEV-02 e T-DEV-03). Spec: [`docs/issues/dev/02-e2-podman-distrobox.md`](issues/dev/02-e2-podman-distrobox.md).

A ISO traz o Podman rootless e o Distrobox funcionando para o usuário comum, sem editar arquivo de sistema. O build instala com `--no-install-recommends`, e o Podman só funciona de verdade com o que o Ubuntu marca como **recomendado**; por isso a lista é explícita.

## Pacotes (`iso/config/package-lists/dev.list.chroot`)

| Pacote | Para quê | Tamanho instalado |
|---|---|---|
| `podman` | O comando (já estava na lista). Traz por dependência `conmon`, `golang-github-containers-common` (alias de nomes curtos e `policy.json`) e `golang-github-containers-image`. | 82 MiB |
| `uidmap` | `newuidmap` e `newgidmap` (setuid): mapeiam os ids de `/etc/subuid` e `/etc/subgid`. Sem eles o contêiner só tem um uid. | 134 kB |
| `passt` | `pasta`, a rede rootless padrão do Podman 5. | 0,7 MiB |
| `slirp4netns` | Rede rootless alternativa (`--network slirp4netns`). | 92 kB |
| `netavark` e `aardvark-dns` | Redes com nome (ponte) e DNS entre contêineres da mesma rede. | 18 MiB e 2,6 MiB |
| `crun` | Runtime OCI. | 1,9 MiB |
| `catatonit` | Init mínimo do `podman run --init`. | 0,8 MiB |
| `dbus-user-session` | Barramento do usuário, para o cgroup do contêiner sem `loginctl enable-linger`. | 82 kB |
| `fuse-overlayfs` | No **live** o `/home` fica sobre overlayfs (casper) e o overlay do kernel não empilha sobre ele ("overlay is not supported over overlayfs"). No sistema instalado (ext4) o overlay nativo basta e o programa não é usado. | 117 kB |
| `distrobox` | Ambientes por cima do Podman. | 518 kB |

### Sessão live: `fuse-overlayfs`

Ter o `fuse-overlayfs` instalado não basta: o Podman só o usa com `mount_program` em `storage.conf`. O Podman rootless não aplicou o `mount_program` de `/etc/containers/storage.conf` (medido no boot-test deste PR), só o do usuário. Por isso a `danos-containers-live.service` roda `/usr/lib/danos/danos-containers-live` **só no live** (`ConditionPathExists=/rofs/etc`, o squashfs montado pelo casper): ele copia `/usr/share/danos/containers-storage-live.conf` para `~/.config/containers/storage.conf` de cada usuário com HOME em `/home` que ainda não tem o arquivo. O sistema instalado é copiado do squashfs, que não leva `storage.conf` em `/etc/containers` nem em `/etc/skel` (o hook reprova se levar), e usa o overlay nativo do kernel, mais rápido. Usuário criado depois do boot no live fica sem o arquivo; para ele: `mkdir -p ~/.config/containers && cp /usr/share/danos/containers-storage-live.conf ~/.config/containers/storage.conf`. No instalado a unit fica habilitada mas inerte (sem `/rofs`).

**Fora da ISO:** `buildah` (122 MiB, recomendado, não obrigatório), `containers-storage`, `criu`, `containernetworking-plugins` (57 MiB, só do CNI antigo). O `podman build` roda sem o `buildah`: a sonda do boot-test constrói uma imagem e reprova se não der. Se um dia não der, o hook reprova a build e a decisão volta para a #54.

Nenhum serviço novo fica ligado: o hook `0250` reprova a build se `podman.socket`, `podman-restart.service` ou outro serviço do Podman estiver habilitado. O `netavark-dhcp-proxy.socket`, que o pacote liga, só cria um soquete Unix (`/run/podman/nvproxy`), sem porta de rede.

### Tamanho da ISO (limite 3,5 GiB)

Medido no CI (job `build`): o `apt-get install` das listas passa de 506 MB para 512 MB instalados (cerca de 6 MB a mais: `passt`, `slirp4netns`, `aardvark-dns`, `catatonit`, `fuse-overlayfs` e os arquivos do DanOS), e a ISO final continua em 3,38 GiB (limite 3,5 GiB): 3.627.315.200 bytes contra 3.625.230.336 da `main` antes deste PR, cerca de 2 MiB a mais (+0,1%, job `measure`). `podman`, `distrobox`, `uidmap`, `conmon`, `crun` e `netavark` já entravam antes deste PR (o `podman` e o `distrobox` estavam na lista, sem os recomendados).

## Compatibilidade com Docker

O comando `docker` e o `docker compose` vêm do `podman-docker` e do `podman-compose` (#59); o Docker Engine fica sob demanda (`danos-docker enable`). Veja [docker.md](docker.md).

## Portas de rede

Nenhuma porta de rede nova. O firewall (#63) e a sonda `DANOS-FIREWALL` continuam valendo: o `boot-test` reprova se algo escutar fora de `localhost` além do mDNS. O contêiner rootless publica porta só se o usuário pedir (`-p`), no usuário dele.

## O que o hook `0250-containers-rootless` confere

Reprova a build se:

- faltar `podman`, `crun`, `conmon`, `netavark`, `aardvark-dns`, `pasta`, `slirp4netns`, `catatonit`, `fuse-overlayfs` ou `distrobox`;
- `newuidmap` ou `newgidmap` não for setuid root;
- `/etc/login.defs` não definir `SUB_UID_COUNT` e `SUB_GID_COUNT` com pelo menos 65536;
- `alpine`, `debian` ou `ubuntu` deixarem de resolver para `docker.io/library/...` em `/etc/containers/registries.conf.d/shortnames.conf`;
- o `buildah` voltar ou um serviço do Podman ficar habilitado;
- a imagem levar `/etc/containers/storage.conf` ou `/etc/skel/.config/containers/storage.conf`, ou faltar a `danos-containers-live.service` (só no live) e o script dela;
- a unit da sonda não existir ou não for inerte sem `danos.boot-test`.

O hook **não escreve configuração**: o padrão dos pacotes serve.

## Subuid e subgid

O `useradd` (que o Calamares chama para criar o usuário) lê `SUB_UID_MIN/MAX/COUNT` e `SUB_GID_*` de `/etc/login.defs` e grava a faixa de 65536 ids em `/etc/subuid` e `/etc/subgid`. O hook confere os valores; a sonda do boot-test **cria um usuário de teste com o mesmo `useradd`** e confere que a faixa apareceu (`subid=ok`). Nenhuma edição manual é necessária.

Se faltar a faixa (usuário criado por outro meio, ou antes de instalar o `uidmap`):

```sh
sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$USER"
podman system migrate
```

Escolha uma faixa que não colida com outra linha de `/etc/subuid`. Confira com `grep "$USER" /etc/subuid /etc/subgid`.

## Nomes curtos e registros

O `golang-github-containers-common` traz `shortnames.conf`: `podman run alpine`, `debian` e `ubuntu` resolvem para `docker.io/library/<nome>`. **Não** há `unqualified-search-registries`: nomes fora dessa lista pedem o registro por extenso (`docker.io/library/<nome>`), o que evita buscar o mesmo nome em vários registros e receber uma imagem falsa. Para adicionar um alias seu: `~/.config/containers/registries.conf.d/`.

## Distrobox

```sh
distrobox create --name dev --image docker.io/library/ubuntu:24.04   # ou docker.io/library/debian:stable
distrobox enter dev
```

Imagem sugerida: Ubuntu da LTS anterior ou Debian estável, para ter ferramentas de compilação estáveis separadas da base. Instale linguagens e bibliotecas dentro do Distrobox. `distrobox-export` leva um app de dentro para o menu do Plasma.

## Serviços em segundo plano

Uso interativo não precisa de `loginctl enable-linger` (o `dbus-user-session` dá o barramento do usuário). Contêiner que deve **continuar depois do logout** ou subir no boot precisa de linger: `sudo loginctl enable-linger "$USER"`, e depois `podman generate systemd`/Quadlet (`~/.config/containers/systemd/`). O DanOS não liga isso por padrão.

## User namespaces e AppArmor (segunda etapa do F3)

A base entrega `kernel.apparmor_restrict_unprivileged_userns=0` (`/etc/sysctl.d/20-apparmor.conf`), então o Podman rootless funciona **sem perfil**. Este PR **não liga** a restrição: veja [hardening.md](hardening.md), "Política de user namespaces", e a medição da sonda abaixo.

A sonda `DANOS-CONTAINERS-DIAG` (só no log do CI, nunca reprova) repete o `podman run` com a chave em `1`, sem e com os perfis do pacote `apparmor` (`bwrap-userns-restrict`, `flatpak`, `podman`) e os do `passt` (`usr.bin.pasta`, `usr.bin.passt`) carregados na mão, e devolve a chave e os perfis ao estado anterior. O resultado fica nos logs do job `boot-test` (`containers-diag: ... userns1_sem_perfis` e `userns1_com_perfis`).

Medido no live (BIOS e UEFI, uid 1000, PR #216):

| Situação | `podman run --network none` | `podman run --network pasta` |
|---|---|---|
| Base (chave em `0`) | ok | ok |
| Chave em `1`, nenhum perfil carregado | negado (`invalid internal status, try resetting the pause process`) | não medido |
| Chave em `1` com `bwrap-userns-restrict`, `flatpak`, `podman`, `usr.bin.pasta` e `usr.bin.passt` carregados | ok | ok |

Os perfis do pacote bastam para o Podman rootless no live, sem perfil próprio para o `crun` (a spec pedia avaliar um; a medição não mostrou necessidade no live). Isso **não** prova o sistema instalado: lá quem carrega os perfis é o `apparmor.service`, que o CI não exercita (ele só inicia o live), e o `20-apparmor.conf` da base continua desligando a restrição.

**Próximo passo (aberto):** ligar a restrição **só no sistema instalado**, com perfis por binário, depende de provar na VM instalada que `bwrap`, `flatpak`, `podman` (e `crun`, `pasta`) funcionam com os perfis em `enforce` e que o `apparmor.service` sobe (no live ele não roda: `ConditionPathExists=!/rofs/etc/apparmor.d`). O CI só cobre o live; por isso o critério "restrição ativa e Podman por perfil" da spec **fica para a próxima etapa** e entra na lista única de testes em hardware real (#212).

## Testes

| O que | Teste |
|---|---|
| Hook `0250`, lista de pacotes, sonda e boot-test | `tests/iso/containers.bats` (T-DEV-02a a T-DEV-02v e T-DEV-03a), job `tests` |
| Podman roda um contêiner mínimo (sem rede, sem imagem) como usuário comum, `podman build` sem `buildah`, `useradd` dá a faixa | sonda `DANOS-CONTAINERS` no `scripts/boot-test.sh` (BIOS e UEFI), job `boot-test` |
| Rede (`pasta`, ponte), `distrobox list`, `podman info` e user namespaces com perfis | `DANOS-CONTAINERS-DIAG`, só no log |
| Hook roda de verdade na imagem | job `build-iso` |

### Roteiro do dono (VM com a ISO instalada, usuário criado pelo instalador)

O CI não tem internet nas VMs de boot nem usuário do instalador; estes itens ficam para a lista única de testes em hardware real (#212):

```sh
grep "$USER" /etc/subuid /etc/subgid                              # uma linha em cada, 65536 ids
podman run --rm alpine echo ok                                    # T-DEV-02: esperado ok (nome curto, baixa a imagem)
printf 'FROM alpine\nRUN echo ok\n' > Containerfile && podman build -t teste .   # sem buildah
podman network create rede1 && podman run -d --rm --network rede1 --name a alpine sleep 60
podman run --rm --network rede1 alpine ping -c1 a                 # DNS entre contêineres (aardvark-dns)
podman run --rm alpine wget -qO- https://example.com | head -n1   # internet pela rede rootless (pasta)
distrobox create --yes -n teste -i docker.io/library/alpine && distrobox enter teste -- echo ok   # T-DEV-03
cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns        # 0 na base
```

Registre o resultado na #212.
