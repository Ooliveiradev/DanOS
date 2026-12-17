---
key: C13
size: L
---
**Épico:** {{EC}}
**Requisitos:** RF10, RF15
**Dependências:** {{C1}}, {{C10}}, {{C12}}

## Problema
A tela de login é a primeira impressão do sistema instalado e roda **antes** do Plasma. Não há compositor para fazer blur em tempo real, então o vidro precisa ser pré-renderizado.

## Dados verificados
`sddm` (0.20 no 24.04, 0.21 no 26.04), `sddm-theme-breeze` e `kde-config-sddm` existem nas duas bases. O 26.04 usa o SDDM 0.21, que carrega temas em QML. A versão do Qt do SDDM na base deve ser confirmada antes de escrever o QML.

## Especificação
- **Tema:** `/usr/share/sddm/themes/danos/` com `metadata.desktop`, `Main.qml` e recursos. Partir do tema Breeze (licença a registrar em `THIRD-PARTY.md`).
- **Seleção:** `/etc/sddm.conf.d/` com `[Theme] Current=danos`.
- **Visual:** papel de parede desfocado **pré-renderizado**, painel com `surface-glass` simulado por imagem, campo de senha com `accent` no foco, relógio em Inter, lista de usuários.
- **Modos claro e escuro:** o SDDM não lê o tema do usuário. Definir uma regra simples (padrão escuro, ou seguir o tema do sistema na hora da instalação).
- **Acessibilidade:** teclado, contraste AA, botão de teclado virtual e de acessibilidade.
- **Sessões:** somente Plasma Wayland (ADR 0003), sem sessão X11 na lista.
- **Fallback:** se o QML falhar, o SDDM cai no tema Breeze, e o sistema continua utilizável.

## Tarefas
- [ ] Copiar o Breeze para `packages/danos-theme/sddm/` e adaptar
- [ ] Pré-renderizar o fundo desfocado (script reprodutível a partir do papel de parede)
- [ ] Teste de login: usuário, senha, seleção de sessão, teclado
- [ ] Teste de falha: tema quebrado cai no Breeze
- [ ] Capturas e atualização de `docs/05-design-visual.md`

## Critérios de aceite
- [ ] Login funciona na sessão Wayland
- [ ] Contraste AA medido
- [ ] Fallback comprovado
