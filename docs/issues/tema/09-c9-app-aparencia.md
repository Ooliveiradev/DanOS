---
key: C9
title: KCM DanOS Aparência
size: L
---
**Épico:** {{EC}}
**Épico de Configurações:** {{ECF}} (esta issue é a E-11 da proposta; ADR 0004)
**Requisitos:** RF13
**Dependências:** {{C7}}. A fatia 2 depende da {{CF10}}.
**Completam esta issue:** {{CF12}} (intensidade do blur, sem 3D, Desfazer estendido), {{CF13}} (idiomas e acessibilidade), {{CF14}} (pacote na ISO e ícone), {{CF15}} (testes em Plasma real). Esta issue só fecha com as quatro prontas.

## Problema
`danos-appearance` é um comando. Quem usa só a interface gráfica precisa de uma tela em Configurações para trocar claro e escuro, ligar o vidro fosco, escolher a cor de destaque e ajustar a intensidade, com prévia ao vivo.

## Alternativas de implementação
| Alternativa | Prós | Contras |
|---|---|---|
| Módulo de Configurações (KCM) em C++ com KDE Frameworks (**escolhida**) | Aparece dentro das Configurações do Sistema | Exige build C++ e os pacotes de desenvolvimento. No 26.04 existem `libkf6kcmutils-dev` e `libkirigami-dev`. |
| App independente em QML com PyQt6 | Rápido de iniciar. `python3-pyqt6` e `qml6-module-org-kde-kirigami` existem no 26.04 | Fica fora das Configurações. |
| App independente em C++/QML | Desempenho e integração | Mesmo custo de build do KCM |

**Atualização R8-1 (ADR 0005, 2026-12-17):** a meta das Configurações passou a ser um app próprio (`docs/decisoes/0005-app-proprio-de-configuracoes.md`). O KCM descrito aqui **continua** e vira também a página Aparência do app ({{CF24}}); a decisão por KCM abaixo vale como tecnologia da página.

**Decisão do dono (#37): KCM em C++/QML com Kirigami**, dentro das Configurações do Sistema, e não um app PyQt6 separado. O PyQt6 foi descartado. O módulo é só a interface: chama `danos-appearance` (o motor) e nunca repete a lógica dele. Código em `kcm/appearance/` (ver o README dele). Registro: `docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md`.

## Especificação
- Página do módulo com: alternador claro/escuro, interruptor de vidro fosco, intensidade do blur (dentro dos limites do design), cor de destaque (5 opções de `design/tokens.json`).
- Prévia ao vivo: aplicar na hora e permitir **Desfazer** por 10 segundos.
- Todas as ações via `danos-appearance` (uma única fonte de lógica), nunca duplicando a lógica no app.
- Acessível: navegação por teclado, textos traduzíveis (pt-BR e en-US), segue o tema.
- Entrada em Configurações do Sistema, categoria Aparência. Ícone padrão do Breeze enquanto o ícone próprio ({{C11}}) não existe (provisório).
- Design: só componentes padrão do Kirigami e do Breeze, cores e espaçamentos do tema do Plasma. Nenhum valor novo de design sem decisão do dono; o que falta fica marcado como provisório no PR.

## Fatias
1. **Esqueleto:** KCM em C++/QML, alternador claro/escuro, interruptor de vidro fosco, Desfazer por 10 s, tradução pt-BR e en-US, pacote `.deb` do módulo e job de CI (`kcm`).
2. **Seguinte:** intensidade do blur (limites do design, aguarda decisão do dono) e cor de destaque (5 opções de `design/tokens.json`). O CLI precisa ganhar os comandos correspondentes antes ({{CF10}}; a interface da intensidade é a {{CF12}}).
3. **Fechamento:** módulo na ISO (#19, {{CF14}}), ícone próprio (#39) e teste manual completo ({{CF15}}), com idiomas e acessibilidade ({{CF13}}).

## Tarefas
- [x] Decidir KCM ou app (registrar a decisão): KCM
- [ ] Página QML com as quatro opções (fatia 1: tema e vidro fosco)
- [ ] Integração com `danos-appearance` e a função Desfazer (fatia 1: tema e vidro fosco; falta blur e destaque)
- [ ] Tradução (pt-BR, en-US) com `gettext` (KI18n) (fatia 1: textos da página atual)
- [ ] Pacote `.deb` ({{A9}}) e entrada de menu (fatia 1: `.deb` do módulo no CI; falta entrar na ISO)
- [ ] Teste manual nos dois modos e com blur ligado e desligado

## Critérios de aceite
- [ ] Todas as ações do CLI possíveis pela interface
- [ ] Desfazer restaura o estado anterior
- [ ] Textos em pt-BR e en-US

## Dados verificados
Fonte: PR #128 (primeira fatia, na `main`), índice `Packages.gz` de `universe` do `resolute` (2026-12-17) e `develop.kde.org/docs/features/configuration/kcm/`.
- Existem no 26.04: `libkf6kcmutils-dev` 6.24.0, `libkirigami-dev` 6.24.0, `qml6-module-org-kde-kcmutils` 6.24.0 e `qt6-declarative-dev` 6.10.2.
- Um KCM do Plasma 6 é um KPackage QML mais uma biblioteca C++; novos módulos devem usar QML e Kirigami, e QtWidgets não é recomendado.
- O Plasma já traz módulos de Cores, Estilo, Ícones, Tema do Plasma, Papel de parede e Efeitos do KWin (`kcm_colors`, `kcm_style`, `kcm_icons`, `kcm_desktoptheme`, `kcm_wallpaper`, `kcm_kwin_effects`). O de Efeitos liga o blur do KWin, mas não conhece os limites do design.
- **A confirmar:** em qual categoria do `systemsettings` o KCM aparece sem a reorganização da Fase 2 (arquivo `.desktop` e categoria pai).

## Escopo
- O KCM "DanOS Aparência" (E-11 do épico {{ECF}}), nas três fatias acima. A fatia 1 é o PR #128.

## Fora de escopo
- Reorganização de categorias, busca com sugestões e página Início (Fase 2); app unificado (Fase 3); papel de parede, ícones, fontes e cursor (seguem nos módulos do Plasma, com atalho na página).

## Decisões de design pendentes do dono
- Nome e ícone final do módulo (provisório: "DanOS Appearance" / "Aparência do DanOS", ícone do Breeze até a {{C11}}).
- Forma do seletor de destaque e do alternador claro/escuro; densidade e espaçamentos (provisório: componentes padrão do Kirigami).
- Limites da intensidade do blur e categoria final na barra lateral (pergunta 2 do épico).

## Riscos
- O KCM herda a aparência do Plasma, e não a do DanOS, se o tema não estiver ativo. Mitigação: testar nos dois modos ({{CF15}}).
- API do KCM muda entre versões do KF6. Mitigação: faixa de versão no `Depends` e teste em `resolute-updates` ({{CF03}}).
- Tamanho L pode passar de 2000 linhas de diff. Mitigação: as fatias já dividem o trabalho em PRs.