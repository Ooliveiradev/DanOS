# Idiomas pt-BR e en-US e teclados

Issue #25 (RNF07). O DanOS é bilíngue: o live e o instalado funcionam em português do Brasil e em inglês dos EUA, com teclado ABNT2 ou US, **sem rede**.

## O que a ISO faz

| Parte | Onde | O que garante |
|---|---|---|
| Pacotes de idioma | `iso/config/package-lists/idiomas.list.chroot` | pt-BR dentro da ISO (decisão do dono, R25-3): `language-pack-pt`, `-pt-base`, `language-pack-gnome-pt`, `-gnome-pt-base`, `language-pack-kde-pt`, `hunspell-pt-br`, `hyphen-pt-br`. En-US: o que a base já tem (`language-pack-en`, `-en-base`, `hunspell-en-us`) mais `language-pack-gnome-en(-base)` e `language-pack-kde-en`, declarados. |
| Locales | pacotes acima + `locales` | `pt_BR.UTF-8` e `en_US.UTF-8` gerados. |
| Firefox | `firefox-l10n-pt-br` (hook `0105`, #22) | Português no Firefox. O inglês dos EUA é o idioma de origem do navegador e não precisa de pacote. |
| Menu de boot | `scripts/locale-tree.sh` (chamado por `scripts/build-iso.sh` depois da marca) | Duas entradas no GRUB (BIOS e UEFI leem o mesmo `/boot/grub/grub.cfg`; a base não tem isolinux): **"Try or Install DanOS (Português do Brasil, teclado ABNT2)"**, a primeira e a padrão, e **"Try or Install DanOS (English (US), US keyboard)"**. As entradas de gráficos seguros e OEM da base sobem em português. O `loopback.cfg` recebe o mesmo. |
| Teclado da sessão Wayland | `iso/config/includes.chroot/etc/xdg/plasma-workspace/env/51-danos-teclado.sh` | O KWin só segue o `/etc/default/keyboard` no login (greeter). Na sessão do usuário ele lê o `kxkbrc` e, sem layout nele (usuário live novo), usa `XKB_DEFAULT_LAYOUT` e, sem ele, `us` (`kwin/src/xkb.cpp`, Plasma 6.6). O script repassa o `XKBLAYOUT` e o `XKBVARIANT` que o casper grava a partir do menu de boot. Com o `kxkbrc` preenchido (Configurações → Teclado) o KWin ignora o ambiente: a escolha do usuário vence. Lê o arquivo com `sed`, sem executá-lo, e só aceita valor de layout válido. |
| Conferência da imagem | hook `iso/config/hooks/normal/0270-idiomas.hook.chroot` | A build reprova se faltar: locale gerado, tradução pt_BR do Dolphin, Konsole, Plasma, Configurações e do módulo Idioma e região, catálogos do `language-pack-pt-base`, dicionários hunspell pt_BR e en_US, hifenização pt_BR, Firefox pt-BR, layout `br` (com `ç` e a variante `abnt2`) e `us` (variante `intl`) no `xkb-data` e na lista do `evdev.xml`. |
| Boot real | `danos-boot-session-probe` e `scripts/boot-test.sh` | A sonda escreve `DANOS-IDIOMA lang=… locale=… xkbenv=… kwin=… layout=…` (`xkbenv` é o `XKB_DEFAULT_LAYOUT` que o KWin recebeu; `kwin`, o layout em uso segundo o kded do teclado, só no log e `n/d` se o módulo não estiver carregado; `layout`, o do `/etc/default/keyboard`). O `boot-test` reprova com `idioma-errado` se o Plasma não recebeu `LANG=pt_BR.UTF-8`, o KWin não recebeu `XKB_DEFAULT_LAYOUT=br` ou o casper não gravou o layout `br` (a entrada que o teste usa é a primeira). |

## Como o idioma é escolhido

- **Live:** pelo menu de boot. As entradas passam `locale=pt_BR.UTF-8 keyboard-configuration/layoutcode=br` (ou `en_US.UTF-8` e `us`) ao casper, que grava `/etc/default/locale` e `/etc/default/keyboard` (`casper-bottom/14locales` e `19keyboard`). Os parâmetros ficam **antes** de `---`: o que vem depois é copiado para o sistema instalado, e lá quem decide é o instalador. A imagem em si não fixa idioma (`/etc/default/locale` da imagem não pode apontar para o português; o hook confere).
- **Instalador:** o Calamares da base (módulos `locale` e `keyboard`) parte do idioma e do teclado da sessão live e deixa o usuário trocar. Como os pacotes já estão na ISO, a instalação em pt-BR não depende de rede; o `try_install` de `language-pack-*` do Calamares da base continua valendo e baixa só o que faltar quando houver rede. A configuração própria (#46, `docs/instalador-calamares.md`) torna isso explícito: sem GeoIP, o fuso inicial é `America/Sao_Paulo` e o teclado parte do layout em uso no live (`guessLayout: false` no `keyboard.conf`); o `packages.conf` mantém o `try_install` de `language-pack-$LOCALE` (sem `hunspell-$LOCALE`: o `$LOCALE` é só a língua, `pt`, e não existe `hunspell-pt`; o `hunspell-pt-br` já está na ISO). O teste na VM (R28-1) achou dois defeitos aqui, corrigidos: a tela de teclado mostrava English (US) no live pt-BR, porque o Calamares lê o layout no Xwayland, que não segue o KWin (o `teclado-xwayland`, no autostart do live e detectado por `/rofs/etc`, passa o layout do `/etc/default/keyboard` ao Xwayland); e instalar em English (US) com o fuso inicial São Paulo deixava os formatos em pt-BR, porque o Calamares os escolhe pelo país do fuso (o passo `danos-formatos` faz os formatos seguirem o idioma quando o fuso fica o inicial). Detalhes em `docs/instalador-calamares.md`. **A confirmar na VM** (roteiro abaixo).
- **Depois de instalado:** Configurações → Idioma e região (`kcm_regionandlang`) e Teclado (`kcm_keyboard`), hospedados pelo app de Configurações (`docs/configuracoes-paginas.md`).
- **Padrão do dono:** a entrada pt-BR/ABNT2 como primeira (padrão) é uma escolha do dono, registrada no PR. Para mudar, troque a ordem e os valores em `scripts/locale-tree.sh` (`PT_ARGS`, `EN_ARGS`); o `boot-test` e a sonda esperam o pt-BR na primeira entrada.

## Teclados

O `xkb-data` da base traz `br` (ABNT2, com `ç`) e `us` (com as variantes `intl` e `altgr-intl`, para quem digita acentos num teclado US). O live en-US sobe com `us` simples; o usuário escolhe a variante internacional no instalador ou em Configurações → Teclado. O método de entrada para outros idiomas (`ibus`, `fcitx5`, `im-config`) está fora do escopo.

### O env do teclado no live e no sistema instalado

O `51-danos-teclado.sh` está no squashfs, então vai também para o sistema instalado. Ele só **lê** o `/etc/default/keyboard` (nunca escreve em arquivo do usuário) e roda a cada login:

- **Live:** o arquivo é o que o casper gravou a partir do menu de boot (`br` ou `us`).
- **Instalado:** o arquivo é o que o Calamares gravou com a escolha da tela de teclado. Um usuário sem `kxkbrc` (primeiro login) abre a sessão nesse layout em vez de `us`. **A confirmar na VM** (roteiro, item 4).
- **Quem muda o teclado nas Configurações não é sobrescrito:** o KCM grava `LayoutList` no `kxkbrc`; com `LayoutList` preenchido o KWin usa o `kxkbrc` e ignora `XKB_DEFAULT_LAYOUT` (`Xkb::loadKeymapFromConfig`, só cai no ambiente quando a lista está vazia). O script não escreve no `kxkbrc` e não reaplica nada no login, então a escolha do usuário continua valendo depois de sair e entrar.
- **Instalado, modelo:** o Calamares grava `XKBMODEL="pc105"` (não lê o modelo do Xwayland). O passo `danos-teclado` (`herdar-modelo-teclado`, R29-3) faz o instalado herdar o modelo do live: `abnt2` na entrada pt-BR (a tecla extra `/ ?` do ABNT2 só existe nesse modelo) e `pc105` na English. O `51-danos-teclado.sh` também repassa o modelo ao KWin (`XKB_DEFAULT_MODEL`, só sem `Model=` no `kxkbrc` do usuário e com o mesmo filtro de caracteres do layout), mas no Plasma 6.6 o `Xkb::loadKeymapFromConfig` usa `Model` do `kxkbrc` com padrão `pc104` (não vazio), e só um `Model=` vazio ou o caminho `loadDefaultKeymap` leem `XKB_DEFAULT_MODEL` (`applyEnvironmentRules`, `kwin/src/xkb.cpp`). Por isso o `herdar-modelo-teclado` grava também `[Layout] Model=abnt2` em `/etc/xdg/kxkbrc` do instalado (padrão do sistema do KConfig, preservando as outras chaves; só quando o modelo é herdado, ou seja, pt-BR; na English nada é criado). O `~/.config/kxkbrc` do usuário vale sobre ele, então trocar o modelo em Configurações continua funcionando. A tecla `/ ?` no Plasma Wayland **a confirmar na VM**: `Model=abnt2` em `/etc/xdg/kxkbrc` e `XKB_DEFAULT_MODEL=abnt2` no ambiente da sessão. **A confirmar na VM:** `XKBMODEL="abnt2"` no `/etc/default/keyboard` do instalado em pt-BR e `pc105` na English.
- **Fora do que o script repassa:** `XKBMODEL` e `XKBOPTIONS` do `/etc/default/keyboard` não vão ao KWin (só layout e variante). Opções como a tecla de alternar grupos se configuram em Configurações → Teclado.

## Tamanho (RNF02)

Medido no índice do Ubuntu `resolute` (`archive.ubuntu.com`, `resolute` e `resolute-updates`, em 2026-12; `Installed-Size` e `Size` do `Packages`):

| Pacote | Instalado | `.deb` |
|---|---|---|
| `language-pack-pt-base` | 18,2 MiB | 4,3 MB |
| `language-pack-gnome-pt-base` | 12,8 MiB | 2,4 MB |
| `hunspell-pt-br` | 9,4 MiB | 2,5 MB |
| `language-pack-gnome-en-base` | 1,8 MiB | 0,26 MB |
| `hyphen-pt-br` | 0,4 MiB | 0,05 MB |
| `language-pack-pt`, `-gnome-pt`, `-kde-pt`, `-kde-en`, `-gnome-en` (metapacotes) | ~0,04 MiB | ~10 kB |
| **Soma** | **~43 MiB** | **~9,6 MB** |

**Efeito colateral tratado:** o live agora sobe em pt-BR e as sondas do `boot-test` leem a saída de comandos em inglês (o `ufw status` dizia `Status: ativo` e o teste reprovou com `firewall-desligado` na primeira build deste PR); as quatro units das sondas (`danos-boot-*.service`) passam a rodar com `LC_ALL=C`.

Tudo é arquivo de dados (`.mo`, dicionários, lista de locales). Sem serviço, sem porta de rede, sem pacote `-dev`. O acréscimo real à ISO (squashfs xz) está no PR, medido pelo `build-iso` (tamanho da ISO e número de pacotes contra a `main`).

## Adicionar outro idioma

1. Acrescente a `iso/config/package-lists/idiomas.list.chroot` os pacotes do idioma `XX`: `language-pack-XX`, `language-pack-XX-base`, `language-pack-gnome-XX`, `language-pack-gnome-XX-base`, `language-pack-kde-XX`, `hunspell-XX` (o nome varia: `scripts/check-packages.sh` reprova nome que não existe) e, para o Firefox, `firefox-l10n-XX` no hook `0105`.
2. Gere o locale: o `language-pack-XX-base` o lista em `/var/lib/locales/supported.d/XX`.
3. No hook `0270-idiomas`, acrescente a conferência do locale, de um catálogo `.mo` e do dicionário do idioma novo.
4. Para aparecer no menu de boot, acrescente uma entrada em `scripts/locale-tree.sh` (`locale=XX_YY.UTF-8` e o `layoutcode` do teclado). Cada idioma novo soma o tamanho dos pacotes acima: meça no PR (limite da ISO: 3,5 GiB).
5. Teste em `tests/iso/idiomas.bats`.

## Testes

- **CI:** `tests/iso/idiomas.bats` (T-IDIOMA-01 a 38): o hook sobre um rootfs de mentira (cada item que falta reprova), a lista de pacotes e o menu do GRUB sobre cópias reais do `grub.cfg` e do `loopback.cfg` da base 26.04.1 (`tests/iso/fixtures/`). Na build, o hook `0270` e `scripts/locale-tree.sh check`. No `boot-test`, `DANOS-IDIOMA`.
- **Roteiro do dono (VM ou hardware, não executado):**
  1. Boot BIOS e UEFI: o menu mostra as duas entradas, a de português primeiro.
  2. Entrada pt-BR: Plasma, Dolphin, Konsole, Configurações e Firefox em português; digitar `ç` e `ção` no teclado ABNT2; `locale` mostra `pt_BR.UTF-8`.
  3. Entrada English (US): tudo em inglês; teclado US.
  4. Instalar em pt-BR **sem rede**: o Calamares abre em português, a tela de teclado mostra `Portuguese (Brazil)`; o instalado abre em português e o corretor (Kate, Sonnet) sublinha uma palavra errada em pt-BR.
  5. Instalar em en-US: idem em inglês, inclusive os formatos sem mexer no fuso (`/etc/default/locale` com `LC_*=en_US.UTF-8`, data do SDDM em inglês). Configurações → Idioma e região troca o idioma e avisa que vale no próximo login.
  6. Escolher `English (US)` com variante `intl` no instalador e digitar `'` + `c` (`ç`).
  7. No instalado, trocar o layout em Configurações → Teclado, sair e entrar: o layout escolhido continua (o `51-danos-teclado.sh` não o sobrescreve).
