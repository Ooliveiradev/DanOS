---
key: CF17
parent: ECF
title: KCM Painel e Dock, parte 2: layouts predefinidos, pré-visualização e reverter
labels: type: feature | area: theme | priority: low
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF17, RF10 (parcial).
**Dependências:** {{CF16}}. **Bloqueada por decisão de design** (nomes e arte dos 2 layouts além do padrão).

> **Ajuste R8-1 (ADR 0005, decisão do dono):** a página é do app de Configurações ({{CF22}}). **Todo layout declara o lado** do painel e do dock (`lado`: `embaixo`, `topo`, `esquerda` ou `direita`), e o usuário pode trocar o lado depois de aplicar um layout, sem perder o resto do layout (a opção de lado da {{CF16}} continua disponível). O arquivo de layouts vive em `settings/pages/painel/layouts/` (caminho **provisório**, segue a estrutura do {{CF22}}). Requisito: RF17 e RF26. **Decisão do dono (2026-12-17, ADR 0005, adendo):** há **3 layouts** predefinidos, e o **layout padrão** é uma barra **flutuante e translúcida**, com **ícones centralizados** e **bandeja de sistema à direita**. Marco v0.3.

## Problema
A ideia mais forte do Zorin é o **layout em um clique**: um preset muda painel, menu e posição de uma vez. O Plasma tem o tema global (`kcm_lookandfeel`), mas, segundo a proposta, sem layout de painel e dock (**a confirmar** em Plasma real: um tema global pode trazer layout próprio). Sem isso, quem quer um desktop "no estilo de outro sistema" precisa montar tudo à mão.

## Dados verificados
- O Zorin Appearance oferece layouts parecidos com Windows 11, macOS e ChromeOS, alguns só no plano pago, e há relatos de aba em branco e de promoção dentro da tela (fórum oficial do Zorin, citado na proposta; **não verifiquei** o comportamento atual do Zorin 18).
- `kcm_lookandfeel` existe e trata do tema global, sem layout de painel (proposta, seção 1.6).
- Risco de marca: usar nomes ou aparência de Windows, macOS ou Zorin. Os nomes aqui são **descrições do comportamento**, nunca marcas; conferir `TRADEMARKS.md`.
- **A confirmar:** quais propriedades o scripting do plasmashell aplica em lote (posição, widgets, menu de aplicativos) e se um layout pode ser aplicado e revertido de forma atômica.

## Escopo
Seletor de layouts na página Painel e Dock, com pré-visualização e botão de reverter, aplicado pelo mesmo backend da {{CF16}}.

## Fora de escopo
Criar a arte, o ícone ou o desenho de cada layout (decisão do dono). Layouts de terceiros. Qualquer promoção ou plano pago (proibido, RNF06).

## Especificação
- **Definição de layout:** arquivo declarativo (JSON, versionado em `settings/pages/painel/layouts/`, caminho provisório) com **lado (embaixo, topo, esquerda, direita)**, tamanho, flutuante e, se o spike permitir, a lista de widgets do painel. Cada layout tem `id`, nome e descrição em pt-BR e en-US.
- **Layouts:** são **3** (decisão do dono). O **padrão** é a barra flutuante translúcida com ícones centralizados e bandeja à direita; o nome "Padrão DanOS" é **provisório**. Os outros 2 (nome, comportamento, miniatura) **não estão decididos**: entregar o mecanismo com o padrão e, enquanto os 2 faltarem, um layout de teste só nos testes. Cada layout traz o campo `lado`, e o usuário escolhe o lado em qualquer um deles. A translucidez usa o que já vale em `design/tokens.json` e `docs/05-design-visual.md`; nenhum valor novo de cor, raio ou intensidade é decidido aqui.
- **Pré-visualização:** uma miniatura por layout, estática, gerada do próprio arquivo de layout (sem aplicar). A arte da miniatura é provisória.
- **Aplicar e reverter:** antes de aplicar, guardar o estado atual em um arquivo de estado do usuário (caminho provisório: `${XDG_STATE_HOME:-~/.local/state}/danos/panel-layout.undo`). "Reverter" restaura. Diálogo Manter/Reverter de 10 s como na {{CF12}}, que **reverte ao fim dos 10 s sem escolha** (decisão do dono); o reverter completo não tem prazo, mas só guarda o último estado.
- Validação do arquivo de layout contra um esquema, rejeitando campos desconhecidos (entrada não confiável).
- Aplicação por scripting do plasmashell, nunca por edição de arquivo (ver {{CF16}}).

## Tarefas
- [ ] Esquema e leitor de layouts com validação e testes
- [ ] Layout padrão (nome provisório "Padrão DanOS"): barra flutuante translúcida, ícones centralizados, bandeja à direita
- [ ] Aplicar e reverter com estado guardado
- [ ] Pré-visualização por miniatura (provisória)
- [ ] Textos pt-BR e en-US, teclado e leitor de tela
- [ ] Teste em Plasma real ({{CF04}}): aplicar, reverter, reiniciar a sessão

## Critérios de aceite
- [ ] Aplicar o layout padrão deixa o painel flutuante e translúcido, com ícones centralizados e bandeja à direita (teste automatizado comparando propriedades)
- [ ] Aplicar um segundo layout de teste (só nos testes) muda o painel e "Reverter" volta ao estado anterior
- [ ] O esquema aceita só os 4 valores de `lado`; valor fora disso é rejeitado com erro em pt-BR, sem alterar o painel (teste)
- [ ] Aplicar um layout de teste com `lado: esquerda` deixa o painel vertical à esquerda, e "Reverter" volta ao lado anterior
- [ ] Arquivo de layout inválido ou com campo desconhecido é rejeitado com erro em pt-BR, sem alterar o painel
- [ ] Nenhum nome de marca de terceiros aparece nos textos, nos arquivos ou no código
- [ ] Os 2 layouts além do padrão só entram com nome e comportamento decididos pelo dono e registrados na issue

## Decisões de design pendentes do dono
- Nomes, ícones, miniaturas e comportamentos dos 2 layouts além do padrão (o número, 3, e o padrão estão decididos).
- Se as comparações ("no estilo de...") podem aparecer na documentação ou só o comportamento.
- Se o layout também muda o menu de aplicativos e o relógio, ou só o painel.

## Riscos
- Risco de marca ao copiar layouts. Mitigação: mecanismo genérico, nomes próprios, revisão de `TRADEMARKS.md`.
- Aplicar um layout pode apagar widgets personalizados do usuário. Mitigação: guardar o estado e avisar antes de aplicar.
- A issue fica sem conteúdo útil se o dono não definir os layouts. Mitigação: o mecanismo e o exemplo ainda entregam valor mínimo, e a issue pode ser adiada sem afetar as demais.
