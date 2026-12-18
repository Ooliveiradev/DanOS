---
key: C9
size: L
---
**Épico:** {{EC}}
**Requisitos:** RF13
**Dependências:** {{C7}}

## Problema
`danos-appearance` é um comando. Quem usa só a interface gráfica precisa de uma tela em Configurações para trocar claro e escuro, ligar o vidro fosco, escolher a cor de destaque e ajustar a intensidade, com prévia ao vivo.

## Alternativas de implementação
| Alternativa | Prós | Contras |
|---|---|---|
| Módulo de Configurações (KCM) em C++ com KDE Frameworks (**escolhida**) | Aparece dentro das Configurações do Sistema | Exige build C++ e os pacotes de desenvolvimento. No 26.04 existem `libkf6kcmutils-dev` e `libkirigami-dev`. |
| App independente em QML com PyQt6 | Rápido de iniciar. `python3-pyqt6` e `qml6-module-org-kde-kirigami` existem no 26.04 | Fica fora das Configurações. |
| App independente em C++/QML | Desempenho e integração | Mesmo custo de build do KCM |

**Decisão do dono (#37): KCM em C++/QML com Kirigami**, dentro das Configurações do Sistema, e não um app PyQt6 separado. O PyQt6 foi descartado. O módulo é só a interface: chama `danos-appearance` (o motor) e nunca repete a lógica dele. Código em `kcm/appearance/` (ver o README dele).

## Especificação
- Página do módulo com: alternador claro/escuro, interruptor de vidro fosco, intensidade do blur (dentro dos limites do design), cor de destaque (5 opções de `design/tokens.json`).
- Prévia ao vivo: aplicar na hora e permitir **Desfazer** por 10 segundos.
- Todas as ações via `danos-appearance` (uma única fonte de lógica), nunca duplicando a lógica no app.
- Acessível: navegação por teclado, textos traduzíveis (pt-BR e en-US), segue o tema.
- Entrada em Configurações do Sistema, categoria Aparência. Ícone padrão do Breeze enquanto o ícone próprio ({{C11}}) não existe (provisório).
- Design: só componentes padrão do Kirigami e do Breeze, cores e espaçamentos do tema do Plasma. Nenhum valor novo de design sem decisão do dono; o que falta fica marcado como provisório no PR.

## Fatias
1. **Esqueleto:** KCM em C++/QML, alternador claro/escuro, interruptor de vidro fosco, Desfazer por 10 s, tradução pt-BR e en-US, pacote `.deb` do módulo e job de CI (`kcm`).
2. **Seguinte:** intensidade do blur (limites do design, aguarda decisão do dono) e cor de destaque (5 opções de `design/tokens.json`). O CLI precisa ganhar os comandos correspondentes antes.
3. **Fechamento:** módulo na ISO (#19), ícone próprio (#39) e teste manual completo.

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
