---
key: N2
parent: EJ
title: Tema do GRUB com a identidade do DanOS
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{EJ}}
**Requisitos:** RF10, RF15
**Dependências:** {{D5}}, {{C12}}

## Contexto
O menu do GRUB é a primeira coisa que o usuário de dual boot vê. Com o tema certo ele combina com o resto do sistema, sem trocar de bootloader.

## Especificação

### Visual
Seguir `docs/05-design-visual.md` (tokens de cor e tipografia). O GRUB não tem blur em tempo real, então o efeito de vidro é **pré-renderizado**: um papel de parede desfocado, com um painel translúcido (PNG com alfa) atrás do menu.

| Elemento | Especificação |
|---|---|
| Fundo | PNG 1920x1080 e 3840x2160 (o GRUB escala), versões clara e escura. |
| Painel do menu | Retângulo de cantos arredondados 12 px, `surface-glass`, PNG 9-patch (`menu_c.png`, `menu_n.png` etc.). |
| Itens | Ícone do sistema (DanOS, Windows, firmware UEFI, desligar) + texto. |
| Fonte | Inter, convertida com `grub-mkfont` (`.pf2`) em 16 e 20 pt. |
| Cor de destaque | `accent` do tema. |
| Temporizador | Barra de progresso fina no rodapé. |

### Integração
- Tema em `/boot/grub/themes/danos/` (arquivos `theme.txt`, `*.png`, `*.pf2`), empacotado em `danos-grub-theme`.
- `GRUB_THEME`, `GRUB_GFXMODE=auto`, `GRUB_GFXPAYLOAD_LINUX=keep`.
- Fallback automático para texto se o tema falhar.
- Resolução alta: carregar as fontes certas para telas 4K.

### Secure Boot
O tema fica fora do binário assinado do GRUB. Verificar que arquivos de tema são lidos normalmente sob Secure Boot.

### Acessibilidade
Contraste do texto com 4,5:1 sobre o painel. Navegação só por teclado, sem depender de mouse.

## Tarefas
- [ ] Criar arte (fundo claro e escuro, painel, ícones). Fonte editável em `artwork/grub/`
- [ ] `theme.txt` com menu, ícones, barra e mensagens
- [ ] Gerar fontes `.pf2` no build
- [ ] Empacotar e instalar com a ISO
- [ ] Testar em 1080p, 1440p e 4K, com Secure Boot ligado

## Critérios de aceite
- [ ] Menu com a identidade DanOS em VM OVMF e em hardware real
- [ ] Contraste AA medido
- [ ] Se o tema estiver corrompido, o menu de texto aparece e o boot continua
