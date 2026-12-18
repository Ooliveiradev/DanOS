---
key: CF16
parent: ECF
title: KCM Painel e Dock, parte 1: ler e gravar posição, tamanho e flutuação
labels: type: feature | area: theme | priority: low
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF10 (parcial: painel translúcido). **Requisito novo a aprovar** (a proposta sugeriu RF17, número que ainda depende do dono).
**Dependências:** {{CF02}}

## Problema
A pesquisa não encontrou módulo de Configurações para o painel no Plasma: ele parece ser editado só pelo modo de edição da área de trabalho (a confirmar em Plasma real). Quem usa só Configurações não acha onde mudar a posição, o tamanho ou se o painel flutua. O estilo B coloca "Painel e Dock" como página própria, no grupo pessoal.

## Dados verificados
- A pesquisa (proposta, 2026-12-17) não encontrou `kcm_*` de painel no arquivo `resolute` (lista dos módulos extraída de `Contents-amd64`). **[V para o que foi listado; a confirmar em Plasma real]**
- `design/tokens.json`: `panel.height` = 44 e `panel.margin` = 8 (altura e margem do painel padrão do DanOS, `docs/05-design-visual.md`).
- A configuração do painel fica em `plasma-org.kde.plasma.desktop-appletsrc`, formato interno do Plasma que **não** é API estável (inferência da proposta, **a confirmar**). A API de scripting do plasmashell é a alternativa.
- **A confirmar:** quais propriedades o scripting expõe no Plasma 6.6 (posição, altura, flutuante, centralizado, ocultar automaticamente) e como aplicá-las sem reiniciar o plasmashell.
- Esta issue só entra se o dono confirmar a pergunta 4 do épico (Painel e Dock agora ou depois da Aparência).

## Escopo
Uma página de KCM que lê o estado do painel e permite mudar posição (topo, base, esquerda, direita), tamanho e modo flutuante, com aplicação imediata.

## Fora de escopo
Layouts predefinidos ({{CF17}}). Edição de widgets do painel (continua no modo de edição do Plasma). Múltiplos painéis e monitores além do básico (a confirmar no spike).

## Especificação
1. **Spike (primeira tarefa, com decisão registrada):** ler e gravar as propriedades pelo scripting do plasmashell (`org.kde.PlasmaShell`, método `evaluateScript`) contra editar o arquivo de configuração. Preferir scripting. Registrar o que for descoberto, inclusive limitações. Se só a edição de arquivo funcionar, **parar e perguntar ao DanOSeiro** (risco de quebra em atualização).
2. **Camada de acesso:** um motor (C++, só Qt Core, como o `AppearanceBackend`) `PanelBackend` que lê e grava e é a única parte que conhece o mecanismo. O QML só usa a interface do módulo. Testável com um backend simulado.
3. **Página:** linhas "rótulo à esquerda, controle à direita": posição, altura, flutuante. Valores iniciais vindos do estado real. Intervalos de altura em constantes (provisórios; padrão do design: 44).
4. **Aplicação imediata** com Desfazer por 10 s, no mesmo comportamento do KCM de Aparência (reutilizar o motor de Desfazer do #128, {{CF12}}).
5. Textos por `i18n()` em pt-BR e en-US. Sem texto promocional.

## Tarefas
- [ ] Spike do mecanismo de leitura e escrita, com decisão registrada
- [ ] `PanelBackend` com testes (backend simulado)
- [ ] Página com posição, altura e flutuante
- [ ] Desfazer reaproveitando o Desfazer do KCM de Aparência (#128, {{CF12}})
- [ ] Textos pt-BR e en-US e teclado
- [ ] Teste em Plasma real ({{CF04}}): ler, mudar e voltar

## Critérios de aceite
- [ ] Abrir a página mostra os valores reais do painel (comparados com o scripting no teste)
- [ ] Mudar a posição ou o tamanho altera o painel sem logout, e voltar ao valor anterior restaura o original
- [ ] Desfazer em até 10 s restaura o estado
- [ ] Reiniciar o plasmashell mantém a configuração
- [ ] Nenhum arquivo interno do Plasma é editado diretamente, ou, se for inevitável, a decisão está registrada e aprovada
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
- Se esta página entra agora (pergunta 4) e se fica em "Pessoal" (grupo provisório).
- Intervalos de altura e margem permitidos, e comportamento do modo flutuante (raio de cantos, margem), além do padrão de `design/tokens.json`.
- Aprovar o requisito novo (pergunta 10).

## Riscos
- O formato do painel muda entre versões do Plasma. Mitigação: scripting e teste em `-updates` ({{CF03}}).
- Interferência com painéis personalizados do usuário. Mitigação: só ler e mudar propriedades, nunca recriar painéis.
- Tamanho L pode ultrapassar 2000 linhas de diff. Mitigação: separar spike e página em PRs.
