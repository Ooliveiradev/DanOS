---
key: E4
size: XL
---
**Épico:** {{EE}}
**Requisitos:** RF23
**Dependências:** {{E2}}, {{E1}}

## Problema
Cada desenvolvedor usa linguagens diferentes. Instalar todas na ISO a incha. Pedir que cada um pesquise como instalar Rust, Node ou Java é um atrito que a concorrência já resolve. `danos-dev` deve instalar stacks sob demanda, de forma segura e removível.

## Dados verificados (24.04 e 26.04)
| Stack | Via `apt` | Observações |
|---|---|---|
| Rust | `rustup` (1.26 e 1.27), `rustc` e `cargo` (1.75 e 1.93) | `rustup` evita `curl \| sh` e permite versões novas |
| Node | `nodejs` 18 (24.04), 22 (26.04), `npm` | `nvm` e `fnm` **não existem** no arquivo |
| Go | `golang-go` 1.22 e 1.26 | |
| Java | `default-jdk`, `openjdk-21-jdk`, `openjdk-25-jdk` | |
| Python | `python3` 3.12 e 3.14, `pipx`, `python3-poetry`, `black` | `uv` e `ruff` **não existem** |
| C e C++ | `build-essential`, `clang`, `gdb`, `valgrind` | |
| Docker | `docker.io`, `docker-compose-v2`, `docker-buildx` | ver {{E7}} |
| Gerenciadores multi-versão | `mise`, `asdf`, `sdkman`, `devbox` **não existem** | |

## Escopo
Uma CLI `danos-dev` com catálogo de stacks, instalação isolada e remoção limpa.

## Decisões em aberto (esta issue está marcada para decisão)
1. **Backend por stack:** `apt` (sistema, versão do Ubuntu) ou `distrobox` (contêiner isolado, versão escolhida). Proposta: `apt` por padrão onde a versão basta; `distrobox` quando o usuário pedir uma versão específica.
2. **Fontes externas:** só quando necessário, sempre com URL e hash fixos. **Nada de `curl | sh`**. Registrar cada fonte em `THIRD-PARTY.md`.
3. **Linguagem da CLI:** Python 3 com `tomllib` (disponível nas duas bases, que têm Python 3.12 e 3.14) ou shell. Proposta: Python, pela leitura de catálogo e pelos testes.

## Especificação proposta
- Comandos: `danos-dev list`, `info <stack>`, `install <stack> [--versão X] [--backend apt|distrobox]`, `remove <stack>`, `status`, `doctor`.
- **Catálogo:** arquivos `*.toml` em `/usr/share/danos-dev/stacks/` (nome, descrição, pacotes por backend, tamanho estimado, aviso de segurança). O catálogo é só dados.
- **Privilégios:** para `apt`, usar `pkexec` com ação polkit própria que aceita **apenas** pacotes do catálogo. Nunca executar comandos livres como root.
- **Segurança:** validar que os nomes de pacote vêm do catálogo assinado e instalado pelo sistema, nunca de argumentos livres do usuário.
- **Remoção:** `remove` desfaz exatamente o que `install` fez e informa o espaço recuperado.
- **Idempotência** e saída legível em pt-BR.

## Estado (R31-1)
Implementado em [`docs/danos-dev.md`](../../danos-dev.md): CLI em Python com catálogo TOML, backend `apt` por `pkexec` com ação polkit e ajudante de lista fechada, as 6 stacks e testes sem rede. Decisões tomadas: backend `apt` (versão do Ubuntu) neste PR, `distrobox` em PR seguinte (a opção `--backend` já existe e recusa); escopo sistema para os pacotes do apt e usuário para o toolchain do Rust; CLI em Python e ajudante root em sh; Docker e multiversão fora (E7 e arquivo do Ubuntu). Falta o backend `distrobox` e o spike medido em máquina real.

## Tarefas
- [ ] Spike: instalar Rust por `rustup` do apt e Node por `apt` em usuário novo, medindo tempo e espaço
- [ ] Especificar o formato do catálogo e escrever os 6 primeiros stacks (python, node, go, rust, java, c/c++)
- [ ] CLI com `list`, `info`, `install`, `remove`, `status`
- [ ] Ação polkit e helper restrito
- [ ] Testes automatizados (catálogo inválido, pacote fora do catálogo, remoção)
- [ ] Documentação em `docs/09-guia-usuario.md`
- [ ] Dividir em issues menores após o spike

## Critérios de aceite
- [ ] `danos-dev install rust` e `remove rust` funcionam e deixam o sistema como estava
- [ ] Tentativa de instalar pacote fora do catálogo é recusada
- [ ] Nenhuma etapa baixa e executa script sem hash
