---
key: CF03
parent: ECF
title: CI de build dos KCMs: matriz por módulo e teste em resolute-updates
labels: type: feature | area: ci | priority: medium
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RNF05, RNF08
**Dependências:** {{CF02}}, {{CF22}} (para incluir o app na matriz). Parte do workflow `kcm` criado pelo PR #128 [R5-1] (mesclado).

> **Ajuste R8-1 (ADR 0005):** a matriz passa a ter um item por KCM em `kcm/*/` **e** um item para o app (`settings/`, {{CF22}}), cada um com seu script de build. O job em `resolute-updates` cobre os dois. O título da issue não muda, para a sincronização reaproveitar a issue existente.

## Problema
O PR #128 criou o workflow `kcm` com dois jobs (`motor` no runner e `modulo` em contêiner `ubuntu:26.04` fixado por digest) para um único KCM. Com vários KCMs, o CI precisa compilar cada um sem copiar jobs, e precisa avisar quando uma atualização do Plasma (`resolute-updates`, 6.6.7) quebra algum módulo.

## Dados verificados
- **[V na `main`, #128]** `.github/workflows/kcm.yml`: disparo por `kcm/**`, `scripts/build-kcm.sh` e o próprio workflow; `permissions: contents: read`; actions fixadas por SHA; contêiner `ubuntu:26.04@sha256:...` em `scripts/build-kcm.sh`; artefato `.deb` por 14 dias. O runner é `ubuntu-24.04`, que não tem KDE Frameworks 6 (por isso o contêiner).
- **[V]** `scripts/audit-workflows.sh` reprova action sem SHA, workflow sem `permissions:`, checkout sem `persist-credentials: false` e `${{ }}` em `run:` (job `workflows` do `lint`).
- **A confirmar:** se o `resolute-updates` altera a ABI usada pelos KCMs (Plasma 6.6.7 de `resolute-updates` contra 6.6.6 da ISO, ADR 0003). O job em `-updates` serve para descobrir.

## Escopo
Estender o workflow `kcm` existente: matriz com um item por KCM em `kcm/*/` e uma execução extra com `resolute-updates` habilitado.

## Fora de escopo
Testes em sessão gráfica ({{CF04}}). Repositório apt ({{A8}}). Reescrever o que o #128 já entrega.

## Especificação
- **Matriz:** a lista de KCMs vem de `kcm/*/` (sem lista duplicada à mão); cada item roda `scripts/build-kcm.sh <nome>` ({{CF02}}).
- **`-updates`:** segunda execução com `resolute-updates` habilitado dentro do contêiner. Começa com `continue-on-error` e mostra o resultado no resumo do job; vira obrigatória depois de estável.
- **Segurança:** manter `permissions: contents: read`, `persist-credentials: false`, actions por SHA e sem `${{ }}` em `run:`.
- **Digest:** documentar em `kcm/README.md` como atualizar o digest da imagem.
- Disparo e retenção do artefato como hoje.

## Tarefas
- [ ] Conferir o workflow `kcm` na `main` antes de começar
- [ ] Matriz gerada a partir de `kcm/*/`
- [ ] Job em `-updates` com resumo
- [ ] `scripts/audit-workflows.sh` verde com as mudanças
- [ ] Documentar a atualização do digest

## Critérios de aceite
- [ ] Acrescentar uma pasta `kcm/<nome>/` cria um novo item de build sem editar o workflow (verificado com o KCM de exemplo da {{CF02}})
- [ ] Erro de compilação em qualquer KCM reprova o PR (verificado com um erro proposital em PR de teste)
- [ ] O app (`settings/`) compila no mesmo workflow e erro de compilação nele reprova o PR
- [ ] O job em `-updates` mostra o resultado no resumo, mesmo sem bloquear
- [ ] `scripts/audit-workflows.sh` passa

## Decisões de design pendentes do dono
Nenhuma.

## Riscos
- Tempo de CI cresce com o número de KCMs. Mitigação: disparo por caminho e, se medido necessário, só os KCMs alterados.
- Imagem do contêiner mudar sem aviso. Mitigação: digest fixo.
- Outra mudança no workflow `kcm` em paralelo. Mitigação: conferir a `main` antes de começar.
