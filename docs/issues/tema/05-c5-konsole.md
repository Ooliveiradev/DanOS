---
key: C5
size: S
---
**Épico:** {{EC}}
**Requisitos:** RF22
**Dependências:** {{C1}}, {{C6}}

## Problema
O terminal é onde quem desenvolve passa a maior parte do tempo. Precisa ser translúcido com leitura impecável, com fonte de código com ligaduras e cores coerentes com o sistema.

## Especificação
- Perfil `DanOS` do Konsole (arquivo `.profile`) com a fonte JetBrains Mono em 11 pt e ligaduras ativas.
- Esquemas de cores `DanOS Dark` e `DanOS Light` (arquivos `.colorscheme`), gerados dos tokens de {{C1}}: 16 cores ANSI, fundo e texto.
- Opacidade de 85% (token do design) e desfoque de fundo ligados, **se** a chave de blur do esquema de cores existir na versão do Konsole da base. Confirmar o nome da chave no Konsole instalado.
- Instalados em `/usr/share/konsole/`. Perfil padrão definido em `/etc/skel/.config/konsolerc`.
- Alternar claro/escuro: `danos-appearance` troca o esquema do perfil ({{C7}}).
- Com o vidro desligado: opacidade 100%.

## Tarefas
- [ ] Gerar `.colorscheme` a partir dos tokens (extensão de `gen-colorscheme.py`)
- [ ] Criar o perfil e definir como padrão
- [ ] Integrar com `danos-appearance`
- [ ] Verificar legibilidade com `vim`, `git diff`, `htop` e `ls --color`

## Critérios de aceite
- [ ] T-DEV-05 passa
- [ ] Ligaduras (`=>`, `!=`, `->`) aparecem corretamente
- [ ] Contraste do texto sobre o fundo translúcido medido em {{C15}}
