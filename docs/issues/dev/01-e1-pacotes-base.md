---
key: E1
size: M
---
**Épico:** {{EE}}
**Requisitos:** RF20
**Dependências:** {{A1}}

## Problema
`dev.list.chroot` foi escrita de memória. É preciso validar cada pacote, medir o custo e decidir o que fica na ISO e o que vira sob demanda.

## Dados verificados (tamanho instalado do 26.04, pacote direto, sem dependências)
| Pacote | MiB | | Pacote | MiB |
|---|---|---|---|---|
| `git` | 24,7 | | `neovim` | 8,9 |
| `cmake` | 42,9 | | `ripgrep` | 5,1 |
| `python3-pip` | 9,9 | | `fd-find` | 3,5 |
| `gh` | 35,4 | | `bat` | 4,7 |
| `shellcheck` | 22,3 | | `fzf` | 4,6 |
| `git-lfs` | 12,8 | | `zsh` | 2,4 |
| `direnv` | 7,9 | | `tmux` | 1,2 |
| `valgrind` | 83,0 | | `gdb` | 11,5 |

`build-essential`, `clang`, `rustc`, `cargo` e `default-jdk` são metapacotes: o peso real está nas dependências, que precisam ser medidas no build.

## Proposta de base (a confirmar na primeira ISO)
Na ISO: `git`, `build-essential`, `cmake`, `python3`, `python3-pip`, `python3-venv`, `pipx`, `curl`, `wget`, `jq`, `ripgrep`, `fd-find`, `bat`, `fzf`, `zoxide`, `tmux`, `neovim`, `zsh`, `htop`, `openssh-client`, `gnupg`.
Sob demanda ({{E4}}): `gdb`, `clang`, `valgrind`, `gh`, `shellcheck`, `git-lfs`, `direnv`, `nodejs`, `golang-go`, `rustup`, `default-jdk`.
`cmake` (43 MiB) está na base por causa do RF20. Se o orçamento de {{H4}} apertar, mover para sob demanda e atualizar o RF20.

## Especificação
- **Nomes dos executáveis:** em Debian e Ubuntu, `fd-find` instala o comando `fdfind`, e `bat` costuma instalar `batcat`. **Confirmar** na imagem e criar *aliases* no `zsh` e no `bash` (`fd`, `bat`).
- **Sem recomendações:** como o build usa `--apt-recommends false`, conferir as dependências de cada ferramenta (por exemplo, `neovim` sem provedores opcionais).
- **Versões:** as de cada base são as do Ubuntu. Quem precisar de versão mais nova usa {{E4}} ou contêiner.
- **Licenças:** registrar em `THIRD-PARTY.md` os pacotes com licença incomum, se houver.

## Tarefas
- [ ] Validar a lista com `scripts/check-packages.sh` ({{A1}})
- [ ] Medir o tamanho real do conjunto (com dependências) e registrar
- [ ] Confirmar os nomes dos executáveis e criar os aliases
- [ ] Teste T-DEV-01 automatizado no CI
- [ ] Atualizar `docs/09-guia-usuario.md`

## Critérios de aceite
- [ ] T-DEV-01 passa na ISO
- [ ] O tamanho do conjunto e de cada item pesado está na issue
- [ ] Nenhum pacote da lista falha na instalação
