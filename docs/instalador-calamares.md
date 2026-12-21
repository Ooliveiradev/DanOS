# Instalador: configuração própria do Calamares

Issue #46 (RF03, RNF06). O Calamares é só o motor: o comportamento vem do `settings.conf` (a sequência de módulos) e dos arquivos em `modules/`. O DanOS tem a configuração própria, escrita a partir da documentação do Calamares 3.3 (as chaves de cada módulo foram lidas nos arquivos de exemplo do Calamares 3.3.14, o da base). **Nenhum arquivo do `calamares-settings-kubuntu` (GPL-3+) foi copiado**: a configuração dele foi lida só como referência de comportamento (o que um Kubuntu precisa para instalar), e tudo aqui é MIT (`REUSE.toml`). Algumas listas curtas coincidem com as da base porque descrevem o mesmo sistema (montagens extras do chroot, nomes de pacote removidos, grupos padrão, nomes de usuário proibidos, opções do `libpwquality`): são fatos de funcionamento, não texto; comentários, estrutura e os demais valores são próprios.

## Onde está

| Arquivo | Papel |
|---|---|
| `iso/config/includes.chroot/etc/calamares/settings.conf` | Sequência de telas e de execução, instâncias. |
| `iso/config/includes.chroot/etc/calamares/modules/*.conf` | Um arquivo por módulo (lista abaixo). |
| `iso/config/includes.chroot/usr/lib/danos/instalador/copiar-logs` | Grava os registros em `/var/log/danos-installer/` do sistema novo. |
| `iso/config/hooks/normal/0300-instalador-calamares.hook.chroot` | Na build: imprime a configuração efetiva, apaga as sobras da base e **reprova a build** se algo faltar ou mudar. |
| `tests/iso/instalador-calamares.bats` | T-CAL-01 a 25: os mesmos conferidos sobre um rootfs de mentira, com os arquivos reais. |

O `includes.chroot` entra depois dos pacotes e **sobrescreve** os arquivos de mesmo caminho que o `calamares-settings-kubuntu` traz. O pacote continua na ISO por um motivo só: ele ainda entrega o branding `kubuntu` (textos já trocados para DanOS pelo hook `0130`) e o atalho `kubuntu-calamares.desktop`. **Quando a #45 trouxer branding e atalho próprios, o pacote sai da ISO** (ADR 0002, condição 2). Até lá o hook `0300` apaga o que sobra dele e o DanOS não usa: o modo OEM (`oemconfig.tar.gz`, 8 MB, `oemid`, `users.conf.oem`, lançador OEM), a seleção de pacotes do Ubuntu (`pkgselect*`, que chama o `snap-seed-glue-emb`), o espelho automático (`automirror`, consulta GeoIP) e as etapas de i386 e as antigas de log e cdrom.

## Sequência

Telas (`show`): `welcome`, `locale`, `keyboard`, `partition`, `users`, `summary`, e no fim `finished`.

Execução (`exec`), nesta ordem:

| Passo | O que faz |
|---|---|
| `partition`, `mount`, `unpackfs` | Particiona, monta e copia `/cdrom/casper/filesystem.squashfs` (ADR 0002). |
| `machineid`, `fstab`, `locale`, `keyboard`, `localecfg`, `luksbootkeyfile` | Identidade da máquina, fstab, idioma, teclado (grava `/etc/default/keyboard`). |
| `users`, `displaymanager`, `networkcfg`, `hwclock` | Usuário e grupos, SDDM com sessão Plasma, rede, relógio. |
| `shellprocess@danos-kernel` | Copia `/cdrom/casper/vmlinuz` para `/boot/vmlinuz-<versão>` do sistema novo (o kernel fica fora do squashfs). |
| `shellprocess@danos-initrd` | Cria o `initrd.img-<versão>` vazio que os scripts do kernel esperam antes de `packages`. |
| `packages` | Remove o que é só do live e do instalador (lista da #28); instala os pacotes de idioma que faltarem, se houver rede. |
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
| Rede | Não é exigida e nenhuma tela consulta a internet (sem `networkcheck.kde.org`). | `welcome.conf` |
| Teclado | Parte do layout do live (`guessLayout: false`): o do menu de boot (`br` ou `us`, `docs/idiomas-teclados.md`). | `keyboard.conf` |
| Usuário | Nome completo, usuário, nome do computador, senha. Senha de no mínimo 8 caracteres e `libpwquality` (`minlen=8`, sem repetição nem sequência longas, sem partes do nome, sem a palavra `danos`); senha fraca não passa. **Sem senha padrão** (T-INS-06), **sem senha de root**, grupo `sudo`, **login automático desligado** (a caixa aparece, desmarcada). | `users.conf` |
| Criptografia | **Sem LUKS nas opções automáticas** até a #48 (`enableLuksAutomatedPartitioning: false`); `luksGeneration: luks2` já fica registrado. | `partition.conf` |
| Tela final | "Reiniciar agora" marcada. | `finished.conf` |
| Requisitos mínimos | 8 GiB de disco, 1 GiB de RAM. **Provisório**: valem até a medição na VM. | `welcome.conf` |

## Provisório e fora do escopo

- **Branding e slideshow (#45):** `branding: kubuntu` continua o da base, com os textos de DanOS do hook `0130`. Arte, cores, slideshow, ícone e atalho são decisão de design do dono.
- **Bootloader (#47):** a configuração de instalação do GRUB é a `bootloader.conf` da base. Os passos `danos-kernel`, `danos-initrd`, `danos-efi` e `danos-cdrom` são o mínimo para a instalação inicializar; a #47 os refina (por exemplo `efiBootloaderId`, hoje o da base).
- **LUKS (#48), Secure Boot (#49), snapshots (#52):** próximo passo. A tela de particionamento manual do Calamares ainda permite marcar criptografia, mas o `luksbootkeyfile` e o GRUB não estão preparados para isso até a #48.
- **Cópia dos registros para a pasta do usuário no fim** (spec da #46, ver #85): não feita. Os registros ficam em `/var/log/danos-installer/`.
- **Pacote `danos-installer-config` (#19):** os arquivos entram pelo `includes.chroot`, como os demais ajustes da ISO; empacotá-los em `.deb` fica para a #19.
- **Console (tty):** a base reaplica o teclado do console (`setupcon`) com dois scripts próprios; o DanOS ainda não. O teclado da sessão gráfica funciona; o do tty depende do `/etc/default/keyboard`.

## Tamanho e rede

Nenhum pacote novo na ISO. O hook apaga arquivos da base: o `oemconfig.tar.gz` (8,6 MB) e as sobras de OEM/Snap, então a ISO só diminui. Nenhuma porta de rede nova. Em UEFI o passo `danos-efi` roda o `apt` do chroot só sobre o `cdrom.sources` (a ISO), sem rede.

## Como é conferido

- **CI (tests):** `tests/iso/instalador-calamares.bats` (T-CAL-01 a 25). Reprova se faltar um passo de `show` ou `exec` (cada um é removido, um por vez), se a ordem mudar (inclui `packages` antes do driver da NVIDIA e este antes do `initramfs`), se um módulo ou arquivo citado faltar, se aparecer OEM, Snap, `pkgselect` ou `automirror`, ou se mudarem login automático, senha de root, senha mínima, apagar disco, ext4/btrfs, swap, LUKS, fuso, GeoIP, consulta de rede e a origem do squashfs. `copiar-logs` nunca falha a instalação.
- **CI (build da ISO):** o hook `0300` imprime no log o `settings.conf`, a lista de módulos e a `bootloader.conf` da base, e confere contra o Calamares real da imagem que **cada módulo da sequência existe** e que o `cdrom.sources` está na imagem.
- **Conferido no log da build do PR #223 (run 50778233283):** o Calamares da imagem é o `3.3.14-0ubuntu25.26.04.1` (`calamares-settings-kubuntu` `1:26.04.12`), o hook `0300` achou todos os módulos da sequência, removeu as 19 sobras de OEM, Snap, pkgselect e automirror da base, e o `cdrom.sources` existe na imagem. ISO: 3.630.419.968 bytes (3,38 GiB), sem mudança relevante.
- **Roteiro na VM (T-INS-01, T-INS-02, T-INS-06; fora do CI):** instalação completa em UEFI e em BIOS.
  1. Menu de boot em pt-BR: o Calamares abre em português, a tela de teclado mostra `Portuguese (Brazil)` (`br`) e o fuso inicial é São Paulo.
  2. Tela de partições: "Apagar o disco" já marcado, sistema de arquivos `ext4` com `btrfs` na lista, swap `Sem swap`. A tela "Resumo" lista as operações antes de gravar.
  3. Usuário: senha com 7 caracteres é recusada; "Entrar automaticamente" aparece desmarcada.
  4. Fim: reiniciar. O sistema instalado inicia (UEFI e BIOS), o login pede senha, `passwd -S root` mostra `L`, `/var/log/danos-installer/` existe, `/etc/apt/sources.list.d/` não tem `cdrom.sources`.
  5. Repetir com `btrfs` (`findmnt /` mostra `btrfs` e `subvol=/@`).
  6. Conferir no log do Calamares (`~/.cache/calamares/session.log` no live) a ordem real dos passos e que `danos-efi` rodou só em UEFI.
