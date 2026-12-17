---
key: I2
size: L
---
**Épico:** {{EI}}
**Requisitos:** RNF07
**Dependências:** {{I1}}

## Problema
O DanOS é bilíngue (pt-BR e en-US), mas toda a documentação está só em português. Traduzir sem processo gera dois conjuntos de texto que divergem com o tempo.

## Dados verificados
`po4a` existe nas duas bases (0.69 e 0.73) e permite manter traduções de documentos Markdown em arquivos `.po`. `mkdocs` e `hugo` existem e têm suporte a múltiplos idiomas ({{I6}}).

## Opções
| Opção | Prós | Contras |
|---|---|---|
| **A. Arquivos espelhados** (`docs/en/*.md`) com marcador do commit de origem | Simples, qualquer pessoa edita | Pode ficar defasado sem ninguém notar |
| B. `po4a` com arquivos `.po` | Mostra o que mudou e o que falta traduzir | Curva de aprendizado, edição menos amigável |

**Proposta:** começar por A, com um **verificador no CI** que alerta quando o original mudou depois da tradução, e avaliar B se o volume crescer.

## Escopo
1. Estrutura `docs/en/` espelhando `docs/`.
2. Traduzir primeiro: `README.md`, `docs/09-guia-usuario.md`, `CONTRIBUTING.md`, `SECURITY.md`.
3. Verificador de defasagem no CI.

## Especificação
- Cada arquivo traduzido começa com um comentário `<!-- source: <caminho> @ <hash do commit> -->`.
- Script `scripts/check-translations.sh` compara o hash do marcador com o último commit do original e lista as defasagens.
- Texto neutro e técnico, sem tradução literal de expressões. Termos do projeto padronizados em um glossário `docs/glossario-pt-en.md`.
- Strings do sistema (instalador, aplicativos) seguem o processo do Calamares e do Qt ({{B5}}, {{D1}}), separado desta issue.

## Tarefas
- [ ] Estrutura de pastas e glossário bilíngue
- [ ] Tradução dos 4 documentos principais
- [ ] Verificador de defasagem e job no CI (alerta, não bloqueia)
- [ ] Atualizar `CONTRIBUTING.md` com a regra de manter as duas versões

## Critérios de aceite
- [ ] README e guia do usuário em inglês, revisados por pessoa nativa ou fluente
- [ ] CI sinaliza traduções defasadas
