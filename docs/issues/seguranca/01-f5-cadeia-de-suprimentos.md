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

## Pendente imediato: PRs do Dependabot
Os PRs #91 (`fsfe/reuse-action` 5 para 6), #92 (`actions/upload-artifact` 4 para 7) e #93 (`actions/checkout` 4 para 7) saltam versões **maiores**. Para cada um:
1. Ler as notas de versão e listar mudanças incompatíveis (versão do Node das actions, formato de artefatos, comportamento de `persist-credentials`).
2. Conferir que o SHA do commit corresponde à tag oficial.
3. Confirmar que o CI passa e que o comportamento dos workflows não mudou.
4. Mesclar um por vez, ou fechar com justificativa.

## Especificação (rotina)
- Dependabot semanal para `github-actions` (já configurado). Agrupar atualizações menores e revisar as maiores à mão.
- Toda action nova entra na lista de permitidas **depois** de revisão e fixada por SHA.
- Downloads externos no build (chaves, binários) exigem hash ou impressão digital verificada no script.
- Imagem base de contêiner fixada por *digest* ({{A10}}).
- Revisão trimestral das permissões de tokens, ambientes e segredos.
- `gitleaks` (existe nas duas bases) como verificação local opcional antes de PRs. O GitHub já faz scanning de segredos.

## Tarefas
- [ ] Triar e resolver os PRs #91, #92 e #93 conforme o roteiro
- [ ] Configurar agrupamento de atualizações no `dependabot.yml`
- [ ] Documentar a política de actions e downloads em `CONTRIBUTING.md`
- [ ] Revisão inicial de permissões e segredos do repositório
- [ ] Auditar workflows por injeção de comando (nenhum dado de evento interpolado em `run:` sem passar por `env:`)

## Critérios de aceite
- [ ] Nenhum PR do Dependabot pendente sem decisão registrada
- [ ] Todas as actions fixadas por SHA e na lista de permitidas
- [ ] Nenhum `run:` interpola `${{ github.event... }}` diretamente
