---
key: C7
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF11, RF12
**Dependências:** {{A6}}, {{C1}}, {{C3}}, {{C4}}

## Problema
`danos-appearance` é o coração do controle de aparência, mas hoje é um rascunho: foi escrito sem teste, sem base Plasma fixada e com chamadas ainda não validadas.

## Dados verificados (Ubuntu 26.04)
- `plasma-apply-colorscheme`, `plasma-apply-desktoptheme`, `plasma-apply-lookandfeel` e `lookandfeeltool`: pacote `plasma-workspace`.
- `kwriteconfig6`: pacote `libkf6config-bin`.
- `xdg-desktop-portal-kde` existe (6.6.7). É ele que expõe ao Flatpak e a apps modernos a preferência de esquema claro/escuro.
- `breeze-gtk-theme` e `kde-config-gtk-style` existem, para apps GTK seguirem o tema.

## Problemas conhecidos do script atual
1. Chama `kwriteconfig5` como alternativa. Com a base 26.04 isso não é necessário.
2. Chama `plasma-apply-desktoptheme --list-themes` e `plasma-apply-colorscheme --list-schemes` a cada execução. A saída e as opções devem ser conferidas no 26.04.
3. Alterna só o esquema de cores e o tema do shell, sem ícones, cursor, GTK nem terminal.
4. Sessão: somente Wayland (ADR 0003); apps X11 rodam via XWayland.
5. Não informa erro quando falta dependência.
6. Sem testes. {{A6}} cobre isso.

## Escopo
Reescrever o script com a lógica final e cobrir com os testes de {{A6}}. A interface em linha de comando continua: `dark`, `light`, `blur on|off`, `status`, `apply`.

## Especificação
- Aplicar a mudança com `plasma-apply-lookandfeel -a org.danos.dark|light` ({{C4}}) em vez de várias chamadas soltas. A troca de vidro segue o caso decidido em {{C3}}.
- **Blur:** o plugin de blur do KWin é ativado ou desativado e a configuração é recarregada por D-Bus (`org.kde.KWin`, caminho `/KWin`, método `reconfigure`). Confirmar nomes das chaves com `kreadconfig6` no sistema.
- **GTK, Flatpak e Electron:** garantir que a preferência claro/escuro chegue pelo portal (`xdg-desktop-portal-kde`) e que o tema GTK acompanhe (`kde-config-gtk-style`).
- **Konsole:** trocar o esquema do perfil ({{C5}}).
- **Estado:** `~/.config/danos/appearance.conf`, lido de forma segura (**sem `source`** do arquivo: analisar linha a linha e validar valores, evitando execução de código se o arquivo for alterado).
- **Autostart:** reaplicar no login sem causar flash visual.
- **Erros:** mensagens em pt-BR com o pacote que falta.
- **Idempotência:** rodar duas vezes seguidas não muda nada nem emite erro.

## Tarefas
- [ ] Ler o estado sem `source` (parser com validação)
- [ ] Reescrever a aplicação com `plasma-apply-lookandfeel`
- [ ] Integração GTK/portal/Konsole
- [ ] Mensagens de erro e `--help` em pt-BR
- [ ] Verificar na sessão Wayland, incluindo um app X11 via XWayland
- [ ] Todos os casos T-APP-10 a T-APP-19 verdes
- [ ] `shellcheck` limpo

## Critérios de aceite
- [ ] T-APP-01 a T-APP-04 passam em VM com Plasma 6
- [ ] Alternar claro/escuro altera apps Qt, GTK e Flatpak abertos sem reiniciar
- [ ] Arquivo de estado malicioso não executa comandos (teste automatizado)
