# danos-dev: stacks de desenvolvimento sob demanda

Issue [#56](https://github.com/Ooliveiradev/DanOS/issues/56) (RF23, T-DEV-07). Spec: [`docs/issues/dev/04-e4-danos-dev.md`](issues/dev/04-e4-danos-dev.md).

A ISO traz só a base de desenvolvimento ([dev-base.md](dev-base.md)). Linguagens e ferramentas pesadas vêm do `danos-dev`, na hora em que o usuário pede, e saem com um comando. Nada disso vai na ISO: o `danos-dev` inteiro (comando, ajudante, ação do polkit e catálogo) tem poucos KB.

## Uso

```sh
danos-dev list                  # stacks do catálogo, situação e tamanho estimado
danos-dev info rust             # pacotes, tamanho, avisos
danos-dev install node          # instala (pede a senha de administrador uma vez)
danos-dev install rust --versao 1.80.0
danos-dev status                # o que está instalado
danos-dev remove node           # desfaz o que o install fez e diz o espaço liberado
danos-dev doctor                # confere o danos-dev (catálogo, ajudante, polkit, pkexec)
danos-dev --help
```

| Stack | O que instala (apt do Ubuntu) | Estimativa |
|---|---|---|
| `python` | `python3-poetry`, `black` (o Python 3, pip, venv e pipx já vêm na base) | 45 MB |
| `node` | `nodejs`, `npm` | 150 MB |
| `go` | `golang-go` | 280 MB |
| `rust` | `rustup` e, no usuário, o toolchain `stable` (ou o de `--versao`) | 300 MB |
| `java` | `default-jdk` | 320 MB |
| `cpp` | `clang`, `gdb`, `valgrind` (o `build-essential` e o `cmake` já vêm na base) | 450 MB |

As estimativas são aproximadas (tamanho instalado dos pacotes, sem medir numa VM; a medição está no roteiro abaixo). Quem manda é o catálogo: `danos-dev info <stack>`.

**Fora desta versão.** Docker (issue [#59](https://github.com/Ooliveiradev/DanOS/issues/59)) e gerenciadores multiversão (`mise`, `asdf`, `sdkman`, que não existem no arquivo do Ubuntu). O backend `distrobox` (contêiner com a versão escolhida) está previsto na interface (`--backend apt|distrobox`), mas recusa com mensagem clara; ele entra em um PR seguinte.

## Como funciona

| Etapa | Quem faz | Com que privilégio |
|---|---|---|
| Ler o catálogo, validar, escolher a stack | `/usr/bin/danos-dev` (Python 3, só biblioteca padrão) | usuário |
| Instalar e remover os pacotes do apt | `/usr/lib/danos/danos-dev-apt` (sh), chamado por `pkexec` | root, ação `org.danos.dev.apt` |
| Baixar o toolchain do Rust | `rustup toolchain install` (`/usr/bin/rustup`, pacote do Ubuntu) | usuário, em `~/.rustup` |

### Catálogo

`/usr/share/danos-dev/stacks/*.toml`, um arquivo por stack, só dado, entregue pela ISO (dono root). Formato (`schema = 1`):

```toml
schema = 1
nome = "node"                  # igual ao nome do arquivo; letras minúsculas, números e hífen
descricao = "Node.js e npm, na versão do Ubuntu."
tamanho_estimado_mb = 150
aviso = "..."                  # opcional
[apt]
pacotes = ["nodejs", "npm"]    # UMA linha; de 1 a 20 pacotes; nomes [a-z0-9][a-z0-9+.-]*
[rustup]                       # opcional, só a stack rust
toolchain_padrao = "stable"
```

Chave desconhecida, nome diferente do arquivo, pacote com nome estranho, `pacotes` em várias linhas ou schema diferente de 1 tornam o arquivo inválido: `danos-dev validar [pasta]` aponta o motivo, `list` e `status` o ignoram com aviso e `install` o recusa. O hook `0330` roda `danos-dev validar` na build e a reprova se o catálogo estiver inválido.

### Fronteira de privilégio

O `danos-dev` nunca roda nada como root por conta própria e **nunca passa nome de pacote ao ajudante**. Ele chama `pkexec /usr/lib/danos/danos-dev-apt instalar|remover <stack>`, e a ação do polkit [`org.danos.dev.apt`](../iso/config/includes.chroot/usr/share/polkit-1/actions/org.danos.dev.policy) vale só para esse programa (administrador na sessão ativa e local, `auth_admin_keep`; sessão remota ou inativa não pode). No ajudante, como root:

- só aceita `instalar|remover|listar` e um nome de stack `[a-z0-9-]`; qualquer outra coisa sai com erro antes de tocar no sistema;
- lê os pacotes de `/usr/share/danos-dev/stacks/<stack>.toml`, que precisa ser de root, sem escrita para grupo e outros, e não pode ser link (o diretório também); cada nome é validado de novo;
- roda `apt-get install -y --no-install-recommends <pacotes do catálogo>`, com `PATH` fixo, `umask 022`, sem `ENV` e sem expansão de curingas; as variáveis `DANOS_DEV_*` (só dos testes) são recusadas como root;
- no `remover` lê só o registro de root em `/var/lib/danos-dev/<stack>.estado`, não o catálogo.

Um pacote fora do catálogo é recusado em três lugares: no `danos-dev` (a stack tem de existir no catálogo), no ajudante (nome de stack e de pacote validados) e pela ação do polkit (só o ajudante).

### Instalar e remover

- **Registro.** O `install` guarda em `/var/lib/danos-dev/<stack>.estado` os pacotes que **a instalação acrescentou** (a diferença entre os pacotes instalados antes e depois, dependências incluídas) e o tamanho ocupado.
- **`remove` desfaz exatamente isso.** Remove (`apt-get purge`) só os pacotes do registro. O que já estava no sistema (como o `python3`) fica. Um pacote que outra stack também acrescentou fica. Antes de remover, o ajudante simula (`apt-get -s purge`): se o apt tirasse mais do que a lista (algum programa depende do pacote), **não remove nada** e diz quais seriam. O espaço liberado é a soma do tamanho instalado dos pacotes removidos.
- **Rust.** A instalação do `rustup` do Ubuntu traz `rustup`, `cargo` e `rustc` em `/usr/bin`. O toolchain vem de `rustup toolchain install <versão> --profile minimal --no-self-update` (de `static.rust-lang.org`, e o próprio rustup confere o hash de cada arquivo; não há `curl | sh`) e vai para `~/.rustup`. O `danos-dev` define o padrão (`rustup default`) só se o usuário não tiver um. O `remove rust` desinstala os toolchains que ele instalou (registrados em `~/.local/state/danos-dev/rust.estado`) e apaga `~/.rustup` só se ele não existia antes e nenhum outro toolchain ficou nele. `~/.cargo`, se o usuário criou, não é tocado.
- **Idempotência.** Repetir o `install` não faz nada. Se um passo falhar (o apt, ou a rede no rustup), a stack aparece como `incompleta` no `status` e no `doctor`, e rodar o `install` de novo continua do ponto parado. Repetir o `remove` de algo já removido não faz nada.
- **Vários usuários.** Os pacotes do apt valem para todos; o toolchain do Rust é de cada usuário. Quem remove a stack tira os pacotes do sistema para todos. Em outro usuário, a stack aparece como incompleta até ele rodar danos-dev install rust.
- **Variáveis de teste.** As DANOS_DEV_* só existem para os testes: o ajudante as recusa como root e o comando as recusa junto com o pkexec do sistema.
- **Sem rede no ajudante e no comando.** Só o `apt-get` e o `rustup` falam com a rede. Se o apt não achar um pacote, rode `sudo apt update` e repita.

## Fontes externas

Só o `rustup toolchain install`, de `static.rust-lang.org` (registrada em [THIRD-PARTY.md](../THIRD-PARTY.md)). Nenhuma chave nem repositório novo no sistema, nenhum script baixado e executado. Os pacotes do apt são os do Ubuntu, assinados pelo próprio apt.

## Na ISO

- Arquivos novos: `/usr/bin/danos-dev`, `/usr/lib/danos/danos-dev-apt`, `/usr/share/polkit-1/actions/org.danos.dev.policy` e `/usr/share/danos-dev/stacks/*.toml` (menos de 30 KB juntos). **Nenhum pacote novo** (`iso/packages.lock` não muda) e **nenhuma porta de rede nova**. A ISO continua em cerca de 3,39 GiB (limite 3,5).
- Hook `0330-danos-dev`: confere as peças, acerta as permissões, valida o catálogo, confere a ação do polkit e reprova programa que fale com a rede (T-DEV-07).
- Requer `python3` (já na base, `dev.list.chroot`) e `polkit` (`pkexec`, já no Kubuntu).

## Testes

- `tests/danos-dev/danos-dev.bats` (T-DEV-07a a 07an, job `tests`): roda sem root e sem rede, com dublês de `apt-get`, `dpkg-query`, `pkexec` e `rustup` em `tests/danos-dev/stubs/` e os arquivos reais. Cobre catálogo inválido, stack e pacote fora do catálogo (CLI e ajudante), catálogo adulterado, instalar, repetir, remover só o que foi acrescentado, remoção recusada por dependência, pacote compartilhado, falha do apt, do dpkg-query e do rustup, senha negada, emove rust só no RUSTUP_HOME em que o install criou a pasta,, `--backend` e `--versao`, `doctor`, a ação do polkit e o hook `0330`.

### Roteiro em máquina real (falta a medição; a lista única de hardware real tem o item)

1. Em uma instalação nova ou na ISO live: `danos-dev doctor` (esperado: tudo certo; aviso do Distrobox ausente só se faltar).
2. `danos-dev install node` (a senha é pedida pelo polkit), depois `node --version`, `npm --version`; `danos-dev status`.
3. `danos-dev remove node`; conferir `dpkg -l nodejs npm` (nada) e que o `status` mostra "não instalada". Compare `dpkg-query -W` antes e depois: iguais.
4. `danos-dev install rust`, `rustc --version`, `cargo new teste && cd teste && cargo run`; `danos-dev remove rust`; conferir que `~/.rustup` sumiu.
5. Repetir 2 e 3 para `go`, `java`, `cpp` e `python`, anotando tempo e espaço (`df`) para ajustar `tamanho_estimado_mb` no catálogo.
6. Conferir que, sem internet, o `install rust` termina com a mensagem de rede e o `status` mostra `incompleta`.
7. Conferir que o `rustup` do Ubuntu 26.04 sai de `rustup show active-toolchain` com código diferente de zero sem toolchain (o `danos-dev` define o padrão só nesse caso).
