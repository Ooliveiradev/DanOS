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
**Dependências:** {{CF16}}. **Bloqueada por decisão de design** (layouts e nomes).

> **Ajuste R8-1 (ADR 0005, decisão do dono):** a página é do app de Configurações ({{CF22}}). **Todo layout declara o lado** do painel e do dock (`lado`: `embaixo`, `topo`, `esquerda` ou `direita`), e o usuário pode trocar o lado depois de aplicar um layout, sem perder o resto do layout (a opção de lado da {{CF16}} continua disponível). O arquivo de layouts vive em `settings/pages/painel/layouts/` (caminho **provisório**, segue a estrutura do {{CF22}}). Requisito: RF17 e RF26.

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
- **Layouts iniciais:** a lista **não** é decidida aqui. Entregar o mecanismo com **um layout de exemplo ("Padrão DanOS", idêntico ao painel atual)** para provar o fluxo. Os demais (nome, comportamento) vêm da decisão do dono (pergunta 4).
- **Pré-visualização:** miniatura estática gerada do próprio arquivo de layout (sem aplicar). A arte da miniatura é provisória.
- **Aplicar e reverter:** antes de aplicar, guardar o estado atual em um arquivo de estado do usuário (caminho provisório: `${XDG_STATE_HOME:-~/.local/state}/danos/panel-layout.undo`). "Reverter" restaura. Prazo de Desfazer rápido de 10 s como na {{CF12}}; o reverter completo não tem prazo, mas só guarda o último estado.
- Validação do arquivo de layout contra um esquema, rejeitando campos desconhecidos (entrada não confiável).
- Aplicação por scripting do plasmashell, nunca por edição de arquivo (ver {{CF16}}).

## Tarefas
- [ ] Esquema e leitor de layouts com validação e testes
- [ ] Layout de exemplo "Padrão DanOS"
- [ ] Aplicar e reverter com estado guardado
- [ ] Pré-visualização por miniatura (provisória)
- [ ] Textos pt-BR e en-US, teclado e leitor de tela
- [ ] Teste em Plasma real ({{CF04}}): aplicar, reverter, reiniciar a sessão

## Critérios de aceite
- [ ] Aplicar o layout de exemplo mantém o painel idêntico ao padrão (teste automatizado comparando propriedades)
- [ ] Aplicar um segundo layout de teste (só nos testes) muda o painel e "Reverter" volta ao estado anterior
- [ ] O esquema aceita só os 4 valores de `lado`; valor fora disso é rejeitado com erro em pt-BR, sem alterar o painel (teste)
- [ ] Aplicar um layout de teste com `lado: esquerda` deixa o painel vertical à esquerda, e "Reverter" volta ao lado anterior
- [ ] Arquivo de layout inválido ou com campo desconhecido é rejeitado com erro em pt-BR, sem alterar o painel
- [ ] Nenhum nome de marca de terceiros aparece nos textos, nos arquivos ou no código
- [ ] Layouts adicionais só entram com decisão do dono registrada na issue

## Decisões de design pendentes do dono
- Quais layouts existem, seus nomes, ícones, miniaturas e comportamentos (pergunta 4).
- Se as comparações ("no estilo de...") podem aparecer na documentação ou só o comportamento.
- Se o layout também muda o menu de aplicativos e o relógio, ou só o painel.

## Riscos
- Risco de marca ao copiar layouts. Mitigação: mecanismo genérico, nomes próprios, revisão de `TRADEMARKS.md`.
- Aplicar um layout pode apagar widgets personalizados do usuário. Mitigação: guardar o estado e avisar antes de aplicar.
- A issue fica sem conteúdo útil se o dono não definir os layouts. Mitigação: o mecanismo e o exemplo ainda entregam valor mínimo, e a issue pode ser adiada sem afetar as demais.
