# Kernel, firmware e microcode (#69)

Notebooks e placas recentes dependem de kernel e firmware novos. Este documento registra o que a ISO leva, por quê, quanto pesa e como o usuário troca de kernel. **Nenhum pacote entra na ISO por causa da #69**: a base do Kubuntu 26.04.1 já traz tudo, e o PR passa a conferir que continua assim (hook `0350-kernel-firmware`, teste `tests/iso/kernel-firmware.bats`).

## Decisões
| Tema | Decisão | Motivo |
|---|---|---|
| Kernel | `linux-generic`, série **7.0** (hoje `7.0.0-30` no `iso/packages.lock`). O metapacote `linux-generic-hwe-26.04` **não** entra na ISO. | É o kernel da base e o do `casper/vmlinuz` da ISO. Trocar de metapacote mudaria o kernel e o `vmlinuz` deixaria de combinar com os módulos do rootfs (a build já reprova se o kernel mudar). O HWE de uma LTS só passa a trazer kernel diferente a partir da `.2` (no calendário habitual das LTS, fevereiro do ano seguinte); hoje `linux-generic-hwe-26.04` e `linux-generic` apontam para a mesma versão. |
| Firmware | **Conjunto completo** (`linux-firmware` e os 18 pacotes divididos que ele puxa), como manda a spec. | Falta de firmware é a causa mais comum de "não funciona". A ISO está dentro do limite de 3,5 GiB (`tests/limits.json`), então não há ganho que justifique cortar. |
| Microcode | `intel-microcode` e `amd64-microcode` sempre instalados, com os ganchos do `initramfs-tools` que os põem no initrd (carga cedo, antes do kernel). | Correções de segurança de CPU. |
| Regulatório e áudio | `wireless-regdb` (`regulatory.db`, canais e potência por país) e `firmware-sof-signed` (áudio Intel SOF). | Wi-Fi sem `regulatory.db` cai em um perfil restrito; sem SOF, muitos notebooks Intel recentes ficam sem som. |
| Parâmetros de kernel | `quiet splash`. Nada que desligue mitigação de CPU. | Spec da #69. |
| `fwupd` | **Já ligado** por decisão do dono (#26, hook `0220-atualizacoes`): atualiza firmware de dispositivos (UEFI, SSD, Thunderbolt) pelo Discover. Não é o `linux-firmware`. | Fora do escopo desta issue. |

## O que o hook `0350` confere
Roda na build (dentro do chroot) e de novo sobre o rootfs final, em `scripts/build-iso.sh`. Reprova a build se:
- faltar um destes pacotes no dpkg: `linux-generic`, `linux-image-generic`, `linux-firmware`, `intel-microcode`, `amd64-microcode`, `wireless-regdb`, `firmware-sof-signed`;
- os módulos em `/usr/lib/modules` não forem da série `7.0.*-generic` ou faltar o `modules.dep`;
- faltar um arquivo de cada família de firmware: Wi-Fi Intel (AX200, AX211, BE200), Bluetooth Intel, Wi-Fi e Bluetooth Realtek, rede com fio Realtek 2,5G, Wi-Fi e Bluetooth MediaTek (MT7921, MT7925), Wi-Fi PCIe e SDIO e Bluetooth Broadcom, GPU AMD (RDNA 3 e Renoir), GPU Intel (`i915` e `xe`), GPU NVIDIA (GSP do nouveau) e áudio SOF;
- faltar o microcode (`intel-ucode`, `amd-ucode`) ou os ganchos `intel_microcode` e `amd64_microcode` do initramfs;
- `/etc/default/grub`, `/etc/default/grub.d/*` ou `/etc/kernel/cmdline*` desligarem uma mitigação (`mitigations=off`, `nopti`, `nospectre_v2`, `nokaslr` e parentes), ou o `GRUB_CMDLINE_LINUX_DEFAULT` perder `quiet splash`;
- `/usr/lib/firmware` passar de **850 MiB** (orçamento de crescimento; o conjunto completo mede 720 MiB no CI, tamanho aparente que o próprio hook imprime; a soma do `Installed-Size` dos pacotes, na tabela abaixo, dá 726 MiB porque conta blocos de disco).

Os testes em `tests/iso/kernel-firmware.bats` também reprovam o CI se o `iso/packages.lock` perder o kernel 7.0, ganhar um kernel HWE ou perder qualquer pacote de firmware, microcode ou SOF.

**Por que as listas de pacotes não pedem `linux-generic` nem `linux-firmware`:** o apt do chroot poderia escolher uma versão mais nova que a da base e trocar o kernel (o `vmlinuz` do `casper` ficaria diferente dos módulos). Quem garante o conjunto é o hook mais o `iso/packages.lock`, que o CI compara com o manifesto de cada build (`docs/reproducibilidade.md`).

## Tamanho medido
Fonte: índice `Packages` do arquivo do Ubuntu 26.04 (`resolute`, `-updates` e `-security`), campo `Installed-Size`, versões do `iso/packages.lock`. A ISO já contém tudo isto; o PR **não muda o tamanho nem o `packages.lock`**.

| Conjunto | Instalado (MiB) |
|---|---|
| `linux-firmware-nvidia-graphics` | 103,7 |
| `linux-firmware-intel-wireless` (Wi-Fi e Bluetooth Intel) | 97,3 |
| `linux-firmware-qualcomm-misc` | 159,6 |
| `linux-firmware-mellanox-spectrum` | 59,0 |
| `linux-firmware-qualcomm-wireless` | 46,6 |
| `firmware-sof-signed` | 43,2 |
| `linux-firmware-marvell-prestera` | 31,4 |
| `linux-firmware-misc` | 30,9 |
| `linux-firmware-amd-graphics` | 28,1 |
| `linux-firmware-mediatek` | 26,5 |
| `linux-firmware-intel-graphics` | 20,9 |
| `intel-microcode` | 20,5 |
| `linux-firmware-broadcom-wireless` | 10,7 |
| `linux-firmware-qualcomm-graphics` | 10,5 |
| `linux-firmware-intel-misc` | 9,7 |
| `linux-firmware-marvell-wireless` | 7,1 |
| `linux-firmware-realtek` | 6,9 |
| `linux-firmware-qlogic` | 6,8 |
| `linux-firmware-netronome` | 5,5 |
| `amd64-microcode`, `linux-firmware-amd-misc`, `linux-firmware` | 1,4 |
| **Total de firmware e microcode** | **cerca de 726 MiB** (os `.deb` somam cerca de 677 MiB; no squashfs de xz o peso real é menor). O CI mede **720 MiB** de tamanho aparente em `/usr/lib/firmware` (orçamento do hook: 850 MiB) |
| `linux-modules-7.0.0-30-generic` | 159,5 |
| `linux-image-7.0.0-30-generic` | 16,5 |

O tamanho exato da ISO é medido pelo CI a cada build (`docs/medicao.md`; limite de 3,5 GiB, hoje cerca de 3,39 GiB).

### Alternativa não adotada: recortar o firmware
Dá para cortar famílias de hardware que quase nenhum desktop x86 tem (Qualcomm `misc`, `wireless` e `graphics`, Mellanox, Marvell Prestera, Netronome, QLogic): cerca de **320 MiB instalados** (o quanto sai da ISO de 3,39 GiB depende da compressão e não foi medido). Fica registrada porque a spec dá a escolha ao dono; a recomendação é **manter o conjunto completo** enquanto a ISO couber no limite. Para recortar, basta uma linha por pacote em `iso/config/purge.list` e atualizar o `packages.lock` e as famílias do hook `0350`.

## Como atualizar o kernel
O kernel recebe atualizações pelo canal de segurança e pelo Discover (aviso de reinício, `docs/atualizacoes.md`). Pelo terminal:

```sh
sudo apt update
sudo apt upgrade        # atualiza o linux-generic dentro da série 7.0
sudo reboot
```

### Qual versão do kernel a ISO leva
A versão exata vem do instantâneo do Ubuntu (`SNAPSHOT_ID` em `iso/base.conf`, `docs/reproducibilidade.md`) e fica registrada em `iso/packages.lock`. O hook `0350` não fixa a versão, só a **série** (`7.0.*-generic`): trocar o instantâneo traz o `7.0.0-N` mais novo sem mexer no hook nem nos testes. O `linux-generic` do 26.04 fica na série 7.0 durante a vida da LTS, então só uma troca de base (nova versão do Ubuntu) exige atualizar `KERNEL_SERIE` no hook, este documento e `tests/iso/kernel-firmware.bats`.

### Kernel mais novo: HWE
O metapacote `linux-generic-hwe-26.04` já existe no arquivo do Ubuntu e hoje aponta para a mesma versão do `linux-generic`. Quem precisa de suporte a hardware mais recente o instala; ele continua assinado para Secure Boot e recebe segurança como o padrão:

```sh
sudo apt install linux-generic-hwe-26.04
sudo reboot
```

Até a `.2` os dois metapacotes apontam para a mesma versão, então ligar o HWE hoje não muda nada. **O que muda quando os dois divergirem:** o sistema instalado passa a seguir a série do HWE (por exemplo, de 7.0 para uma série mais nova) a cada `apt upgrade`, e `uname -r` deixa de começar com `7.0`. Isso vale só para a máquina do usuário. O hook `0350` confere a **imagem** na build, não o sistema instalado, e a ISO oficial continua com o `linux-generic`. Os módulos pré-compilados da NVIDIA (`linux-modules-nvidia-*`, `docs/nvidia.md`) são por kernel: **[a confirmar em hardware]** se o `ubuntu-drivers` escolhe o pacote do HWE sozinho depois da troca. Kernels "mainline" de terceiros não são suportados no DanOS: não têm assinatura para o Secure Boot e não passam pelo canal de segurança.

### Voltar a um kernel anterior
O Ubuntu mantém o kernel anterior ao atualizar. Duas formas:
1. **Só nesta inicialização:** no boot, abra o menu do GRUB (UEFI: tecle `Esc` repetidamente logo depois do logo do fabricante; BIOS: segure `Shift`), escolha **Advanced options** e então a versão `linux ... (7.0.0-N-generic)` mais antiga.
2. **Fixar:** para o sistema não trocar sozinho, instale a versão desejada (`sudo apt install linux-image-<versão>-generic linux-modules-<versão>-generic`) e segure o metapacote (`sudo apt-mark hold linux-generic linux-image-generic`). Desfaça com `apt-mark unhold`. Quem segura o kernel deixa de receber as correções de segurança dele: use só enquanto investiga.

Para ver o que está rodando e o que está instalado: `uname -r` e `dpkg -l 'linux-image-*' | grep ^ii`.

## Parâmetros de kernel
O DanOS usa `quiet splash` (padrão do Ubuntu) e **não desliga nenhuma mitigação** de CPU. O desempenho não justifica: o ganho de `mitigations=off` varia de poucos por cento a dezenas em cargas de E/S, em troca de abrir Spectre, Meltdown e parentes. O usuário que sabe o que faz edita `/etc/default/grub` por conta própria; o hook `0350` só garante que a **imagem** não sai assim.

## Roteiro de teste em hardware real (dono)
Os critérios de aceite da #69 dependem de máquina física e entram na lista única **#212** ("Testes em hardware real"). Em pelo menos duas máquinas com hardware diferente (por exemplo, um notebook com Intel AX2xx e GPU Intel, e outro com Realtek ou MediaTek e GPU AMD):

1. Boote a ISO ao vivo. Rode `uname -r` (esperado `7.0.0-30-generic` ou mais novo da série 7.0) e `cat /proc/cmdline` (esperado `quiet splash` e nenhum `mitigations=`).
2. **Wi-Fi:** `nmcli device wifi list` mostra redes; conecte. `dmesg | grep -iE 'firmware|iwlwifi|rtw|mt79|brcm'` sem `failed to load` nem `Direct firmware load ... failed`.
3. **Bluetooth:** ligue, pareie um fone ou mouse; `dmesg | grep -i bluetooth` sem erro de firmware.
4. **Áudio:** som nos alto-falantes e no fone; `dmesg | grep -iE 'sof|snd'` sem `failed`.
5. **GPU:** `lspci -k | grep -A3 VGA` mostra o driver (`i915`, `xe`, `amdgpu`, `nouveau`); `dmesg | grep -iE 'drm|amdgpu|i915'` sem `firmware load failed`; sessão Wayland com aceleração (`danos-detect-3d`). NVIDIA: veja `docs/nvidia.md`.
6. **Microcode:** `dmesg | grep -i microcode` mostra a revisão carregada cedo (`microcode: Current revision` ou `updated early`).
7. **Instalado:** repita 1 a 6 no sistema instalado e rode `sudo apt update && sudo apt upgrade`; reinicie e confirme que o kernel novo sobe.
8. Anote cada máquina em `docs/hardware.md` (veja "Como contribuir").
9. **Voltar de kernel:** com um segundo kernel instalado, escolha-o em *Advanced options* e confirme que o sistema sobe.

Cole em um comentário da #212 a saída de `uname -r`, `dmesg | grep -iE 'firmware|microcode'` e do `inxi -Fxz`.
