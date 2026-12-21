# Pacotes de desenvolvimento base

Issue [#53](https://github.com/Ooliveiradev/DanOS/issues/53) (RF20, T-DEV-01). Spec: [`docs/issues/dev/01-e1-pacotes-base.md`](issues/dev/01-e1-pacotes-base.md).

A ISO traz o mínimo para compilar, escrever scripts e usar o terminal no dia a dia. Linguagens e ferramentas pesadas ficam para o `danos-dev` (#56), instalado sob demanda. A lista é `iso/config/package-lists/dev.list.chroot`; o build instala com `--no-install-recommends`.

## O que entra na ISO

| Grupo | Pacotes | Comandos |
|---|---|---|
| Compilar | `build-essential`, `cmake` | `gcc`, `g++`, `make`, `cmake` |
| Python | `python3`, `python3-pip`, `python3-venv`, `pipx` | `python3`, `pip3`, `python3 -m venv`, `pipx` |
| Rede (só cliente) | `curl`, `wget`, `openssh-client` | `curl`, `wget`, `ssh` |
| Controle de versão e chaves | `git`, `gnupg` | `git`, `gpg` |
| Texto e arquivos | `jq`, `ripgrep`, `fd-find`, `bat`, `fzf`, `zoxide` | `jq`, `rg`, `fd`, `bat`, `fzf`, `zoxide` |
| Terminal | `tmux`, `neovim`, `zsh`, `htop` | `tmux`, `nvim`, `zsh`, `htop` |

Podman, Distrobox e Flatpak já estão na lista (veja [containers.md](containers.md) e [flathub.md](flathub.md)).

Ficam de fora, para o `danos-dev` (#56): `gdb`, `clang`, `valgrind`, `gh`, `shellcheck`, `git-lfs`, `direnv`, `nodejs`, `golang-go`, `rustup` e `default-jdk`. O teste `T-DEV-01j` reprova se algum deles entrar na lista da ISO.

## `fd` e `bat`

No Ubuntu, `fd-find` instala `fdfind` e `bat` instala `batcat` (os nomes `fd` e `bat` pertencem a outros programas do arquivo). O hook `0280-dev-base` cria os links `/usr/local/bin/fd` e `/usr/local/bin/bat`. Como estão no `PATH`, funcionam no bash, no zsh, em scripts e no Konsole sem editar o `~/.bashrc` nem o `~/.zshrc`. O hook não sobrescreve um arquivo que já exista com esse nome: reprova a build. Se um pacote trouxer o próprio `/usr/bin/fd` ou `/usr/bin/bat`, o link não é criado (o `/usr/local/bin` vem antes no `PATH` e esconderia o comando real).

## Sem porta de rede

Nenhum pacote novo abre porta nem instala serviço (`bat`, `fzf`, `zoxide` e `pipx` são programas de linha de comando). A base leva só o **cliente** SSH. O hook reprova a build se existir `sshd` ou se `ssh.service`, `sshd.service` ou `ssh.socket` estiver habilitado.

## Tamanho (limite da ISO: 3,5 GiB; hoje 3,38 GiB)

Tamanho instalado do índice do Ubuntu 26.04 (`resolute` e `resolute-updates`, campo `Installed-Size`), com as dependências que a base pode não ter. É um **limite superior**: `libc6`, `python3` e outras já estão na ISO. O valor real da ISO sai da medição do CI (job `measure`, [medicao.md](medicao.md)).

| Grupo novo | Pacotes e dependências | MiB instalados (limite superior) |
|---|---|---|
| `bat` | `bat` 4,7 + `libgit2-1.9` 1,4 + `libonig5` 0,6 | 6,7 |
| `fzf` | `fzf` | 4,6 |
| `zoxide` | `zoxide` | 1,2 |
| `pipx` | `pipx` 3,5 + `python3-argcomplete` 0,2 + `python3-packaging` 0,3 + `python3-platformdirs` 0,1 + `python3-userpath` e `python3-click` 0,4 | 4,5 |
| **Total** | | **17,0** |

O squashfs comprime isso a cerca de um terço, então o acréscimo na ISO deve ficar em poucos MiB (bem abaixo do teto de 50 MiB combinado para este PR). O resto da lista (`git`, `build-essential`, `cmake`, `curl`, `jq`, `ripgrep`, `fd-find`, `tmux`, `neovim`, `zsh`, `htop`) já estava na ISO.

## O que o hook `0280-dev-base` confere

Reprova a build, com mensagem em pt-BR, se:

- faltar um executável da base (`git`, `gcc`, `g++`, `make`, `cmake`, `python3`, `pip3`, `pipx`, `curl`, `wget`, `jq`, `rg`, `fdfind`, `batcat`, `fzf`, `zoxide`, `tmux`, `nvim`, `zsh`, `htop`, `ssh`, `gpg`);
- faltar o módulo `venv` do Python (`python3-venv`; `ensurepip` do `python3.X-venv`);
- existir o `sshd` ou o SSH estiver habilitado como serviço;
- `/usr/local/bin/fd` ou `/usr/local/bin/bat` já existir e não for o link esperado.

## Testes

| O que | Onde |
|---|---|
| Hook `0280`, lista de pacotes e ferramentas pesadas fora da lista (T-DEV-01a a T-DEV-01l) | `tests/iso/dev-base.bats`, job `tests` |
| Cada pacote da lista existe no Ubuntu 26.04 | `scripts/check-packages.sh` (T-ISO-01), job `debs` do `build-iso` |
| A imagem final tem os executáveis | hook `0280` na build da ISO (reprova a build), job `build` |

O que só um humano confere em hardware real não existe aqui: nada desta issue depende de firmware ou de máquina física.
