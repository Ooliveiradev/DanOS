---
key: CF13
parent: ECF
title: KCM Aparência: textos pt-BR e en-US, teclado e leitor de tela
labels: type: feature | area: theme | priority: medium
milestone: 1
size: S
---
**Épico:** {{ECF}}
**Requisitos:** RNF07
**Dependências:** {{C9}}

> **Ajuste R8-1 (ADR 0005):** as regras de tradução e acessibilidade desta issue valem como **modelo para todas as páginas do app**: o {{CF22}} e cada issue de página repetem os critérios (`Accessible.name`, teclado completo, `i18n()`). Esta issue cobre só a página Aparência.

## Problema
Os KCMs do DanOS precisam estar em pt-BR e en-US (RNF07) e ser usáveis só com o teclado e com leitor de tela. A pergunta 12 do épico (critério "100% navegável") está em aberto, então este critério entra como **provisório**.

## Dados verificados
- A convenção de tradução vem do PR #128 (na `main`): KI18n (gettext), texto de origem em inglês (en-US) e `po/pt_BR/`, domínio `kcm_danos_<nome>`. O en-US é o texto de origem, e não um `.po`.
- O Kirigami e o Qt Quick Controls expõem propriedades de acessibilidade (`Accessible.name`, `Accessible.role`, `focus`, `KeyNavigation`) **[a confirmar nos nomes exatos para a versão 6.24 e Qt 6.10.2, na implementação]**.
- O leitor de tela do Plasma é o Orca; a disponibilidade e o comportamento dele em sessão Wayland do Kubuntu 26.04 **não foram verificados**. O teste com leitor de tela é manual e fica **a confirmar** (hardware ou VM).

## Escopo
Tradução completa das páginas da Aparência ({{C9}} e {{CF12}}) e acessibilidade por teclado e leitor de tela.

## Fora de escopo
Tradução de outros KCMs ({{CF16}} a {{CF20}} fazem a sua). Auditoria de contraste ({{C15}}).

## Especificação
- Todo texto visível, dica e mensagem de erro do KCM passa por `i18n()`. Sem texto fixo em QML ou C++.
- O texto de origem em inglês (en-US) fica no código; `pt_BR.po` completo. Teste que falha se faltar tradução.
- **Teclado:** ordem de tabulação lógica; todo controle alcançável e acionável por teclado (Tab, Shift+Tab, setas, Espaço, Enter); foco visível (usa o do tema). Os dois cartões de tema e os 5 círculos de destaque formam grupos de escolha única, navegáveis por setas. O diálogo Manter/Reverter recebe o foco ao abrir, aceita Esc como Reverter **[a confirmar com o dono]** e devolve o foco ao fechar.
- **Leitor de tela:** todo controle tem nome acessível e papel; os cartões anunciam "claro" ou "escuro" e se estão selecionados; cada círculo de cor anuncia o nome da cor (o mesmo mostrado ao passar o mouse; a cor sozinha nunca é a única informação); o diálogo Manter/Reverter ({{CF12}}) é anunciado com a contagem.
- Sem texto de promoção ou link externo na página (RNF06).

## Tarefas
- [ ] Revisão de todos os textos do KCM e extração para `.pot`
- [ ] `pt_BR.po` completo e textos de origem em en-US revisados, com teste de cobertura
- [ ] Ordem de foco e atalhos de teclado
- [ ] Nomes e papéis acessíveis em todos os controles
- [ ] Roteiro de teste manual com Orca em `docs/testes` (execução na {{CF15}})

## Critérios de aceite
- [ ] Com `LANGUAGE=pt_BR` e `LANGUAGE=en_US`, nenhum texto do KCM aparece no outro idioma ou sem tradução (teste automatizado sobre os `.po` e captura de tela nos dois idiomas em {{CF04}})
- [ ] Todas as ações do KCM são feitas só com o teclado (roteiro manual executado e registrado)
- [ ] Cada controle tem `Accessible.name` não vazio, inclusive os cartões de tema, os 5 círculos de cor e os botões Manter e Reverter (teste automatizado sobre o QML)
- [ ] **Provisório (pergunta 12):** o leitor de tela anuncia o nome e o estado de cada controle (roteiro manual com Orca; se a pergunta 12 for respondida "não", vira meta posterior, fora da Fase 1)

## Decisões de design pendentes do dono
- Pergunta 12: o critério "100% navegável por teclado e leitor de tela" é obrigatório na Fase 1?
- Tom e vocabulário dos textos (os nomes de categoria são provisórios, pergunta 2).

## Riscos
- Textos de interface mudarem com os nomes finais das categorias. Mitigação: textos só nos `.po`, fáceis de ajustar.
- Falta de ambiente para testar com Orca. Mitigação: marcar como "a confirmar" e documentar o roteiro para o dono executar.
