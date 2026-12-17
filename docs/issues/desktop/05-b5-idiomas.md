---
key: B5
size: M
---
**Épico:** {{EB}}
**Requisitos:** RNF07
**Dependências:** {{B1}}

## Problema
O DanOS é bilíngue (pt-BR e en-US). Isso envolve o idioma da interface, os formatos regionais, o corretor ortográfico, o teclado e os pacotes de idioma de cada aplicativo, e cada um é um pacote diferente.

## Dados verificados (24.04 e 26.04)
Existem: `language-pack-pt`, `language-pack-pt-base`, `language-pack-kde-pt`, `hunspell-pt-br`, `locales`, `keyboard-configuration`, `console-setup`.
A configuração de referência do Kubuntu 26.04 instala, no módulo `packages` com `try_install`, os pacotes `language-pack-$LOCALE`, `language-pack-gnome-$LOCALE`, `language-pack-kde-$LOCALE`, `hunspell-$LOCALE`, `libreoffice-help-$LOCALE` e `libreoffice-l10n-$LOCALE`. É uma referência de abordagem (arquivo GPL-3+, não copiar). Usar `try_install` evita que a instalação falhe quando um pacote de idioma não existe.
O pacote de idioma do Firefox depende do repositório da Mozilla ({{B2}}) e **não foi verificado**.

## Especificação
- **Locales gerados na ISO:** `pt_BR.UTF-8` e `en_US.UTF-8`.
- **Idioma padrão:** selecionado no menu de boot e no instalador. O Calamares usa os módulos `locale` e `keyboard`.
- **Pacotes por idioma:** `language-pack-pt`, `language-pack-kde-pt` e `hunspell-pt-br` instalados quando o idioma escolhido for pt-BR. Para en-US, os pacotes `language-pack-en*` equivalentes (confirmar nomes).
- **Teclados:** layout `br` (ABNT2) e `us`, com seleção no instalador e nas Configurações. Método de entrada para outros idiomas não faz parte do padrão (ver `im-config`, `ibus` e `fcitx5` nos arquivos, mas fora do escopo).
- **Formatos:** data, hora e moeda conforme o idioma. Fuso horário no instalador.
- **Idioma de aplicativos instalados depois:** o Discover e o `apt` já escolhem o pacote de idioma pela configuração do sistema (confirmar o comportamento de `check-language-support`).

## Tarefas
- [ ] Gerar os locales na ISO e definir `LANG` padrão por escolha do usuário
- [ ] Instalar os pacotes de idioma condicionalmente (instalador, módulo `packages`)
- [ ] Verificar Firefox, Dolphin, Konsole, Configurações e o instalador nos dois idiomas
- [ ] Verificar os dois layouts de teclado
- [ ] Documentar como adicionar outro idioma

## Critérios de aceite
- [ ] Instalar em pt-BR resulta em interface 100% em português nos apps incluídos
- [ ] Instalar em en-US resulta em interface em inglês
- [ ] Teclado ABNT2 digita acentos e `ç` corretamente
