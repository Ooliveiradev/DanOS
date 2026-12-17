---
key: C10
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF15
**Dependências:** {{C1}}

## Problema
O papel de parede é o que aparece **atrás** do vidro fosco. Ele define o visual do blur e a legibilidade. Papéis de parede genéricos (ou com muito detalhe) deixam o efeito feio.

## Escopo
Criar papéis de parede próprios, em versões clara e escura, com licença CC BY-SA 4.0 e fonte editável no repositório.

## Especificação
- Dois estilos: **escuro** e **claro**, com formas suaves e áreas de cor contínuas (o blur realça gradientes, não detalhes).
- Resoluções: 3840x2160 (16:9) e 3440x1440 (ultrawide) no mínimo. Entregar também versões menores se o pacote ficar grande.
- Arquivo-fonte editável (SVG, XCF ou Blend) em `artwork/wallpapers/src/`.
- Empacotamento como pacote de papel de parede do KDE em `/usr/share/wallpapers/<nome>/`, com `metadata.json` e imagens em `contents/images/` (e `contents/images_dark/` para a variante escura). **Confirmar a estrutura** na documentação do KDE antes de empacotar.
- Formatos: JPG de alta qualidade ou WebP para fotos/gradientes grandes, PNG só se houver transparência. Registrar o tamanho do pacote para o orçamento de {{H4}}.
- Requisitos de contraste: testar com os tokens de {{C1}} e o vidro ligado ({{C15}}).
- Autoria e licença registradas em `artwork/README.md`.

## Tarefas
- [ ] Moodboard e escolha de paleta a partir dos tokens
- [ ] Criar os papéis claro e escuro, em 16:9 e ultrawide
- [ ] Empacotar em `danos-theme` ({{A9}})
- [ ] Padrão: escuro como padrão do usuário novo, claro quando o tema for claro
- [ ] Teste de legibilidade do painel sobre os dois papéis

## Critérios de aceite
- [ ] Pacote instalado e selecionável nas Configurações
- [ ] Fontes editáveis no repositório
- [ ] Contraste AA mantido sobre ambos
