# Tema do DanOS para o Plasma (`danos-theme`)

Pacote `.deb` `danos-theme` (início da #19). Instala:

| Item | Destino | Origem |
|---|---|---|
| Plasma Styles `danos-glass-dark`, `danos-glass-light`, `danos-solid-dark`, `danos-solid-light` | `/usr/share/plasma/desktoptheme/` | **gerados** por `tools/gen-plasma-theme.py` |
| Esquemas de cores `DanOSDark` e `DanOSLight` | `/usr/share/color-schemes/` | **gerados** por `tools/gen-colorscheme.py` (`color-schemes/`) |
| Look and Feel `org.danos.dark` e `org.danos.light` | `/usr/share/plasma/look-and-feel/` | à mão, em `look-and-feel/` |

## Plasma Styles

`danos-glass-dark`, `danos-glass-light` (vidro) e `danos-solid-dark`, `danos-solid-light` (opaco) são **gerados** por `tools/gen-plasma-theme.py` a partir de `design/tokens.json`. Não edite os arquivos à mão.

Há um tema por modo porque o Plasma não muda a opacidade nem a cor da borda de um SVG conforme o esquema de cores, e os tokens definem valores diferentes no escuro e no claro (`surface-glass` 70% e 65%; `border-subtle` branco e preto a 10%). O `danos-appearance` escolhe o tema do modo atual.

```bash
tools/gen-plasma-theme.py            # regenera
tools/gen-plasma-theme.py --check    # o CI falha se algo estiver desatualizado
```

Capturas reais: `docs/testes/capturas-tema.md`.

## Look and Feel `org.danos.dark` e `org.danos.light` (C4, #32)

Cada pacote tem `metadata.json` (`KPlugin.Id` igual ao nome da pasta, que o `plasma-apply-lookandfeel` exige), `contents/defaults` e `contents/layouts/org.kde.plasma.desktop-layout.js`. O formato de `defaults` foi copiado do Look and Feel do Breeze (`org.kde.breezedark`, plasma-workspace 6.6): grupos `[arquivo][Grupo]`.

| | `org.danos.dark` | `org.danos.light` |
|---|---|---|
| Esquema de cores | `DanOSDark` | `DanOSLight` |
| Plasma Style (vidro ligado) | `danos-glass-dark` | `danos-glass-light` |
| Ícones | `breeze-dark` | `breeze` |
| Estilo dos widgets, decoração, cursor | Breeze (`Breeze`, `org.kde.breeze`, `breeze_cursors`) | igual |
| Tela de abertura | nenhuma (`Theme=None`) | igual |
| Miniaturas do Tema global (contents/previews) | capturas da VM com 3D (**provisórias** até a #40) | igual, no modo claro |

```bash
plasma-apply-lookandfeel --apply org.danos.light   # cores, ícones, Plasma Style e cursor de uma vez
plasma-apply-lookandfeel --list                    # lista os pacotes Look and Feel
```

O comando **não reinicia a sessão** e **não muda o painel** (o layout só é aplicado com `--resetLayout`). O Plasma grava os valores do Look and Feel em `~/.config/kdedefaults/` e remove do `kdeglobals` do usuário as chaves que o tema controla; por isso voltar a `org.danos.dark` devolve o estado do tema (provado no CI em `tests/lookandfeel/plasma-real.sh`). Mudanças que o usuário fez à mão nessas chaves (por exemplo, o tema de ícones) se perdem ao trocar de tema. O painel do usuário fica como está: o `danos-appearance` nunca passa `--resetLayout` (sem ele o `plasma-apply-lookandfeel` aplica só o grupo Aparência, sem o layout; fonte: `lnftool.cpp`, plasma-workspace) e não usa o `lookandfeeltool`, que também recria o layout.

O `danos-appearance dark` e `light` chamam o `plasma-apply-lookandfeel` quando ele e o pacote existem, e depois aplicam o esquema, a cor de destaque e o Plasma Style do vidro (`blur on`) ou do opaco (`blur off`). Sem o Look and Feel, o caminho antigo segue sozinho. `apply` (login), `blur`, `accent` e `blur-strength` não reaplicam o Look and Feel.

**Troca feita fora do danos-appearance** (KCM Tema global, plasma-apply-lookandfeel): o Plasma grava o escolhido em kdeglobals, [KDE] LookAndFeelPackage. Antes de qualquer comando que leia o estado (pply do login, status, lur, ccent, lur-strength), o danos-appearance lê essa chave; se for org.danos.dark ou org.danos.light, instalado, e diferente do THEME salvo, o THEME passa a ser o escolhido (o pply também o grava em ppearance.conf). Sem isso o pply do login desfazia a escolha do usuário (defeito visto na VM com 3D). Outro Look and Feel, sem a chave ou sem o pacote instalado: nada muda. O formato do status --json não muda.

### Usuário novo

A ISO leva em `/etc/skel/.config/` o `kdeglobals` (`LookAndFeelPackage=org.danos.dark`, `DefaultLightLookAndFeel`, `DefaultDarkLookAndFeel`), o `plasmarc` (`danos-glass-dark`) e `kdedefaults/` (o que o Plasma grava ao aplicar o tema escuro). Isso substitui o tema padrão da base: o do Kubuntu vem de `/usr/share/kubuntu-default-settings/kf5-settings` (via `XDG_CONFIG_DIRS`, prioridade menor que a pasta do usuário). Esses arquivos moram em `iso/config/includes.chroot` até o pacote `danos-defaults` existir (#19). Um teste confere que `kdedefaults/` bate com `contents/defaults`.

### Layout padrão do painel

`org.kde.plasma.desktop-layout.js` cria uma barra **flutuante e translúcida** (`floating`, `opacity = translucent`), com 44 px de altura (`design/tokens.json`, `panel.height`, conferido por teste), na parte de baixo: espaçador, lançador, tarefas só com ícones, espaçador, bandeja do sistema e relógio. É o layout "padrão" da CF17 (nome provisório); os outros 2 layouts ficam para a CF16 e a CF17. O Plasma aplica o layout só quando o usuário ainda não tem painel (primeira entrada).

### Limites conhecidos

- **Tela de abertura:** o Plasma 6.6 grava `Engine=KSplashQML` sempre que aplica um Look and Feel (há um `TODO` no código dele para "nenhuma"). Com `Theme=None` o `ksplashqml` não acha o tema e não mostra nada, mas isso **não foi visto em tela**: confirmar na VM (`docs/testes/look-and-feel.md`). Usuário novo começa com `Engine=none` em `kdedefaults/ksplashrc`.
- O cursor muda na hora nos aplicativos do Plasma, mas aplicativos já abertos de outros kits (GTK, Electron) só pegam a mudança ao serem reabertos.
- Os ícones centralizados ficam no centro do **espaço livre** entre os dois espaçadores, não da tela: a bandeja e o relógio à direita deslocam o grupo por metade da largura deles.
- A margem de 8 px de `design/tokens.json` (`panel.margin`) é a que o Plasma usa em painéis flutuantes; o layout não a define.

### Pendências do dono (fora do que `docs/05-design-visual.md` define)

| Item | Estado hoje | Issue |
|---|---|---|
| Ícones | Breeze (`breeze`, `breeze-dark`), como diz `docs/05` até os ícones próprios (v0.2) | #39 |
| Cursor | Breeze (`breeze_cursors`) | sem issue |
| Papel de parede | o atual (`/usr/share/wallpapers/Kubuntu`), escrito em `defaults` e no layout | #38 |
| Ícone do menu de aplicativos | `start-here-kde-symbolic`, ícone genérico do Breeze (antes era o do Kubuntu) | #40 |
| Estilo dos widgets e decoração de janela | Breeze; os raios de 12 px e 8 px de `docs/05` não se aplicam a eles | sem issue |
| Tela de abertura | nenhuma (`Theme=None`), como antes; ver o limite abaixo | #14 |
| Fontes (interface, menu, barra de ferramentas, largura fixa, títulos de janela e `smallestReadableFont`) | padrão do sistema. O Look and Feel não grava chave de fonte; `docs/05` define Inter e JetBrains Mono, que entram com a C6 | C6 |
| Miniaturas do Tema global | provisórias: capturas da VM com 3D (`contents/previews`), com o papel de parede e os ícones atuais; arte própria depois da #38, #39 e #40 | #40 |
| Tela de abertura durante o login | `Theme=None` configurado, mas **não foi vista** na tela (a captura da VM com 3D não pega o login) | #14 |
| `danos-appearance-kcm` | não vem na ISO; o seletor Aparência do DanOS só existe depois do pacote | #138 |
| Navegador padrão | a ISO não tem navegador; o lançador `preferred://browser` abre o Kate até o Firefox voltar | #22 |
| Lançadores da barra de tarefas | Configurações, Discover, Dolphin, Konsole e navegador padrão | CF17 |
| Nome "DanOS Escuro" e "DanOS Claro" | provisório, em pt-BR com `Name[en]` | — |

## Teste

```bash
python3 -m pytest -q tests/lookandfeel    # metadata.json, defaults, layout, /etc/skel, debian/
bats tests/appearance                     # danos-appearance com os comandos do Plasma trocados por stubs
scripts/build-debs.sh danos-theme         # gera .build/debs/danos-theme_0.1.0-1_all.deb
```

O workflow `danos-theme` roda isso, passa o `lintian` (`scripts/lintian-gate.sh`) e instala o `.deb` em um contêiner Ubuntu 26.04 com o Plasma 6.6 real para trocar de tema, rodar o `danos-appearance` e remover o pacote sem resíduos. Roteiro manual do dono (VM com 3D): `docs/testes/look-and-feel.md`.
