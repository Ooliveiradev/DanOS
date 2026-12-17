---
key: EE
---
O DanOS deve ser ótimo para quem programa: ferramentas essenciais prontas na primeira instalação, contêineres sem configuração, linguagens sob demanda e um terminal agradável, sem inflar a ISO.

## Definição de pronto do épico
- [ ] Um desenvolvedor recém-instalado roda `git`, compila C, usa Python e abre contêineres rootless sem editar nenhum arquivo.
- [ ] Linguagens pesadas (Rust, Go, Java, Node, Docker) entram sob demanda por `danos-dev`, sem `curl | sh`.
- [ ] O custo em tamanho de cada ferramenta da base está medido e justificado.
- [ ] Guia de desenvolvimento no `docs/09-guia-usuario.md` validado em uma máquina limpa.

## Fatos verificados que moldam este épico
Fonte: índice de pacotes dos Ubuntu 24.04 e 26.04 (tamanhos instalados do 26.04, sem contar dependências).
- **O tamanho pesa:** `buildah` 122 MiB (só *recomendado* pelo `podman`), `docker.io` 131 MiB, `docker-compose-v2` 64 MiB, `docker-buildx` 68 MiB, `valgrind` 83 MiB, `podman` 80 MiB, `cmake` 43 MiB, `gh` 35 MiB, `shellcheck` 22 MiB. A soma proposta para a base ficou em torno de 296 MiB sem o `buildah` e 418 MiB com ele.
- `podman-docker` e `docker.io` **entram em conflito** (um não coexiste com o outro).
- `podman` **recomenda** `passt`, `slirp4netns`, `uidmap` e `dbus-user-session`. Como o build desliga recomendações, esses pacotes precisam ser listados à mão.
- `distrobox` depende de `podman` ou `docker.io`, e de `uidmap`.
- Não existem no arquivo: `mise`, `nvm`, `fnm`, `uv`, `ruff`, `sdkman`, `asdf`, `devbox`. Existe `rustup` (1.26 e 1.27), `pipx`, `podman-compose`, `openjdk-21-jdk` e `openjdk-25-jdk`.
- Versões do 24.04 e do 26.04: Python 3.12 e 3.14, Node 18 e 22, Go 1.22 e 1.26, Rust 1.75 e 1.93.

## Ordem sugerida
{{E1}} base, {{E2}} Podman e Distrobox, {{E3}} shell, {{E5}} Flathub, {{E8}} Git, SSH e GPG, {{E4}} `danos-dev`, {{E7}} Docker, {{E6}} IDEs, {{E9}} contêiner pelo Dolphin.

## Riscos
- Querer "tudo pronto" contradiz "leve". A regra do épico: na ISO só entra o que quase todo desenvolvedor usa e custa pouco. O resto vai para `danos-dev`.
