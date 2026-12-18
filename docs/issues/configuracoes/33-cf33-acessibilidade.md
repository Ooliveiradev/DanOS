---
key: CF33
parent: ECF
title: Página Acessibilidade (visão, audição e interação)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-28 e RF26-29), RNF07
**Dependências:** {{CF22}}. Relacionada com {{CF13}} (acessibilidade do próprio app, que é outra coisa).

## Problema
Aumentar o texto, ligar o leitor de tela e ajustar o teclado e o mouse são tarefas de quem mais precisa de uma tela clara e sem terminal. A página é a **configuração** de acessibilidade do sistema; a acessibilidade do app em si é critério de todas as issues ({{CF13}}).

## Dados verificados
- **[V]** `kcm_access` (`plasma-desktop`), `kcm_fonts`, `kcm_cursortheme`, `kcm_colors` (`plasma-workspace`) e `kcm_animations` (`kwin-common`) existem em `systemsettings/` (QML provável **[NV]**).
- **[NV]** Leitor de tela: o Orca (GNOME) é o usado no KDE; presença na ISO, ativação por D-Bus e comportamento em Wayland **não foram verificados**. O CF13 já marca o Orca como a confirmar.
- **[NV]** Lupa e zoom do KWin (efeitos), alto contraste por esquema de cores (`kcm_colors`; esquemas `DanOSDark` e `DanOSLight` existem; um esquema de alto contraste do DanOS **não** existe).

## Escopo
Visão (tamanho do texto, tamanho do cursor, lupa e zoom, contraste, leitor de tela, reduzir animações), Audição (áudio mono, aviso visual) e Interação (teclas de aderência, lentas e filtro, mouse por teclado).

## Fora de escopo
Criar um esquema de alto contraste do DanOS (decisão de design do dono; a página usa o que existir), legendas, controle ocular, reconhecimento de voz.

## Especificação
- **Caminho preferido:** hospedar `kcm_access`, `kcm_fonts` e `kcm_cursortheme` se carregarem; **plano B:** própria sobre `KConfig` e KWin por D-Bus.
- **Leitor de tela:** interruptor chama o ativador do Orca (serviço de acessibilidade) e mostra "indisponível" com a razão se ele não estiver instalado. Nunca instala pacote sem confirmação.
- **Tamanho do texto:** escala de fonte global com prévia; aplicar com Manter/Reverter se o texto ficar ilegível.
- A página em si segue as regras do {{CF13}}: teclado completo e nomes acessíveis.
- Textos em pt-BR e en-US.

## Tarefas
- [ ] Caminho por seção ({{CF21}})
- [ ] Tamanho do texto e do cursor, com prévia
- [ ] Lupa, zoom, contraste e reduzir animações
- [ ] Leitor de tela e demais opções de audição e interação
- [ ] Roteiro de teste manual com Orca e teclado (dono)
- [ ] Entradas de busca e textos

## Critérios de aceite
- [ ] Aumentar o texto para 125% grava a escala global e a leitura independente mostra o mesmo valor (RF26-28)
- [ ] Ligar o leitor de tela com o Orca simulado chama o ativador; sem o Orca, o interruptor está desabilitado com a razão (RF26-29)
- [ ] Teclas de aderência ligadas persistem ao reabrir
- [ ] Todo controle tem `Accessible.name` não vazio e a página é operável só por teclado (teste sobre o QML e roteiro manual)
- [ ] A página não instala nada sem confirmação
- [ ] Textos em pt-BR e en-US

## Decisões de design pendentes do dono
Esquema de alto contraste do DanOS; aparência da prévia de texto; critério "100% navegável" (pergunta 12 do épico).

## Riscos
- Leitor de tela não verificável em VM. Mitigação: roteiro manual ao dono.
- Escala de fonte tornar a interface inutilizável. Mitigação: Manter/Reverter com reversão automática.
