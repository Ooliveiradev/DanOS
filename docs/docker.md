# Compatibilidade com Docker

Issue [#59](https://github.com/Ooliveiradev/DanOS/issues/59) (RF21). Épico E7 em [`docs/issues/backlog.json`](issues/backlog.json). Base: [containers.md](containers.md) (Podman rootless e Distrobox) e [firewall.md](firewall.md).

Muitos projetos e tutoriais assumem `docker` e `docker compose`. O DanOS tem dois modos, e **só um vale por vez** (o `podman-docker` e o `docker.io` conflitam no apt):

| Modo | O que o usuário tem | Custo na ISO |
|---|---|---|
| **A. Podman com compatibilidade** (padrão) | `docker` é o Podman (`podman-docker`), `docker compose` roda sobre o `podman-compose`. Sem daemon, sem root, sem grupo especial. | 2 pacotes pequenos |
| **B. Docker Engine** (sob demanda) | O daemon do Docker, `docker compose` e `buildx` oficiais do Ubuntu. | 0 (cerca de 262 MiB baixados na troca) |

## Modo A (padrão)

```sh
docker run --rm alpine echo ok       # é o podman run
docker compose up                    # podman compose, que chama o podman-compose
docker build -t meu-app .            # é o podman build
```

- O pacote `podman-docker` instala `/usr/bin/docker` como o Podman. O hook `0340` cria `/etc/containers/nodocker` para o comando não escrever "Emulate Docker CLI using podman" a cada uso.
- O `docker compose` não é o plugin do Docker: o Podman chama um provedor externo, o `podman-compose` (Python, versão 1.5.0 no Ubuntu 26.04). O `docker-compose` antigo em Python não existe no 26.04. Para silenciar o aviso "Executing external compose provider", crie `~/.config/containers/containers.conf` com `[engine]` e `compose_warning_logs=false`.
- Exemplo de projeto com banco e aplicação: [`docs/exemplos/docker-compose/compose.yaml`](exemplos/docker-compose/compose.yaml). Precisa de internet para baixar as imagens; o CI não tem.

### Diferenças em relação ao Docker

| Assunto | Docker Engine | Podman com compatibilidade |
|---|---|---|
| Daemon | `dockerd` como root, sempre ligado | Sem daemon; cada comando é um processo seu |
| Privilégio | Quem usa o `docker` é root na prática | Rootless: o contêiner roda com o seu usuário (user namespaces, `/etc/subuid`) |
| `docker.sock` | `/run/docker.sock`, ligado | **Desligado.** Ligue o do seu usuário: `systemctl --user enable --now podman.socket` e `export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock` |
| Rede | Ponte `docker0`, iptables | `pasta` (rede rootless) ou ponte do `netavark`; portas abaixo de 1024 não abrem sem `sysctl net.ipv4.ip_unprivileged_port_start=80` |
| `host.docker.internal` | Só com `--add-host=host.docker.internal:host-gateway` | O Podman define `host.containers.internal`; para o nome do Docker, use o mesmo `--add-host` |
| Volumes | Dono root dentro do volume | O uid do contêiner é mapeado: use `:U` (`-v dados:/dados:U`) ou `--userns=keep-id` quando o arquivo é do seu usuário; em disco com SELinux/AppArmor use `:z` |
| Ferramentas que exigem o daemon (Testcontainers, `docker-py`, IDEs) | Funcionam | Funcionam com o `podman.socket` do usuário e `DOCKER_HOST`; o Testcontainers pede também `TESTCONTAINERS_RYUK_DISABLED=true` em alguns casos |
| Imagens | Registro padrão `docker.io` | Nomes curtos só para `alpine`, `debian` e `ubuntu` (veja containers.md); outros nomes pedem o registro por extenso |
| `docker compose` | Plugin oficial (`docker-compose-v2`) | `podman-compose`, que cobre o essencial; recursos novos do Compose Specification podem faltar |
| Swarm, `docker stats` completo, `docker plugin` | Sim | Não |

## Modo B: Docker Engine sob demanda

```sh
danos-docker status        # modo=podman ou modo=docker
danos-docker enable        # mostra o aviso, pede confirmação e a senha do administrador
danos-docker disable       # volta ao modo A
```

O `danos-docker` segue o padrão dos auxiliares root do `danos-privacy-disable` (#142) e do `danos-auto-seguranca` (#26): programa sem privilégio, helper root `/usr/lib/danos/danos-docker-helper` com lista fechada de comandos (`status`, `enable`, `disable`), chamado pelo `pkexec`, com a ação do polkit `org.danos.docker.alterar` (`allow_any` e `allow_inactive` negados; só `allow_active` pede a senha, sempre, `auth_admin`). O usuário que entra no grupo vem do `PKEXEC_UID`, nunca de argumento. Quando o `danos-dev` (#56, ainda não entregue) tiver `install docker`, ele deve chamar `danos-docker enable --sim` depois de mostrar o aviso abaixo ao usuário.

### O que o `enable` faz

1. Recusa se o Docker oficial (`docker-ce`, `containerd.io`) estiver instalado, ou se os pacotes estiverem num estado misto.
2. Grava `/etc/docker/daemon.json` com `{"ip": "127.0.0.1"}` (veja Firewall). Se o arquivo já existe, o `enable` **acrescenta só a chave `ip`** e mantém todas as outras, de forma atômica (arquivo temporário na mesma pasta e `rename`; o modo do arquivo é mantido). Se o arquivo já define `ip`, não o altera e avisa; se não for um objeto JSON válido, recusa **antes** do apt, sem alterar nada.
3. Roda **uma transação do apt**: `apt-get install docker.io docker-compose-v2 docker-buildx podman-docker-`. Ou os pacotes novos entram e o `podman-docker` sai, ou nada muda (se o apt falhar, o `daemon.json` criado é removido, ou o `ip` acrescentado é tirado).
4. Se `/run/docker.sock` ainda for o link que o `podman-docker` deixa para o soquete do Podman (o link sobrevive à remoção do pacote até o próximo boot), remove o link e reinicia o `docker.socket`: o Docker e o Podman não disputam o mesmo caminho.
5. Adiciona o usuário ao grupo `docker` (se ainda não estava) e guarda quem foi em `/var/lib/danos/docker-modo`. É preciso sair e entrar na sessão (ou `newgrp docker`).

O `disable` faz a transação inversa (`podman-docker` volta, `docker.io`, `docker-compose-v2` e `docker-buildx` saem), tira do grupo só quem o `enable` adicionou e apaga o `daemon.json` só se ele ainda for o que o `enable` gravou (se o `enable` só acrescentou o `ip` a um arquivo seu, o `disable` tira só essa chave e preserva as outras). As imagens e os volumes em `/var/lib/docker` ficam; para apagar: `sudo rm -rf /var/lib/docker`. O `podman-compose` continua instalado nos dois modos.

### Docker e Podman no mesmo computador

Só um dos dois responde pelo comando `docker` e pelo `/run/docker.sock`. Se no modo A você ligou o soquete do Podman (`systemctl --user enable --now podman.socket` e `export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/podman/podman.sock`), desfaça antes do `enable`: `systemctl --user disable --now podman.socket` e `unset DOCKER_HOST` (e tire o `export` do `~/.profile`). Com `DOCKER_HOST` definido o `docker` do Docker Engine continuaria falando com o Podman; o `danos-docker enable` avisa quando a variável está definida.

### Aviso do grupo `docker` (texto mostrado antes de pedir a senha)

> **ATENÇÃO:** quem está no grupo `docker` tem, na prática, privilégio de root neste computador. O Docker Engine roda como root, e qualquer membro do grupo consegue montar o disco inteiro dentro de um contêiner (`docker run -v /:/host ...`) e ler ou alterar qualquer arquivo, sem senha. Programa malicioso rodando como o seu usuário ganha o mesmo poder.
>
> Alternativa sem esse risco: o Podman rootless (modo A), que aceita os mesmos comandos `docker`. O Docker também tem um modo rootless próprio (`dockerd-rootless-setuptool.sh`, pacote `docker-ce-rootless-extras` do repositório oficial da Docker), que o DanOS não instala.

O `enable` mostra o texto completo (incluindo a linha de rede abaixo), pede que o usuário digite `sim` e só então chama o `pkexec`.

### Firewall (ufw)

O Docker escreve no `iptables` por conta própria, antes das regras do `ufw`, e **passa por cima do firewall**: `docker run -p 8080:80` abriria a porta 8080 para a rede inteira mesmo com a entrada negada ([firewall.md](firewall.md)). Para o DanOS não perder a proteção sem o usuário saber, o `enable` grava `"ip": "127.0.0.1"` no `daemon.json`: **`-p 8080:80` publica só em `127.0.0.1`**. Esse é um desvio do padrão do Docker (que publica em `0.0.0.0`).

Para publicar de propósito para a rede (outros computadores acessam), diga o endereço: `docker run -p 0.0.0.0:8080:80 ...` ou `ports: ["0.0.0.0:8080:80"]` no `compose.yaml`. **O `ufw` não barra essa porta** (e a regra `ufw allow` não é necessária). Para barrar mesmo assim, use a cadeia `DOCKER-USER` do iptables. Apague o `daemon.json` para voltar ao padrão do Docker.

A saída dos contêineres para a internet (NAT) continua funcionando: o Docker cuida do encaminhamento da própria ponte; o `ufw` não precisa de regra `route`. Isso depende da VM instalada e está no roteiro abaixo.

## Pacotes na ISO e tamanho

| Pacote | Para quê | Tamanho instalado |
|---|---|---|
| `podman-docker` | `/usr/bin/docker` como o Podman, página de manual | poucos kB |
| `podman-compose` | Provedor do `docker compose` (Python puro; `python3-yaml` e `python3-dotenv` vêm por dependência) | algumas centenas de kB com o `python3-dotenv` |

Fora da ISO: `docker.io` (131 MiB), `docker-compose-v2` (64 MiB) e `docker-buildx` (68 MiB), cerca de 262 MiB só dos pacotes diretos; o Docker Engine é sempre baixado na troca e precisa de internet.

Nenhuma porta de rede nova: os dois pacotes não trazem serviço. O Docker Engine (modo B) abre só o soquete Unix `/run/docker.sock` (grupo `docker`), nenhuma porta TCP.

### Medição

Job `measure` do PR #231 (head 760e056): ISO de 3.635.765.248 bytes, **3,39 GiB**, +0% contra a `main` (limite 3,5 GiB). Os dois pacotes mais `python3-dotenv` (dependência do `podman-compose`; `python3-yaml` já estava) somam poucas centenas de kB. Sem pacote que abra porta: a sonda `DANOS-FIREWALL` e o hook `0175` seguem valendo no boot-test.

## O que o hook `0340-docker-compat` confere

Reprova a build se:

- `/usr/bin/docker` não existir ou não for o Podman;
- faltar o `podman-compose`, ou existir o `dockerd` (o Docker Engine não vai na ISO);
- `docker.socket`, `docker.service`, `containerd.service` ou algum `podman*.socket` estiver habilitado;
- faltar o `danos-docker`, o helper, a ação do polkit, o aviso do grupo `docker`, a linha de como publicar para a rede, ou o helper tiver comando além de `status`, `enable` e `disable`, não ler o usuário do `PKEXEC_UID` ou não fixar o `PATH` e limpar `ENV`, `BASH_ENV` e `CDPATH`;
- o polkit não negar `allow_any` e `allow_inactive`, ou `allow_active` não for `auth_admin`.

## Testes

| O que | Teste |
|---|---|
| Hook `0340`, lista de pacotes, `danos-docker` e helper (troca A para B e volta, apt que falha, grupo, `daemon.json`, lista fechada, polkit) | `tests/iso/docker.bats` (T-DOCKER-01 a 29), job `tests` |
| `docker run` de um contêiner mínimo sem rede, como usuário comum, e `docker compose version` | sonda `DANOS-CONTAINERS` (`docker=ok compose=ok`) no `scripts/boot-test.sh` (BIOS e UEFI), job `boot-test` |
| `docker compose up` de um projeto de dois serviços sobre a imagem local | `DANOS-CONTAINERS-DIAG compose_up=` (só no log) |
| Hook roda de verdade na imagem | job `build-iso` |

### Roteiro do dono (VM com a ISO instalada, com internet)

O CI não tem internet nas VMs de boot nem o apt do Ubuntu na VM, então a troca real fica para a lista única de testes em hardware real (#212):

```sh
docker run --rm hello-world                                       # modo A, usuário novo: esperado "Hello from Docker!"
cd docs/exemplos/docker-compose && docker compose up -d && docker compose ps && curl -s localhost:8080 | head -n 3; docker compose down
danos-docker status                                               # modo=podman
danos-docker enable                                               # aviso, "sim", senha; depois saia da sessão e entre de novo
docker version && docker compose version && docker buildx version # os do Docker
id | grep docker                                                  # grupo docker
ls -l /run/docker.sock; docker version | grep -A1 Server          # soquete de verdade (s), nao link para o Podman; servidor e o Docker Engine
echo "DOCKER_HOST=[$DOCKER_HOST]"                                  # vazio
dpkg -l podman-docker | grep ^ii; echo $?                         # 1: removido
docker run --rm -d -p 8080:80 --name web nginx && ss -tln | grep 8080   # só 127.0.0.1:8080
curl -s http://IP-DESTE-PC:8080 -m 3; echo $?                      # de OUTRO computador: sem resposta (porta só em localhost)
docker run --rm alpine wget -qO- https://example.com | head -n1   # saída dos contêineres pela ufw + FORWARD
sudo ufw status verbose                                           # continua ativo
danos-docker disable && docker run --rm hello-world               # volta ao modo A, o grupo docker sai
ls -l /run/docker.sock; docker version | head -n 3                 # sem soquete do Docker; docker e o do Podman
# daemon.json do usuario: repita enable e disable com {"debug": true} em /etc/docker/daemon.json (o ip entra e sai, debug fica)
```

Registre o resultado na #212.
