---
key: C9
title: KCM DanOS Aparência
size: L
---
**Épico:** {{EC}}
**Épico de Configurações:** {{ECF}} (esta issue é a E-11 da proposta)
**Requisitos:** RF13 (RF11 e RF12 pelo `danos-appearance`)
**Dependências:** {{C7}}, {{CF02}}, {{CF10}}. Decisão: {{CF01}} (ADR 0004).
**Completam esta issue:** {{CF12}} (vidro e Desfazer), {{CF13}} (idiomas e acessibilidade), {{CF14}} (pacote e ícone), {{CF15}} (testes em Plasma real). Esta issue só fecha com as quatro prontas.

## Problema
`danos-appearance` é um comando. Quem usa só a interface gráfica precisa de uma página em Configurações do Sistema para trocar claro e escuro, ligar o vidro fosco, escolher a cor de destaque e ajustar a intensidade, com prévia ao vivo.

## Decisão (ADR 0004)
O dono decidiu (registro de 2026-12-17): a Aparência é um **KCM** ("DanOS Aparência") dentro das Configurações do Sistema do KDE, e não um app PyQt6 separado. O `danos-appearance` continua sendo só o motor. Registro: `docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md`. As alternativas que esta issue trazia (app PyQt6 e app C++/QML) ficam descartadas pelo ADR.

## Dados verificados
Fonte: índice `Packages.gz` do `resolute` (pesquisa de 2026-12-17) e `develop.kde.org/docs/features/configuration/kcm/`.
- Existem no 26.04: `libkf6kcmutils-dev` 6.24.0, `libkirigami-dev` 6.24.0, `qml6-module-org-kde-kcmutils` 6.24.0 e `qt6-declarative-dev` 6.10.2.
- Um KCM do Plasma 6 é um KPackage QML mais uma biblioteca C++; novos módulos devem usar QML e Kirigami, e QtWidgets não é recomendado.
- O Plasma já traz módulos de Cores, Estilo, Ícones, Tema do Plasma, Papel de parede e Efeitos do KWin (`kcm_colors`, `kcm_style`, `kcm_icons`, `kcm_desktoptheme`, `kcm_wallpaper`, `kcm_kwin_effects`). O de Efeitos liga o blur do KWin, mas não conhece os limites do design.
- **A confirmar:** em qual categoria do `systemsettings` o KCM aparece sem a reorganização da Fase 2 (depende do arquivo `.desktop` e do `X-KDE-System-Settings-Parent-Category`).

## Escopo desta issue (E-11)
O KCM "DanOS Aparência" com **tema claro/escuro** e **cor de destaque** (5 opções de `design/tokens.json`), ligado ao `danos-appearance`. O restante da Aparência vem das issues que a completam (lista acima).

## Fora de escopo
- Reorganização de categorias, busca com sugestões e página Início (Fase 2). App unificado (Fase 3).
- Papel de parede, ícones, fontes e cursor: continuam nos módulos do Plasma, com atalho na página.
- Qualquer decisão de design (ver "Decisões de design pendentes").

## Especificação
- KCM em QML com Kirigami, sobre o esqueleto da {{CF02}}, no estilo B do ADR: linhas "rótulo à esquerda, controle à direita".
- Controles: alternador claro/escuro e seletor das 5 cores de destaque. Estado inicial lido por `danos-appearance status --json` ({{CF10}}).
- **Toda ação chama `danos-appearance`** (processo filho) e nenhuma regra de tema fica no KCM. Se o comando falhar, mostra a mensagem em pt-BR do próprio comando.
- Atalhos "Mais" para os módulos do Plasma de papel de parede, ícones e fontes, abertos via `kcmshell6`.
- Lê e mostra o estado atual ao abrir; reflete mudanças feitas pelo terminal quando o KCM ganha foco.
- Textos por `i18n()`; a tradução completa é da {{CF13}}. Valores de design vêm só de `docs/05-design-visual.md` e `design/tokens.json`.

## Tarefas
- [x] ~~Decidir KCM ou app (registrar a decisão)~~ (feito no ADR 0004)
- [ ] Spike: categoria e ícone provisório do KCM no `systemsettings` (registrar o que se descobrir)
- [ ] KCM com alternador claro/escuro e seletor de destaque, lendo `status --json`
- [ ] Chamada ao `danos-appearance` com tratamento de erro e mensagem em pt-BR
- [ ] Atalhos para papel de parede, ícones e fontes
- [ ] Teste do KCM (carregamento e ações com um `danos-appearance` simulado)
- [ ] Teste manual nos dois modos (roteiro em {{CF15}})

## Critérios de aceite
- [ ] O KCM aparece em Configurações do Sistema e abre com `kcmshell6` (verificação automática em {{CF04}} e {{CF15}})
- [ ] Trocar claro/escuro e destaque no KCM produz o mesmo `danos-appearance status --json` que o comando equivalente no terminal
- [ ] Nenhuma lógica de tema fora do `danos-appearance` (revisão do diff: o KCM só chama o comando)
- [ ] Mudança feita no terminal aparece no KCM ao voltar o foco
- [ ] Os critérios de {{CF12}} a {{CF15}} (vidro, Desfazer, idiomas, pacote, testes) cumpridos antes de fechar esta issue
- [ ] RF11 e RF13: tudo o que o CLI faz sobre tema e destaque é possível pela interface

## Decisões de design pendentes do dono
- Nome e ícone final do módulo (provisório: "DanOS Aparência", ícone genérico do Plasma até a {{C11}}).
- Forma do seletor de destaque (círculos, rótulos) e do alternador claro/escuro.
- Densidade e espaçamentos da página (provisório: escala de `design/tokens.json`).
- Categoria final na barra lateral (Fase 2 e pergunta 2 do épico).

## Riscos
- O KCM herda a aparência do Plasma e não a do DanOS se o tema não estiver ativo. Mitigação: testar nos dois modos ({{CF15}}).
- API do KCM muda entre versões do KF6. Mitigação: faixa de versão no `Depends` e teste em `-updates` ({{CF03}}).
- Tamanho L pode passar de 2000 linhas de diff. Mitigação: dividir em PRs sequenciais (esqueleto da página, depois ações).
