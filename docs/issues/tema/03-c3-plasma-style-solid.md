---
key: C3
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF12
**Dependências:** {{C2}}

## Problema
O usuário precisa poder desligar o vidro fosco e continuar com um visual bonito e coerente. "Sem efeito" não pode significar "tema quebrado" nem fundo transparente sem blur (ilegível).

## Escopo
Garantir, para cada elemento que ganha vidro em {{C2}}, uma versão **opaca** nas mesmas cores base.

## Especificação
Duas formas de entregar, a escolher com o resultado do teste de decisão de {{C2}}:
| Caso | Solução |
|---|---|
| O Plasma troca para as imagens base quando o blur do KWin é desativado | **Um tema.** `translucent/` com vidro, imagens base opacas. `danos-appearance blur off` só desativa o efeito. |
| O Plasma continua usando `translucent/` | **Dois temas** (`danos-glass`, `danos-solid`), e o script os alterna com `plasma-apply-desktoptheme`. |

Em qualquer caso:
- Superfícies opacas usam `surface-base` e `surface-raised` com 100% de opacidade, mesmo raio e borda, sem sombra translúcida.
- Konsole e demais apps com transparência própria seguem a mesma chave (ver {{C5}}).
- Hardware sem 3D ({{C8}}) usa este modo por padrão.

## Tarefas
- [ ] Gerar as imagens base conforme a decisão de {{C2}}
- [ ] Verificar cada elemento com blur ligado e desligado (painel, menu, tooltip, diálogo, popup, OSD)
- [ ] Tabela de verificação com capturas antes e depois
- [ ] Atualizar `danos-appearance` ({{C7}}) para o caso escolhido

## Critérios de aceite
- [ ] T-APP-02: com `blur off`, painel e menus opacos e legíveis
- [ ] Nenhum elemento fica transparente sem blur
- [ ] Alternar `blur on` e `blur off` repetidas vezes não deixa estado inconsistente
