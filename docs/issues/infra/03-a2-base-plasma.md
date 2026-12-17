---
key: A2
title: Decidir a base do Ubuntu (24.04 ou 26.04) e a versão do Plasma
size: S
---
**Épico:** {{EA}}
**Requisitos:** RF10, RNF01, RNF05

## Problema
O tema do DanOS depende do Plasma 6 ({{C2}}, {{C7}}). A base atual do esqueleto (`noble`, Ubuntu 24.04) entrega o Plasma 5.27. Precisamos fixar a base antes de escrever o tema, para não construir duas vezes.

## Dados verificados no arquivo oficial do Ubuntu
| Item | 24.04 LTS (noble) | 26.04 LTS (resolute) |
|---|---|---|
| `plasma-desktop` | 5.27.12 | **6.6.7** |
| `plasma-discover` | 5.27.12 | 6.6.7 |
| `calamares` | 3.3.5 | 3.3.14 |
| `calamares-settings-kubuntu` | presente | presente (26.04.12) |
| `shim-signed` | 1.58+15.8 | 1.59+15.8 |
| `grub-efi-amd64-signed` | 1.202.5+2.12 | 1.215+2.14 |
| `podman` / `distrobox` | 4.9.3 / 1.7.0 | 5.7.0 / 1.8.2.4 |
| `neovim` | 0.9.5 | 0.11.6 |
| `linux-generic` | 7.0.0-44 (HWE) | 7.0.0-48 |
| `firefox` | transição para Snap | instala o Snap |
| `live-build` | 3.0~a57-1ubuntu49.1 | 3.0~a57-1ubuntu54 |

Fonte: índice `Packages.gz` dos repositórios `noble`, `noble-updates`, `resolute` e `resolute-updates`, consultado durante a especificação. O Ubuntu 26.04.1 LTS foi lançado em 23/04/2026, segundo `changelogs.ubuntu.com/meta-release-lts`.

## Recomendação
**Base 26.04 LTS (`resolute`) com Plasma 6.6.** Motivos: o tema usa as APIs do Plasma 6 e do KWin 6, as ferramentas de dev são mais novas, e o suporte padrão de uma LTS recente dura mais. Backports de Plasma 6 para o 24.04 via PPA não são recomendados: não foram verificados e adicionam uma fonte externa à cadeia de confiança.

Contra: a série 26.04 é mais nova e pode ter menos relatos de problemas. Mitigação: medir RNF01 e rodar a matriz de testes cedo.

## Escopo
- Decidir e registrar a base.
- Atualizar os arquivos que citam `noble` ou "Plasma 5.27".

## Fora de escopo
Escolher a ferramenta de build ({{A11}}).

## Tarefas
- [ ] Confirmar a escolha com o mantenedor (esta issue está marcada como decisão)
- [ ] Atualizar `iso/auto/config`, `docs/01-visao.md`, `docs/03-arquitetura.md`, `docs/09-guia-usuario.md` e `README.md`
- [ ] Remover o aviso "Kubuntu 24.04 traz Plasma 5.27" de `docs/03-arquitetura.md` e registrar a decisão
- [ ] Abrir issue de acompanhamento se alguma dependência de `iso/` não existir na base escolhida

## Critérios de aceite
- [ ] Base fixada em um único lugar (variável do script de build) e citada nos docs
- [ ] Nenhum documento afirma uma versão de Plasma diferente da base escolhida
