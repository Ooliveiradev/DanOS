---
key: EC
---
Entregar a identidade visual do DanOS: tema claro e escuro com vidro fosco opcional, aplicável em tempo real, sem fork de componentes do KDE. Especificação visual em `docs/05-design-visual.md`.

## Definição de pronto do épico
- [ ] Uma única fonte de verdade para cores e medidas (`design/tokens.json`), da qual saem esquemas de cores, temas, terminal e GRUB.
- [ ] `danos-appearance dark|light|blur on|off` altera a aparência inteira sem logout, em Plasma Wayland e X11.
- [ ] Com o vidro desligado, o visual continua coerente (superfícies opacas nas mesmas cores).
- [ ] Contraste de texto de pelo menos 4,5:1 medido nos pares do design, inclusive com o vidro ligado sobre o pior fundo.
- [ ] Arte própria (papéis de parede, logo, ícones) com licença CC BY-SA 4.0 e fontes editáveis no repositório.

## Fatos verificados que moldam este épico
Fonte: documentação oficial do KDE (`develop.kde.org`, "Understanding Plasma Styles") e índice de pacotes do Ubuntu 26.04.
- Um Plasma Style fica em `/usr/share/plasma/desktoptheme/<id>/`, descrito por `metadata.json`. Pastas: `dialogs/`, `widgets/`, `icons/`, `opaque/` (ambientes sem composição) e **`translucent/` (usada quando contraste e blur de fundo estão disponíveis)**. SVGs ausentes caem no tema Breeze.
- O `plasmarc` do tema aceita `[BlurBehindEffect] enabled=false` e `[ContrastEffect]` (`enabled`, `contrast`, `intensity`, `saturation`).
- Ao mudar SVGs, a `Version` do `metadata.json` deve subir para o Plasma renovar o cache.
- Comandos no 26.04: `plasma-apply-colorscheme`, `plasma-apply-desktoptheme`, `plasma-apply-lookandfeel` e `lookandfeeltool` vêm de `plasma-workspace`. `kwriteconfig6` vem de `libkf6config-bin`.
- A base 24.04 só traz Plasma 5.27. As issues deste épico assumem a base 26.04 com Plasma 6 ({{A2}}).

## Riscos a testar cedo (relatos de comunidade, **não** confirmados por nós)
- **Bug dos cantos:** blur com janelas de cantos arredondados pode deixar os cantos do blur quadrados. Há forks do efeito para isso. Testar com raio de 12 px e, se necessário, reduzir o raio ou ajustar a máscara ({{C2}}).
- **Legibilidade em opacidade baixa:** relatos indicam que, no Plasma 6, a opacidade do blur depende da opacidade da janela e que perto de 80% o texto de trás começa a aparecer. A opacidade de 60% do design pode precisar subir ({{C15}}).
- **Derivação do Breeze:** qualquer arquivo copiado do Breeze mantém a licença original (LGPL/GPL). Registrar em `THIRD-PARTY.md`.

## Ordem sugerida
{{C1}} tokens e cores, {{C6}} fontes, {{C7}} `danos-appearance`, {{C2}} e {{C3}} tema do Plasma, {{C5}} Konsole, {{C4}} Look and Feel, {{C15}} contraste, {{C8}} sem 3D, {{C13}} login, {{C14}} boot, {{C10}} papéis de parede, {{C11}} ícones, {{C12}} marca, {{C9}} app gráfico, {{C16}} horário.
