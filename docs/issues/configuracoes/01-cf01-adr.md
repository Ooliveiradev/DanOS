---
key: CF01
parent: ECF
title: ADR 0004: Configurações do DanOS (estilo B, híbrido em fases, Aparência como KCM)
labels: type: docs | area: theme | priority: medium
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RF13
**Dependências:** nenhuma

## Problema
O épico de Configurações depende de três decisões do dono: o estilo de layout, o formato (KCMs dentro do KDE, reorganização ou app próprio) e o que acontece com a {{C9}}. Sem registro versionado, o texto da {{C9}} (PyQt6) contradiz o que o dono decidiu.

## Dados verificados
- Decisão do dono (repassada pelo coordenador do projeto; data do registro: 2026-12-17): estilo B, formato híbrido em fases, Aparência como KCM, autorização só das Fases 0 e 1.
- A {{C9}} recomendava app PyQt6 e deixava "Decidir KCM ou app" como primeira tarefa (`docs/issues/tema/09-c9-app-aparencia.md` antes deste PR).
- ADRs existentes: 0001 a 0003 em `docs/decisoes/`. O número 0004 está livre.

## Escopo
Registrar a decisão em `docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md` e refletir nas especificações do épico.

## Fora de escopo
Qualquer decisão de design (cores, ícones, fontes, nomes finais) e as Fases 2 e 3.

## Especificação
- ADR no formato dos anteriores: status, datas, decisão, issue, contexto, dados verificados, alternativas, consequências, pontos em aberto.
- Registra as opções descartadas (estilos A e C; app PyQt6; app unificado agora) com o motivo.
- Lista as perguntas 2 a 13 da proposta como em aberto.

## Tarefas
- [x] Escrever o ADR 0004
- [x] Alinhar a {{C9}} ao KCM (o PR #128 trouxe a decisão e as fatias; aqui entram os links ao épico) e remeter ao ADR
- [x] Criar o épico {{ECF}} e as issues das Fases 0 e 1
- [x] Atualizar `docs/README.md`, `docs/issues/README.md` e `CHANGELOG.md`

## Critérios de aceite
- [x] ADR 0004 existe, com status "aceito", decisão e perguntas em aberto
- [x] A {{C9}} não recomenda mais PyQt6
- [x] Nenhum requisito novo foi criado em `docs/02-requisitos.md`

## Decisões de design pendentes do dono
Nenhuma nova: o ADR apenas lista as já abertas no épico.

## Riscos
- A decisão do dono vem da conversa com o coordenador, e não de uma issue pública. Mitigação: o ADR cita a data e quem repassou a decisão (o coordenador), sem inferir o canal.

**Situação:** concluída pelo PR que introduz este arquivo. Fechar a issue ao sincronizar, depois do merge.

**Atualização R8-1 (ADR 0005):** o ADR 0004 passa a ser histórico, "substituído em parte pelo 0005" (app próprio de Configurações). Esta issue segue concluída: ela entregou o 0004, e o 0005 é entregue pelo PR [R8-1]. Os critérios acima descrevem o 0004 como foi aceito.
