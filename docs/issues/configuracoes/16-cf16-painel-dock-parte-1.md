---
key: CF16
parent: ECF
title: KCM Painel e Dock, parte 1: ler e gravar posição, tamanho e flutuação
labels: type: feature | area: theme | priority: low
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF17, RF10 (parcial: painel translúcido), RF26 (tarefa RF26-05).
**Dependências:** {{CF22}} (a página vive no app), {{CF02}}

> **Ajuste R8-1 (ADR 0005, decisão do dono):** a página é do **app de Configurações** ({{CF22}}), com o mesmo `PanelBackend`; como não existe KCM de painel **[V]**, ela é página própria. **O painel e o dock têm opção de escolher o lado: embaixo, topo, esquerda ou direita.** No lado esquerdo ou direito o painel é vertical e o tamanho passa a ser a largura (a altura padrão de `design/tokens.json`, 44, vale para o eixo curto; **a largura mínima e máxima no modo vertical são provisórias e pendência do dono**). **Marco v0.3 decidido pelo dono (2026-12-17, ADR 0005, adendo).** O padrão do painel e do dock é uma barra flutuante e translúcida, com ícones centralizados e bandeja de sistema à direita (ver {{CF17}}).

## Problema
A pesquisa não encontrou módulo de Configurações para o painel no Plasma: ele parece ser editado só pelo modo de edição da área de trabalho (a confirmar em Plasma real). Quem usa só Configurações não acha onde mudar a posição, o tamanho ou se o painel flutua. O estilo B coloca "Painel e Dock" como página própria, no grupo pessoal.

## Dados verificados
- A pesquisa (proposta, 2026-12-17) não encontrou `kcm_*` de painel no arquivo `resolute` (lista dos módulos extraída de `Contents-amd64`). **[V para o que foi listado; a confirmar em Plasma real]**
- `design/tokens.json`: `panel.height` = 44 e `panel.margin` = 8 (altura e margem do painel padrão do DanOS, `docs/05-design-visual.md`).
- A configuração do painel fica em `plasma-org.kde.plasma.desktop-appletsrc`, formato interno do Plasma que **não** é API estável (inferência da proposta, **a confirmar**). A API de scripting do plasmashell é a alternativa.
- **A confirmar:** quais propriedades o scripting expõe no Plasma 6.6 (posição, altura, flutuante, centralizado, ocultar automaticamente) e como aplicá-las sem reiniciar o plasmashell.
- O dono decidiu (2026-12-17) que Painel e Dock entra na Fase 1, no marco v0.3 (RF17).

## Escopo
Uma página de KCM que lê o estado do painel e permite mudar posição (topo, base, esquerda, direita), tamanho e modo flutuante, com aplicação imediata.

## Fora de escopo
Layouts predefinidos ({{CF17}}). Edição de widgets do painel (continua no modo de edição do Plasma). Múltiplos painéis e monitores além do básico (a confirmar no spike).

## Especificação
1. **Spike (primeira tarefa, com decisão registrada):** ler e gravar as propriedades pelo scripting do plasmashell (`org.kde.PlasmaShell`, método `evaluateScript`) contra editar o arquivo de configuração. Preferir scripting. Registrar o que for descoberto, inclusive limitações. Se só a edição de arquivo funcionar, **parar e perguntar ao DanOSeiro** (risco de quebra em atualização).
2. **Camada de acesso:** um motor (C++, só Qt Core, como o `AppearanceBackend`) `PanelBackend` que lê e grava e é a única parte que conhece o mecanismo. O QML só usa a interface do módulo. Testável com um backend simulado.
3. **Página:** linhas "rótulo à esquerda, controle à direita": **lado (embaixo, topo, esquerda, direita), para o painel e para o dock**, tamanho (altura no modo horizontal, largura no vertical), flutuante. Valores iniciais vindos do estado real. Intervalos de altura em constantes (provisórios; padrão do design: 44).
4. **Aplicação imediata** com o diálogo Manter/Reverter de 10 s, no mesmo comportamento da Aparência (reutilizar o componente da {{CF12}}). **Sem escolha em 10 s, o estado é revertido** (decisão do dono).
5. Textos por `i18n()` em pt-BR e en-US. Sem texto promocional.

## Tarefas
- [ ] Spike do mecanismo de leitura e escrita, com decisão registrada
- [ ] `PanelBackend` com testes (backend simulado)
- [ ] Página com lado (4 opções, painel e dock), tamanho e flutuante
- [ ] Desfazer reaproveitando o Desfazer do KCM de Aparência (#128, {{CF12}})
- [ ] Textos pt-BR e en-US e teclado
- [ ] Teste em Plasma real ({{CF04}}): ler, mudar e voltar

## Critérios de aceite
- [ ] Abrir a página mostra os valores reais do painel (comparados com o scripting no teste)
- [ ] Escolher cada um dos 4 lados (embaixo, topo, esquerda, direita), para o painel e para o dock, move o painel sem logout, e a leitura independente do scripting mostra o novo lado (RF26-05); voltar ao lado anterior restaura o original
- [ ] Nos lados esquerdo e direito o painel fica vertical sem sobrepor widgets; no modo flutuante a margem é a de `design/tokens.json` (`panel.margin` = 8)
- [ ] Mudar a posição ou o tamanho altera o painel sem logout, e voltar ao valor anterior restaura o original
- [ ] Desfazer em até 10 s restaura o estado, e o diálogo sem escolha ao fim dos 10 s reverte (teste com relógio simulado)
- [ ] Reiniciar o plasmashell mantém a configuração
- [ ] Nenhum arquivo interno do Plasma é editado diretamente, ou, se for inevitável, a decisão está registrada e aprovada
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
- Se a página fica em "Pessoal" (grupo provisório). Que ela entra, e no marco v0.3, já está decidido.
- Largura mínima e máxima do painel vertical e margem do modo flutuante nos lados esquerdo e direito.
- Intervalos de altura e margem permitidos, e comportamento do modo flutuante (raio de cantos, margem), além do padrão de `design/tokens.json`.

## Riscos
- O formato do painel muda entre versões do Plasma. Mitigação: scripting e teste em `-updates` ({{CF03}}).
- Interferência com painéis personalizados do usuário. Mitigação: só ler e mudar propriedades, nunca recriar painéis.
- Tamanho L pode ultrapassar 2000 linhas de diff. Mitigação: separar spike e página em PRs.
