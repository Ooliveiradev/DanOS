# Instalador: configuração própria do Calamares

Issue #46 (RF03, RNF06). O Calamares é só o motor: o comportamento vem do `settings.conf` (a sequência de módulos) e dos arquivos em `modules/`. O DanOS tem a configuração própria, escrita a partir da documentação do Calamares 3.3 (as chaves de cada módulo foram lidas nos arquivos de exemplo do Calamares 3.3.14, o da base). **Nenhum arquivo do `calamares-settings-kubuntu` (GPL-3+) foi copiado**: a configuração dele foi lida só como referência de comportamento (o que um Kubuntu precisa para instalar), e tudo aqui é MIT (`REUSE.toml`). Algumas listas curtas coincidem com as da base porque descrevem o mesmo sistema (montagens extras do chroot, nomes de pacote removidos, grupos padrão, nomes de usuário proibidos, opções do `libpwquality`): são fatos de funcionamento, não texto; comentários, estrutura e os demais valores são próprios.

## Onde está

| Arquivo | Papel |
|---|---|
| `iso/config/includes.chroot/etc/calamares/settings.conf` | Sequência de telas e de execução, instâncias. |
| `iso/config/includes.chroot/etc/calamares/modules/*.conf` | Um arquivo por módulo (lista abaixo). |
| `iso/config/includes.chroot/usr/lib/danos/instalador/copiar-logs` | Grava os registros em `/var/log/danos-installer/` do sistema novo. |
| `iso/config/includes.chroot/usr/lib/danos/instalador/teclado-xwayland` e `etc/xdg/autostart/danos-teclado-xwayland.desktop` | **Só no live:** passa ao Xwayland o layout do `/etc/default/keyboard` (o do menu de boot), que a tela de teclado lê. |
| `iso/config/includes.chroot/usr/lib/danos/instalador/ajustar-formatos` | Passo `danos-formatos`: com o fuso inicial, os formatos regionais seguem o idioma (abaixo). |
| `iso/config/includes.chroot/usr/lib/danos/instalador/herdar-modelo-teclado` e `modules/shellprocess_danos-teclado.conf` | Passo `danos-teclado`, logo depois do `keyboard`, no live: o sistema instalado herda o modelo de teclado do live (`abnt2` na entrada pt-BR). |
| `iso/config/hooks/normal/0300-instalador-calamares.hook.chroot` | Na build: imprime a configuração efetiva, apaga as sobras da base e **reprova a build** se algo faltar ou mudar. |
| `tests/iso/instalador-calamares.bats` | T-CAL-01 a 38: os mesmos conferidos sobre um rootfs de mentira, com os arquivos reais. |

O `includes.chroot` entra depois dos pacotes e **sobrescreve** os arquivos de mesmo caminho que o `calamares-settings-kubuntu` traz. O pacote continua na ISO por um motivo só: ele ainda entrega o branding `kubuntu` (textos já trocados para DanOS pelo hook `0130`) e o atalho `kubuntu-calamares.desktop`. **Quando a #45 trouxer branding e atalho próprios, o pacote sai da ISO** (ADR 0002, condição 2). Até lá o hook `0300` apaga o que sobra dele e o DanOS não usa: o modo OEM (`oemconfig.tar.gz`, 8 MB, `oemid`, `users.conf.oem`, lançador OEM), a seleção de pacotes do Ubuntu (`pkgselect*`, que chama o `snap-seed-glue-emb`), o espelho automático (`automirror`, consulta GeoIP) e as etapas de i386 e as antigas de log e cdrom.

## Sequência

Telas (`show`): `welcome`, `locale`, `keyboard`, `partition`, `users`, `summary`, e no fim `finished`.

Execução (`exec`), nesta ordem:

| Passo | O que faz |
|---|---|
| `partition`, `mount`, `unpackfs` | Particiona, monta e copia `/cdrom/casper/filesystem.squashfs` (ADR 0002). |
| `machineid`, `fstab`, `locale`, `keyboard`, `localecfg` | Identidade da máquina, fstab, fuso, teclado (grava `/etc/default/keyboard`), idioma e formatos (`/etc/default/locale`). |
| `shellprocess@danos-teclado` | Logo depois do `keyboard`, **no live** (`dontChroot: true`, usa `${ROOT}`): o Calamares 3.3.14 não lê o modelo do Xwayland e grava `XKBMODEL="pc105"`; o `herdar-modelo-teclado` troca pelo do `/etc/default/keyboard` do live (`abnt2` na entrada pt-BR) no `/etc/default/keyboard`, no `00-keyboard.conf` e em `[Layout] Model=` do `/etc/xdg/kxkbrc` do instalado (o KWin ignora o `XKB_DEFAULT_MODEL` com o `Model` padrão `pc104`). Só troca se o layout instalado é o do live e o modelo gravado é o `pc105`; layout trocado ou outro modelo escolhido na tela ficam. Na entrada English (US) o live tem `pc105`: nada muda. Nunca falha a instalação. |
| `shellprocess@danos-formatos` | Com o fuso inicial `America/Sao_Paulo` e idioma que não é o pt-BR, troca os formatos (`LC_*`) pelo idioma (`LANG`). Nunca falha a instalação. |
| `luksbootkeyfile` | Chave do LUKS no initramfs. Com o `/boot` separado e não cifrado do DanOS o Calamares o pula (#48, `docs/instalador-luks.md`); fica na sequência por ser o passo da spec e da base. |
| `users`, `displaymanager`, `networkcfg`, `hwclock` | Usuário e grupos, SDDM com sessão Plasma, rede, relógio. |
| `shellprocess@danos-kernel` | Copia `/cdrom/casper/vmlinuz` para `/boot/vmlinuz-<versão>` do sistema novo (o kernel fica fora do squashfs). |
| `shellprocess@danos-initrd` | Cria o `initrd.img-<versão>` vazio que os scripts do kernel esperam antes de `packages`. |
| `packages` | Remove o instalador (lista da #28, só nomes de pacote **instalados na imagem**: o hook `0300` confere) e roda `apt-get autoremove` (comportamento do módulo); instala os pacotes de idioma que faltarem, se houver rede. `live-*` e `casper` saem no passo seguinte. |
| `shellprocess@danos-limpeza` | Limpeza pós-instalação (#28, PR #217): remove `casper`, o instalador, o atalho e o login automático do live; confere que não sobrou conta sem senha. Logo depois de `packages`, para o initramfs sair sem o `casper`. |
| `shellprocess@danos-gpu` | Driver da NVIDIA se houver GPU e rede (#50, `docs/nvidia.md`). Antes do `initramfs`, porque o driver o regenera. |
| `initramfscfg`, `initramfs`, `grubcfg` | Initramfs e `/etc/default/grub`. |
| `contextualprocess@danos-efi` | **Só em UEFI:** instala `grub-efi-amd64-signed` e `shim-signed` do pool da própria ISO (`/cdrom`), sem rede. Em BIOS não faz nada. |
| `bootloader` | Instala o GRUB (`bootloader.conf` da base até a #47 trazer o próprio). |
| `shellprocess@danos-cdrom` | Tira do sistema novo a fonte do apt que aponta para o disco da ISO. |
| `shellprocess@danos-logs` | Registros em `/var/log/danos-installer/` (`calamares-session.log` 0600, `casper.log`, `media-info`, `pacotes-iniciais.gz`). |
| `umount` | Desmonta, mesmo se um passo anterior falhou. |

Fora da sequência de propósito: Snap, OEM, seleção de pacotes do Ubuntu, espelho automático (GeoIP) e `i386`.

**Limpeza pós-instalação (#28, PR #217).** O `shellprocess@danos-limpeza` está na sequência, logo depois de `packages` e antes de `danos-gpu`, com a instância declarada em `instances:`. O `settings.conf` é o único lugar que escreve a sequência: o hook `0260` só confere a instância e a linha, e o hook `0300` exige o passo na ordem e não aceita outro extra.

## Valores que o usuário sente

Padrões do dono (podem ser trocados; cada um está no arquivo indicado):

| Tema | Valor | Arquivo |
|---|---|---|
| Particionamento inicial | **Apagar o disco** pré-selecionado (spec da #46). Manual e instalar ao lado aparecem na mesma tela; o "ao lado" **não redimensiona Windows na v0.1** (issue 0001): se a VM mostrar a opção para NTFS, é defeito a corrigir antes de liberar. | `partition.conf` |
| Sistema de arquivos | `ext4` padrão, `btrfs` oferecido, sem snapshots (a #52 os traz; os subvolumes `@`, `@home`, `@cache`, `@log` já seguem o layout usual). `xfs` não é oferecido. | `partition.conf`, `mount.conf` |
| Swap | **Nenhuma** por padrão (o zram cobre, `docs/zram.md`); a escolha de arquivo de swap fica disponível. Sem partição de swap e sem hibernação pelo instalador. | `partition.conf` |
| Fuso horário | `America/Sao_Paulo`, fixo (padrão do dono, alinhado ao idioma padrão pt-BR do live, PR #220). **Sem GeoIP**: a consulta enviaria o IP do usuário a um servidor de terceiros. O usuário muda na tela de fuso. | `locale.conf` |
| Formatos (datas, números, moeda) | Seguem o **idioma** quando o fuso fica o inicial: instalar em English (US) sem mexer no fuso dá `LC_*=en_US.UTF-8`. O Calamares escolhe os formatos pelo país do fuso (`fromLanguageAndLocation`, Calamares 3.3.14) e, com São Paulo, gravava `pt_BR.UTF-8` (defeito D5 do teste na VM, R28-1); o passo `danos-formatos` corrige depois do `localecfg`. Com outro fuso, vale a escolha do Calamares (a pessoa indicou onde mora). Limites: o "Resumo" ainda diz que os formatos serão os do país do fuso (texto do Calamares), e quem escolher de propósito formatos pt-BR com idioma inglês e o fuso inicial recebe os do idioma (troca em Configurações → Idioma e região). | `shellprocess_danos-formatos.conf`, `ajustar-formatos` |
| Rede | Não é exigida e nenhuma tela consulta a internet (sem `networkcheck.kde.org`). | `welcome.conf` |
| Teclado | Parte do layout do live (`guessLayout: false`): o do menu de boot (`br` ou `us`, `docs/idiomas-teclados.md`). O Calamares roda em X11 (Xwayland) e lê o layout com `setxkbmap -print`; o Xwayland não segue o KWin e respondia `us` (defeito D2 do teste na VM, R28-1). O `teclado-xwayland`, no autostart do live (detecta o live por `/rofs/etc`, não por `boot=casper`, que o cmdline do live não tem: R28-3), passa antes ao Xwayland o `XKBLAYOUT`, `XKBVARIANT` e `XKBMODEL` do `/etc/default/keyboard`. **Modelo (R29-3):** o Calamares não lê o modelo do Xwayland (procura-o na linha `xkb_geometry` do `setxkbmap -print` e calcula a posição do parêntese em `currentLayout`, ainda vazio nessa linha, então o texto nunca casa com a lista), mostra "Generic 105-key PC" e grava `XKBMODEL="pc105"`; no ABNT2 só o modelo `abnt2` mapeia a tecla extra `/ ?` ao lado do shift direito. O passo `danos-teclado` (`herdar-modelo-teclado`) faz o instalado herdar o modelo do live: `abnt2` na entrada pt-BR, `pc105` na English. `useLocale1: false`: o `systemd-localed` do Ubuntu não lê o `/etc/default/keyboard`. | `keyboard.conf`, `teclado-xwayland` |
| Usuário | Nome completo, usuário, nome do computador, senha. Senha de no mínimo 8 caracteres e `libpwquality` (`minlen=8`, sem repetição nem sequência longas, sem partes do nome, sem a palavra `danos`); senha fraca é **recusada** (o Próximo fica desligado), não só avisada. No Calamares do Ubuntu (patch `fix-checkbox-warning-confusion`) a exigência vem de `allowWeakPasswordsDefault: true`, o inverso do upstream; com `false` a senha de 7 caracteres só gerava aviso (defeito D3 do teste na VM, R28-1). **Sem senha padrão** (T-INS-06), **sem senha de root**, grupo `sudo`, **login automático desligado** (a caixa aparece, desmarcada). | `users.conf` |
| Criptografia | **Caixa "Criptografar o disco" nas opções automáticas, desmarcada** (`enableLuksAutomatedPartitioning: true`, `preCheckEncryption: false`; decisão do dono, 2026-12-22), LUKS2, com `/boot` ext4 de 2 GiB **sem cifra** em toda instalação automática (tamanho: decisão do dono, 2026-12-22). Uma senha só, pedida pelo initramfs. Detalhes, recuperação e roteiro de VM em `docs/instalador-luks.md` (#48). | `partition.conf` |
| Tela final | "Reiniciar agora" marcada. | `finished.conf` |
| Requisitos mínimos | 8 GiB de disco, 1 GiB de RAM. **Provisório**: valem até a medição na VM. | `welcome.conf` |

## Provisório e fora do escopo

- **Branding e slideshow (#45):** `branding: kubuntu` continua o da base, com os textos de DanOS do hook `0130`. Arte, cores, slideshow, ícone e atalho são decisão de design do dono.
- **Bootloader (#47):** a configuração de instalação do GRUB é a `bootloader.conf` da base. Os passos `danos-kernel`, `danos-initrd`, `danos-efi` e `danos-cdrom` são o mínimo para a instalação inicializar; a #47 os refina (por exemplo `efiBootloaderId`, hoje o da base).
- **Secure Boot (#49), snapshots (#52):** próximo passo. LUKS (#48) está em `docs/instalador-luks.md`; o aviso "Se esquecer esta senha..." da spec ainda não aparece na tela (o Calamares não o configura).
- **Cópia dos registros para a pasta do usuário no fim** (spec da #46, ver #85): não feita. Os registros ficam em `/var/log/danos-installer/`.
- **Pacote `danos-installer-config` (#19):** os arquivos entram pelo `includes.chroot`, como os demais ajustes da ISO; empacotá-los em `.deb` fica para a #19.
- **Console (tty):** a base reaplica o teclado do console (`setupcon`) com dois scripts próprios; o DanOS ainda não. O teclado da sessão gráfica funciona; o do tty depende do `/etc/default/keyboard`.

## Tamanho e rede

Nenhum pacote novo na ISO (o `setxkbmap` do `teclado-xwayland` já está na base, `x11-xkb-utils`; o hook `0300` reprova a build sem ele). Os arquivos novos do R28-1 (dois scripts, um `.conf` e um `.desktop`) somam poucos KB. O hook apaga arquivos da base: o `oemconfig.tar.gz` (8,6 MB) e as sobras de OEM/Snap, então a ISO só diminui. Nenhuma porta de rede nova. Em UEFI o passo `danos-efi` roda o `apt` do chroot só sobre o `cdrom.sources` (a ISO), sem rede.

## Como é conferido

- **CI (tests):** `tests/iso/instalador-calamares.bats` (T-CAL-01 a 38). Reprova se faltar um passo de `show` ou `exec` (cada um é removido, um por vez), se a ordem mudar (inclui `packages` antes do driver da NVIDIA e este antes do `initramfs`), se um módulo ou arquivo citado faltar, se aparecer OEM, Snap, `pkgselect` ou `automirror`, ou se mudarem login automático, senha de root, senha mínima, apagar disco, ext4/btrfs, swap, LUKS, fuso, GeoIP, consulta de rede e a origem do squashfs. `copiar-logs` nunca falha a instalação. Do teste na VM (R28-1): pacote em `remove` que não está instalado na imagem, ou expressão regular em `remove`, reprova (T-CAL-26, 27; D1); sem o passo do teclado do live ou com `useLocale1` reprova, e o `teclado-xwayland` passa o layout certo só no live, detectado por `/rofs/etc` (T-CAL-28, 29; D2; R28-3); o boot-test exige `xwayland=br xwmodel=abnt2` na sonda (T-IDIOMA-31); o instalado herda o modelo do live, `abnt2` no pt-BR e `pc105` na English, e escolha da pessoa fica (T-CAL-31, 32; R29-3); `allowWeakPasswordsDefault: false` reprova (T-CAL-14; D3); os formatos seguem o idioma só com o fuso inicial (T-CAL-30; D5).
- **CI (build da ISO):** o hook `0300` imprime no log o `settings.conf`, a lista de módulos e a `bootloader.conf` da base, e confere contra o Calamares real da imagem que **cada módulo da sequência existe** e que o `cdrom.sources` está na imagem.
- **Conferido no log da build do PR #223 (run 50778233283):** o Calamares da imagem é o `3.3.14-0ubuntu25.26.04.1` (`calamares-settings-kubuntu` `1:26.04.12`), o hook `0300` achou todos os módulos da sequência, removeu as 19 sobras de OEM, Snap, pkgselect e automirror da base, e o `cdrom.sources` existe na imagem. ISO: 3.630.419.968 bytes (3,38 GiB), sem mudança relevante.
- **Roteiro na VM (T-INS-01, T-INS-02, T-INS-06; fora do CI):** instalação completa em UEFI e em BIOS.
  1. Menu de boot em pt-BR: o Calamares abre em português, a tela de teclado mostra `Portuguese (Brazil)` (`br`) e o fuso inicial é São Paulo.
  2. Tela de partições: "Apagar o disco" já marcado, sistema de arquivos `ext4` com `btrfs` na lista, swap `Sem swap`. A tela "Resumo" lista as operações antes de gravar.
  3. Usuário: senha com 7 caracteres é recusada (ícone de erro e o Próximo desligado); "Entrar automaticamente" aparece desmarcada.
  4. Fim: reiniciar. O sistema instalado inicia (UEFI e BIOS), o login pede senha, `passwd -S root` mostra `L`, `/var/log/danos-installer/` existe, `/etc/apt/sources.list.d/` não tem `cdrom.sources`.
  5. Repetir com `btrfs` (`findmnt /` mostra `btrfs` e `subvol=/@`).
  6. Conferir no log do Calamares (`/root/.cache/calamares/session.log` no live: o Calamares roda como root; no instalado, `/var/log/danos-installer/calamares-session.log`) a ordem real dos passos, que `danos-efi` rodou só em UEFI e que o `packages` não falhou.
  7. Menu de boot em English (US), instalar sem mexer no fuso: no instalado, `/etc/default/locale` tem `LANG` e todos os `LC_*` em `en_US.UTF-8`, e a data no SDDM sai em inglês.
  8. No instalado, o menu de aplicativos não tem "Instalar DanOS" e `/etc/calamares` não existe.
