# ADR 0002: Ferramenta de geração da ISO

- **Status:** aceito
- **Data da proposta:** 2026-12-17
- **Data da decisão:** 2026-12-17
- **Decisão:** **O3, remasterizar a ISO oficial do Kubuntu**, para a v0.1 e a v0.2, com as 5 condições da seção "Recomendação". A O4 será reavaliada na v0.3. Decidido pelo coordenador do projeto, com autorização do mantenedor.
- **Issue:** #108 (spike). Desbloqueia #11 (primeira ISO no CI).

## Contexto
O esqueleto de `iso/` foi escrito para o `live-build` 4/5, mas o Ubuntu 24.04 e o 26.04 trazem o `live-build` **3.0~a57** (fork da Canonical), e o primeiro CI falhou em `lb config` (`--bootloaders` e `--updates` não existem). Antes de qualquer outra issue de ISO, precisamos escolher como gerar uma imagem que inicie em UEFI e BIOS, com a cadeia assinada do Secure Boot.

Base usada nos testes: **Ubuntu/Kubuntu 26.04.1 LTS**, que traz Plasma 6.6. A escolha da base é da issue #12, mas os números abaixo valem para a 26.04. Se a base mudar, só a O3 precisa trocar a ISO de origem.

## Ambiente de teste
Runner `ubuntu-24.04` do GitHub Actions: 4 vCPU, 15 GiB de RAM, `/dev/kvm` presente, 104 GiB livres depois de limpar ferramentas pré-instaladas. QEMU 8.2.2 com OVMF (`OVMF_CODE_4M.fd`, `OVMF_CODE_4M.secboot.fd` e as variáveis `OVMF_VARS_4M.ms.fd`, que trazem as chaves da Microsoft). Scripts em `spikes/iso-build/`, workflow manual `spike-iso`.

**Critério de boot aprovado** (`spikes/iso-build/boot-test.sh`): o log serial mostra `Reached target graphical.target` e nenhuma falha de sistema (*kernel panic*, *emergency mode*, prompt do initramfs). Secure Boot é confirmado pela linha do kernel `Kernel is locked down from EFI Secure Boot mode`. Na O3, um serviço marcador no rootfs prova que o sistema modificado foi o que iniciou.

## Alternativas
| ID | Alternativa | Como foi avaliada |
|---|---|---|
| O1 | `live-build` 3.x do Ubuntu com `livecd-rootfs` (o caminho da Canonical) | Análise do pacote no arquivo do Ubuntu |
| O2 | `live-build` moderno do Debian (contêiner `debian:trixie`) gerando Ubuntu | Protótipo no CI |
| O3 | Remasterizar a ISO oficial do Kubuntu 26.04.1 | Protótipo no CI, de ponta a ponta |
| O4 | `mmdebstrap` + `casper` + GRUB montados à mão | Análise |

## Evidências

### O3: remasterização da ISO do Kubuntu (comprovada)
ISO de origem: `kubuntu-26.04.1-desktop-amd64.iso`, 4,72 GiB, SHA-256 `831e4d4b…3090b8`, conferido contra o `SHA256SUMS` oficial a cada execução. Download de 16 a 39 s no runner (4 execuções).

Inspeção (run 50126148037): boot híbrido com GRUB 2 em BIOS (El Torito `eltorito.img`) e partição EFI anexada (GPT), `/EFI/boot/bootx64.efi` (shim), `grubx64.efi` e `mmx64.efi` (MokManager). Sistema em `/casper/filesystem.squashfs` (xz, bloco de 128 KiB, 4,08 GiB, 2283 pacotes). `/etc/os-release` diz `NAME="Ubuntu"` e `LOGO=ubuntu-logo`. Já vêm `calamares`, `calamares-settings-kubuntu`, `casper`, `shim-signed`, `grub-efi-amd64-signed`, e também `snapd` (com os snaps do Firefox, `core24` e Mesa embutidos) e o LibreOffice.

Baseline, a ISO original com só o `grub.cfg` de teste (run 50153058105):
| Modo | Resultado | Tempo até `graphical.target` |
|---|---|---|
| BIOS | ok | 66 s |
| UEFI | ok | 65 s |
| UEFI + Secure Boot (chaves da Microsoft) | ok (o *lockdown* só passou a ser registrado depois, na remasterização) | 65 s |

Remasterização (runs 50155371806 e 50158935024): extrair o `squashfs`, entrar em `chroot`, remover `libreoffice*` e `snapd`, instalar `htop`, `jq` e `fonts-inter`, criar um serviço marcador, recomprimir e montar a ISO.
| Etapa | Tempo |
|---|---|
| `unsquashfs` | 62 a 70 s (rootfs de 8,2 GiB) |
| personalização no `chroot` (apt) | 49 s |
| `mksquashfs` (xz, mesmo bloco) | 389 a 420 s |
| montagem da ISO (`xorriso`) | 33 a 76 s |
| **job inteiro**, incluindo 3 boots | 13 a 16 min |

| Medida | Antes | Depois |
|---|---|---|
| Pacotes | 2283 | 2217 |
| `filesystem.squashfs` | 4,08 GiB | 2,55 GiB |
| ISO | 4,72 GiB | **3,20 GiB** |

| Modo | Resultado | Tempo | Marcador do rootfs |
|---|---|---|---|
| BIOS | ok | 55 s | sim |
| UEFI | ok | 55 s | sim |
| UEFI + Secure Boot | ok, *lockdown* | 55 s | sim |

**Pontos técnicos aprendidos:**
- Montar a ISO com `xorriso … -boot_image any keep` (modificar a original) **falha** com evento `SORRY` (código 32) nos runs 50131721728 e 50137125001. Recriar com `xorriso -as mkisofs` e as opções de boot copiadas do relatório El Torito da original **funciona**. Exige `-iso-level 3`, porque o `squashfs` passa de 4 GiB.
- A redução de 1,5 GiB vem quase toda dos snaps embutidos, que saem junto com o `snapd`. Consequência: a ISO resultante fica **sem navegador** até a #22 (Firefox via repositório da Mozilla).
- Alterar `/etc/os-release` à mão não persiste: o arquivo é do pacote `base-files` e volta numa atualização. A identidade do DanOS precisa de pacote próprio.

### O2: `live-build` moderno do Debian (não comprovado)
Contêiner `debian:trixie` com o `live-build` do Debian e `ubuntu-keyring`, apontando para o arquivo do Ubuntu 26.04 (runs 50158940364, 50161758474 e 50163028604).
- O `debootstrap` do Debian não conhece `resolute`. Foi preciso criar o link do script para `gutsy`. Depois disso, o *bootstrap* do Ubuntu 26.04 **funcionou**.
- As duas primeiras execuções falharam em `lb chroot_archives`: o `sources.list` saiu sem URI (`deb  resolute main restricted universe`). O modo `ubuntu` do `live-build` do Debian não preenche os espelhos usados no chroot.
- Terceira execução, com os espelhos pai informados à mão: **ver resultado na tabela final** (adicionado ao fim do spike).
- Mesmo funcionando, a O2 entrega `live-boot` (Debian) no lugar do `casper` (Ubuntu). A configuração do Calamares e do instalador do Ubuntu assume `casper` (`unpackfs` lê `/cdrom/casper/filesystem.squashfs`), então haveria adaptação extra.

### O1: `livecd-rootfs` (análise)
`livecd-rootfs` 26.04.38 é, segundo a própria descrição, o sistema de build do sistema de arquivos dos CDs do Ubuntu. Depende de `live-build` 3.x, **`snapd`**, `germinate`, `python3-launchpadlib`, `qemu-utils` e de várias outras ferramentas de imagem de disco (lista completa no campo `Depends` do pacote). Ele é mantido para a infraestrutura de build da Canonical (Launchpad), com uma versão por release, e não tem documentação para uso fora dela. A dependência do `snapd` contraria nossa regra de não ter Snap, mesmo que só no ambiente de build.

### O4: `mmdebstrap` + `casper` à mão (análise)
`mmdebstrap` 1.5.7 e `casper` 26.04.2 existem no arquivo do 26.04. A O3 mostrou exatamente o que precisaria ser recriado: o layout El Torito e GPT, o shim, o GRUB assinado e o `casper`. As opções do `xorriso` já estão registradas no script da O3. É a opção de maior controle e de nenhuma dependência de marca, mas todo o trabalho que a Canonical já faz no layout de boot passaria a ser nosso.

## Matriz de decisão (0 = ruim, 3 = ótimo)
| Critério | O1 livecd-rootfs | O2 live-build Debian | O3 remaster Kubuntu | O4 mmdebstrap |
|---|---|---|---|---|
| 1. Inicia em UEFI e BIOS | 2 (análise) | 0 (não comprovado) | **3** (comprovado) | 1 (análise) |
| 2. Cadeia assinada e Secure Boot | 2 (análise) | 1 (configurado, não testado) | **3** (lockdown comprovado) | 2 (mesmos pacotes) |
| 3. Sessão live e instalador | 2 | 1 (`live-boot` em vez de `casper`) | **2** (live comprovado; Calamares presente, instalação ainda não exercitada) | 1 |
| 4. Reprodutibilidade | 1 | 2 | 2 (origem fixa por SHA-256; o `apt` no chroot ainda varia, ver #20) | 2 |
| 5. Tempo e disco no runner | 1 (desconhecido, pesado) | 1 (desconhecido) | **3** (13 a 16 min, cabe no runner) | 2 |
| 6. Manutenção por release do Ubuntu | 1 (ferramenta interna da Canonical, depende de `snapd`) | 1 (modo Ubuntu precisa de ajustes manuais) | 2 (trocar a ISO de origem e conferir as opções de boot) | 1 (tudo próprio) |
| 7. Risco de marca e licença | 2 | **3** | **1** (a ISO traz marca Ubuntu/Kubuntu e configs GPL-3+ do Kubuntu) | **3** |
| **Total** | **11** | **9** | **16** | **12** |

## Recomendação
**O3 (remasterizar a ISO oficial do Kubuntu) para a v0.1 e a v0.2**, porque foi a única comprovada de ponta a ponta: BIOS, UEFI e Secure Boot com o rootfs modificado, em 13 a 16 minutos de CI, gerando uma ISO de 3,20 GiB (dentro da meta de 3,5 GiB do RNF02).

Condições da decisão (cada uma vira issue de acompanhamento):
1. **Tirar a marca Ubuntu/Kubuntu** de tudo o que o usuário vê: `os-release` e `lsb-release` (via pacote próprio, não editando o arquivo), papéis de parede, tema do Plymouth, tema do SDDM, *branding* do Calamares, `.disk/info`, nome do volume. Lista conferida contra a política de marcas da Canonical antes de publicar qualquer ISO (`TRADEMARKS.md`).
2. **Remover `calamares-settings-kubuntu`** (GPL-3+) e usar a configuração própria da #46, para manter o repositório MIT.
3. **Fixar a ISO de origem** por versão e SHA-256 (já feito no spike) e registrar as opções de boot do `xorriso` por versão.
4. **Repor o navegador** (#22) antes da primeira ISO pública.
5. **Reavaliar na v0.3**: se a dependência da ISO do Kubuntu pesar (mudança de layout, marca), migrar para a O4 aproveitando o layout de boot já documentado na O3.

O2 e O1 não são recomendadas: a O2 não iniciou no prazo do spike e trocaria `casper` por `live-boot`, e a O1 depende de `snapd` e da infraestrutura da Canonical.

## Consequências da decisão (O3 aceita)
- `iso/` (formato `live-build`) e `scripts/build-iso.sh` são substituídos por um script de remasterização derivado de `spikes/iso-build/o3-kubuntu-remaster.sh`, com a lista de pacotes em arquivo.
- A #11 passa a ser "primeira ISO remasterizada no CI", sem `live-build`.
- A #20 (reprodutibilidade) foca no `apt` dentro do chroot, com espelho de *snapshot*.
- Os documentos `docs/03-arquitetura.md` e `docs/04-roadmap.md` são atualizados.

## Pontos em aberto
- A instalação pelo Calamares ainda **não foi exercitada** em nenhuma opção. Ela entra na #11 e na #46.
- A **base** fica atrelada à versão da ISO do Kubuntu usada como origem (hoje 26.04.1). A escolha entre 24.04 e 26.04 é registrada no ADR 0003 (#12).

## Registro final da O2
| Run | Resultado |
|---|---|
| 50158940364 | falha em `lb chroot_archives`: `sources.list` sem URI |
| 50161758474 | mesma falha, sem distribuição pai |
| 50163028604 | última tentativa permitida, com espelhos pai explícitos. Não tinha terminado quando a decisão foi tomada. A O2 fica registrada como **não comprovada**. |
