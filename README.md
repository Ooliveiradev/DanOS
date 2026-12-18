# DanOS

[![lint](https://github.com/Ooliveiradev/DanOS/actions/workflows/lint.yml/badge.svg)](https://github.com/Ooliveiradev/DanOS/actions/workflows/lint.yml)
[![build-iso](https://github.com/Ooliveiradev/DanOS/actions/workflows/build.yml/badge.svg)](https://github.com/Ooliveiradev/DanOS/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/code-MIT-blue.svg)](LICENSE)
[![Art: CC BY-SA 4.0](https://img.shields.io/badge/art-CC%20BY--SA%204.0-lightgrey.svg)](LICENSES/CC-BY-SA-4.0.txt)
[![REUSE status](https://api.reuse.software/badge/github.com/Ooliveiradev/DanOS)](https://api.reuse.software/info/github.com/Ooliveiradev/DanOS)

Distribuição Linux de desktop baseada em **Ubuntu LTS**, com **KDE Plasma**, visual de **vidro fosco** e foco em quem desenvolve software. Leve, bonita e compatível com o hardware que você já tem.

> **Status: pré-alfa.** Existem a especificação e o esqueleto da ISO. Nenhuma ISO foi gerada ainda, então não há o que baixar. Acompanhe o progresso em [Issues](https://github.com/Ooliveiradev/DanOS/issues) e nos [milestones](https://github.com/Ooliveiradev/DanOS/milestones).

## Objetivos
- **Leve:** menos de 700 MiB de RAM em repouso após o login.
- **Bonito:** vidro fosco por padrão, com tema claro, escuro e opção de desligar o efeito.
- **Pronto para desenvolver:** git, compiladores, Podman, Distrobox e Flatpak desde a instalação.
- **Compatível:** base Ubuntu, com drivers NVIDIA, AMD e Intel e repositórios amplos.
- **Sem Snap e sem telemetria.**

## Aparência
```sh
danos-appearance dark | light     # tema escuro ou claro
danos-appearance blur on | off    # liga ou desliga o vidro fosco
```
Um app gráfico de Aparência está planejado para a v0.2.

## Gerar a ISO
A ISO é gerada pelo workflow `build-iso` no GitHub Actions (remasteriza a ISO oficial do Kubuntu 26.04.1). A build é pesada e não deve rodar na máquina de quem contribui.

```sh
DANOS_ALLOW_LOCAL=1 ./scripts/build-iso.sh   # só se precisar; saída em .build/danos-*.iso
```

## Roadmap
| Versão | Foco |
|---|---|
| v0.1 | ISO live com Plasma, instalador, tema claro/escuro com vidro fosco, ferramentas de dev. |
| v0.2 | App de Aparência, arte própria, Secure Boot, LUKS, drivers NVIDIA automáticos, `danos-dev`. |
| v0.3 | Snapshots Btrfs, metas de desempenho, ARM64 experimental. |
| v1.0 | Release estável com documentação e releases assinadas. |
| Futuro | Dual boot opcional com Windows ([issue](docs/issues/0001-dual-boot-windows.md)). |

Detalhes em [docs/04-roadmap.md](docs/04-roadmap.md).

## Estrutura
| Pasta | Conteúdo |
|---|---|
| `iso/` | Configuração da remasterização (base, pacotes, arquivos, hooks). |
| `scripts/` | Automação de build. |
| `artwork/` | Arte própria (CC BY-SA 4.0). |
| `docs/` | Especificações e guias. |

## Acompanhamento
O progresso fica na issue fixada [Tracker de progresso](https://github.com/Ooliveiradev/DanOS/issues/110), com avanço por milestone e épico. As especificações de cada issue estão em [docs/issues/](docs/issues/README.md).

## Hardware testado
Veja a [matriz de hardware testado](docs/hardware.md) e conte como o DanOS funcionou na sua máquina.

## Documentação
Índice completo em [docs/README.md](docs/README.md).

## Contribuindo
Leia [CONTRIBUTING.md](CONTRIBUTING.md) e o [Código de Conduta](CODE_OF_CONDUCT.md). Procure issues com o rótulo `good first issue`. Falhas de segurança: veja [SECURITY.md](SECURITY.md).

## Licença
Código sob MIT ([LICENSE](LICENSE)). Arte sob CC BY-SA 4.0 (`artwork/`). Pacotes de terceiros mantêm suas licenças ([THIRD-PARTY.md](THIRD-PARTY.md)). Marcas em [TRADEMARKS.md](TRADEMARKS.md).

DanOS é baseado em Ubuntu, mas não é afiliado à Canonical.
