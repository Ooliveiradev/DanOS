---
key: C2
size: L
---
**Épico:** {{EC}}
**Requisitos:** RF10, RF22
**Dependências:** {{A2}}, {{C1}}

## Problema
O vidro fosco do painel, dos menus, das janelas do sistema e dos popups vem do **Plasma Style** (SVGs) somado ao efeito de blur do KWin. É a peça central da identidade do DanOS e a mais arriscada visualmente.

## Dados verificados (documentação do KDE)
- Plasma Style em `/usr/share/plasma/desktoptheme/<id>/` com `metadata.json` (`KPlugin.Id` igual ao nome da pasta, `X-Plasma-API`).
- A pasta **`translucent/`** guarda as imagens usadas quando contraste e blur de fundo estão disponíveis.
- O `plasmarc` aceita `[BlurBehindEffect]` e `[ContrastEffect]`.
- Arquivos SVG ausentes caem no Breeze. Dá para começar sobrescrevendo só o necessário.

## Escopo
Criar o tema `danos` (nome final a definir) com as imagens **translúcidas** de: fundo de diálogos, fundo do painel, tooltips, menus e popups.

Esta issue e {{C3}} podem terminar em um **único tema** com `translucent/` (vidro) e as imagens base (sólidas), **se** o Plasma trocar de conjunto quando o blur do KWin é desativado. Isso precisa ser testado primeiro (ver tarefa 1).

## Especificação
- **Ponto de partida:** copiar do Breeze instalado só os SVGs que vamos alterar, com a licença original registrada em `THIRD-PARTY.md`.
- **Aparência:** fundo `surface-glass` (tokens de {{C1}}), borda `border-subtle` de 1 px, raio de 12 px, sombra 0 8 24 px a 25% preto.
- **Efeitos:** `plasmarc` com `[BlurBehindEffect] enabled=true` e, se necessário para leitura, `[ContrastEffect]` com valores a ajustar na prática.
- **Intensidade do blur:** controlada pelo KWin (`kwinrc`, grupo do efeito de blur). Os nomes e a escala das chaves no Plasma 6.6 devem ser **confirmados** no sistema (`kreadconfig6`) antes de fixar `BlurStrength` e `NoiseStrength` do design.
- **Cache:** subir `Version` a cada mudança em SVG.

## Tarefas
- [ ] **Teste de decisão:** em uma VM com Plasma 6, criar um tema mínimo com `translucent/` e imagens base diferentes. Desativar o efeito de blur do KWin e ver se o Plasma passa a usar as imagens base. Registrar o resultado na issue.
- [ ] Estrutura do tema (`metadata.json`, `plasmarc`, pastas) em `packages/danos-theme/`
- [ ] SVGs do painel, diálogos, tooltips e menus em `translucent/`
- [ ] Testar o **bug dos cantos** com raio de 12 px; se aparecer, ajustar raio ou máscara e registrar
- [ ] Testar legibilidade com papel de parede claro e escuro e com opacidades de 60% a 85%; ajustar tokens e `docs/05`
- [ ] Capturas de tela em `docs/` para o guia

## Critérios de aceite
- [ ] T-APP-03: blur visível no painel e nos menus
- [ ] Texto legível com 4,5:1 ou mais em todos os fundos de teste ({{C15}})
- [ ] Sem artefatos nos cantos arredondados, ou limitação documentada
- [ ] Decisão "um tema ou dois" registrada e refletida em {{C3}}

## Riscos
- O comportamento do blur muda entre versões do KWin. Fixar a versão da base e testar a cada atualização do Plasma.
