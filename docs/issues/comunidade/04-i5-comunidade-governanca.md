---
key: I5
size: S
---
**Épico:** {{EI}}
**Dependências:** nenhuma

## Problema
Quem quer ajudar precisa saber onde conversar, como decisões são tomadas e como se tornar mantenedor. Hoje as Discussões do GitHub estão desligadas e não há documento de governança. Esta issue está marcada para decisão.

## Opções de canal
| Canal | Prós | Contras |
|---|---|---|
| **GitHub Discussions** | No mesmo lugar do código, pesquisável, sem conta extra, moderação integrada | Menos informal que chat |
| Matrix | Aberto e federado, bom para chat em tempo real | Exige moderação e uma sala ativa |
| Discord | Muito usado por jogadores e jovens | Fechado, não indexável |
| Fórum próprio | Controle total | Custo de manutenção e segurança |

**Proposta inicial:** ligar o GitHub Discussions agora (custo zero) e avaliar Matrix quando houver tração.

## Governança
Documento `GOVERNANCE.md` com:
- **Modelo inicial:** ditador benevolente (o mantenedor decide), com decisões de arquitetura registradas em ADRs (`docs/decisoes/`).
- **Como mudar o rumo:** qualquer pessoa propõe por issue ou PR. Mudanças grandes exigem ADR.
- **Como virar mantenedor:** critérios objetivos (contribuições contínuas e de qualidade, revisão de PRs, adesão ao Código de Conduta) e processo (convite do mantenedor, período de teste).
- **Saída e continuidade:** o que acontece se o mantenedor sumir (por exemplo, indicar um segundo administrador do repositório).
- **Código de Conduta:** atualizar o contato de denúncia, hoje genérico.
- **Conflito de interesse:** doações e patrocínios não compram decisões técnicas (se houver).

## Tarefas
- [ ] Decidir o canal e ligá-lo (Discussions primeiro)
- [ ] Escrever `GOVERNANCE.md`
- [ ] Atualizar `CODE_OF_CONDUCT.md` com um canal de denúncia explícito
- [ ] Atualizar README e `CONTRIBUTING.md` com o canal

## Critérios de aceite
- [ ] Canal ativo e documentado
- [ ] `GOVERNANCE.md` publicado
- [ ] Contato de conduta definido e conferido
