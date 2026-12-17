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
| Módulo de Configurações (KCM) em C++ com KDE Frameworks | Aparece dentro das Configurações do Sistema | Exige build C++ e os pacotes de desenvolvimento. No 26.04 existem `libkf6kcmutils-dev` e `libkirigami-dev`. |
| App independente em QML com PyQt6 | Rápido de iniciar. `python3-pyqt6` e `qml6-module-org-kde-kirigami` existem no 26.04 | Fica fora das Configurações. |
| App independente em C++/QML | Desempenho e integração | Mesmo custo de build do KCM |

Recomendação para começar: **app em QML com PyQt6**, que chama `danos-appearance`. Se a adoção justificar, migrar para KCM.

## Especificação
- Janela com: alternador claro/escuro, interruptor de vidro fosco, intensidade do blur (dentro dos limites do design), cor de destaque (5 opções de `design/tokens.json`).
- Prévia ao vivo: aplicar na hora e permitir **Desfazer** por 10 segundos.
- Todas as ações via `danos-appearance` (uma única fonte de lógica), nunca duplicando a lógica no app.
- Acessível: navegação por teclado, textos traduzíveis (pt-BR e en-US), segue o tema.
- Lançador em Configurações do Sistema ou menu de aplicativos, ícone próprio ({{C11}}).

## Tarefas
- [ ] Decidir KCM ou app (registrar a decisão)
- [ ] Protótipo QML com as quatro opções
- [ ] Integração com `danos-appearance` e a função Desfazer
- [ ] Tradução (pt-BR, en-US) com `gettext` ou o sistema do Qt
- [ ] Pacote `.deb` ({{A9}}) e entrada de menu
- [ ] Teste manual nos dois modos e com blur ligado e desligado

## Critérios de aceite
- [ ] Todas as ações do CLI possíveis pela interface
- [ ] Desfazer restaura o estado anterior
- [ ] Textos em pt-BR e en-US
