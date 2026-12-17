---
key: F5
size: M
---
**Épico:** {{EF}}
**Dependências:** nenhuma (começa já)

## Problema
O CI controla o que vai dentro da ISO. Se uma dependência do CI for comprometida, a ISO sai comprometida. Parte do trabalho já foi feita no PR #90; faltam a manutenção contínua e o que o Dependabot trouxe.

## Já feito
Permissões `contents: read`, actions fixadas por SHA, `persist-credentials: false`, lista de actions permitidas (do GitHub e `fsfe/reuse-action`), aprovação manual para PRs de colaboradores externos, secret scanning com *push protection*.

## Política de atualização (decidida)
Na auditoria dos workflows, os 3 primeiros PRs do Dependabot foram avaliados um a um com evidências:
- `actions/checkout` 4 para 7.0.1 **aceito**: todo run mostrava o aviso "Node.js 20 is deprecated … forced to run on Node.js 24", e a descontinuação do Node 20 nos runners estava marcada para 23/09/2026 (fonte: aviso de mudança do GitHub, atualizado em agosto de 2026). A v7.0.1 declara `using: node24`, o SHA conferiu com a tag oficial e o run dela ficou sem avisos.
- `actions/upload-artifact` 4 para 7 **fechado**: o `build-iso` falha antes do upload. Reavaliar quando {{A1}} fizer a build passar.
- `fsfe/reuse-action` 5 para 6 **fechado**: sem aviso, sem vulnerabilidade, sem ganho.

Por isso o `dependabot.yml` agora desliga as atualizações de **versão** (`open-pull-requests-limit: 0`) e mantém as de **segurança**, que têm limite próprio e fixo. A regra completa está em `CONTRIBUTING.md`, seção "CI e dependências".

## Especificação (rotina)
- Dependabot **só de segurança** (decidido acima). Sem PRs de versão.
- Revisão manual trimestral das anotações de aviso dos runs (aba Actions), para decidir se alguma action precisa de atualização por motivo concreto.
- Toda action nova entra na lista de permitidas **depois** de revisão e fixada por SHA.
- Downloads externos no build (chaves, binários) exigem hash ou impressão digital verificada no script.
- Imagem base de contêiner fixada por *digest* ({{A10}}).
- Revisão trimestral das permissões de tokens, ambientes e segredos.
- `gitleaks` (existe nas duas bases) como verificação local opcional antes de PRs. O GitHub já faz scanning de segredos.

## Tarefas
- [x] Triar os PRs #91, #92 e #93 com evidências (feito: #93 aceito, #91 e #92 fechados)
- [x] Desligar atualizações de versão do Dependabot e documentar a política em `CONTRIBUTING.md`
- [ ] Primeira revisão trimestral de avisos nos runs (agendar)
- [ ] Revisão inicial de permissões e segredos do repositório
- [ ] Auditar workflows por injeção de comando (nenhum dado de evento interpolado em `run:` sem passar por `env:`)

## Critérios de aceite
- [ ] Nenhum PR de atualização de versão do Dependabot aberto, e atualizações de segurança ativas (verificar em Configurações > Segurança)
- [ ] Todas as actions fixadas por SHA e na lista de permitidas
- [ ] Nenhum `run:` interpola `${{ github.event... }}` diretamente
