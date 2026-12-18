---
key: CF03
parent: ECF
title: CI de build dos KCMs em contêiner ubuntu:26.04 com pacotes -dev fixados
labels: type: feature | area: ci | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RNF05, RNF08
**Dependências:** {{CF02}}

## Problema
O build dos KCMs precisa de pacotes de desenvolvimento do KF6 e do Qt 6 que não existem nos runners `ubuntu-24.04` do CI atual (`.github/workflows/tests.yml`). Sem um ambiente do 26.04, o CI compilaria contra Qt 5/KF5 ou contra versões diferentes das da ISO.

## Dados verificados
- Os workflows atuais usam `runs-on: ubuntu-24.04` (`.github/workflows/tests.yml`). Os pacotes `-dev` do KF6 6.24 existem no `resolute` (índice `universe`, 2026-12-17). Pelo menos `libkirigami-dev` e `libplasma-dev` só existem no 26.04, e não no 24.04 (`docs/decisoes/0003-base-ubuntu-e-plasma.md`); os demais `-dev` do KF6 no `noble` **não foram verificados**.
- `scripts/audit-workflows.sh` reprova action sem SHA, workflow sem `permissions:`, checkout sem `persist-credentials: false` e `${{ }}` em `run:` (job `workflows` no `lint`).
- **A confirmar:** se a imagem `ubuntu:26.04` está disponível no registro usado pelo CI e como fixá-la por *digest* (o nome da tag e o digest serão conferidos no momento da implementação).
- **A confirmar:** se o `resolute-updates` (Plasma/KF em 6.6.7) muda a ABI usada pelos KCMs. O teste em `-updates` da issue serve para isso.

## Escopo
Workflow `settings` que compila o `danos-settings`, roda `lintian` e `reuse lint` e publica o `.deb` como artefato, dentro de um contêiner `ubuntu:26.04`.

## Fora de escopo
Testes em sessão gráfica ({{CF04}}). Publicação em repositório apt ({{A8}}).

## Especificação
- Job no contêiner `ubuntu:26.04`, fixado por digest. O job instala só `Build-Depends` do `debian/control`, nada além.
- **Duas execuções:** `resolute` (release) e `resolute` com `-updates` habilitado. A segunda não bloqueia o merge no começo (`continue-on-error`), mas o resultado aparece no resumo do job. Promover a obrigatória depois de estável.
- Disparo: `pull_request` e `push` em `main`, restritos a `settings/**`, `packages/danos-settings/**` e ao próprio workflow.
- Segurança: `permissions: contents: read`, `persist-credentials: false`, actions fixadas por SHA, sem `${{ }}` em `run:` (o job `workflows` do `lint` valida).
- Artefato: `.deb` com retenção de 14 dias, como o workflow `build-iso`.
- Sem telemetria e sem download além dos pacotes do arquivo Ubuntu.

## Tarefas
- [ ] Fixar a imagem `ubuntu:26.04` por digest e registrar como atualizar
- [ ] Workflow `settings` com os dois modos (`release` e `-updates`)
- [ ] `lintian`, `reuse lint` e publicação do artefato
- [ ] Teste de `scripts/audit-workflows.sh` verde com o novo workflow
- [ ] Documentar em `settings/README.md` como reproduzir o build localmente no disco D (sem rodar build de ISO)

## Critérios de aceite
- [ ] O workflow compila o KCM de teste da {{CF02}} em `ubuntu:26.04` e falha se a compilação falhar (verificado com um erro proposital em PR de teste)
- [ ] O job em `-updates` mostra o resultado no resumo, mesmo sem bloquear
- [ ] `scripts/audit-workflows.sh` passa
- [ ] O `.deb` é baixável como artefato

## Decisões de design pendentes do dono
Nenhuma.

## Riscos
- Tempo de CI. Mitigação: disparo restrito por caminho e cache de pacotes apenas se medido necessário.
- Imagem do contêiner mudar sem aviso. Mitigação: digest fixo.
