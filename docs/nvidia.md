# Driver da NVIDIA automático (#50, RF06)

O DanOS instala o driver proprietário da NVIDIA sozinho quando encontra a placa, sem terminal. O driver **não está na ISO** (tamanho, #78): é baixado do repositório do Ubuntu na instalação ou no primeiro boot com rede. Quem não tem NVIDIA não instala nada e não vê nenhum aviso.

## O que falta para fechar a #50
Este PR é **Parte de #50**: falta código, não só teste em hardware.
- **Fluxo MOK para DKMS com Secure Boot ligado (#49).** Hoje o DanOS só instala módulos pré-compilados e assinados; se só houver DKMS e o Secure Boot estiver ligado, avisa e não instala. A especificação da #50 manda seguir o fluxo MOK da #49 nesse caso.
- **Etapa do instalador (#46):** o `settings.conf` próprio (`docs/instalador-calamares.md`) já declara a instância `danos-gpu` e a linha `shellprocess@danos-gpu` na sequência `exec` (depois de `packages`, antes de `initramfscfg`); o teste `tests/iso/instalador-calamares.bats` (T-CAL-04, T-CAL-21) reprova se saírem. **A confirmar na VM:** que ela roda de fato no Calamares real. O primeiro boot com rede (`danos-gpu-setup.service`) continua cobrindo o caso sem rede.
- Dentro do chroot do instalador o DNS pode não funcionar (o `/etc/resolv.conf` do sistema novo costuma apontar para o resolvedor do live); nesse caso o estado fica `pendente sem-indices` e o primeiro boot refaz. **[a confirmar no Calamares real]**.
- Só com GPU real (lista única #212): `nvidia-smi`, driver carregando com Secure Boot, Wayland sem tela preta.

## Como funciona
| Etapa | O que acontece |
|---|---|
| Detecção | `lspci -Dnn`, lendo só os campos de posição fixa (a classe logo depois do endereço e o par `fabricante:dispositivo` no fim da linha; o nome do dispositivo, texto livre, não decide nada): qualquer dispositivo de classe `03xx` (VGA, XGA, 3D) com fabricante `10de`. O áudio HDMI da NVIDIA (classe `0403`) não conta. Se há também uma GPU Intel (`8086`) ou AMD (`1002`), a máquina é **híbrida**. |
| Escolha do driver | O que o `ubuntu-drivers` **recomenda** para a NVIDIA (`ubuntu-drivers install --no-oem nvidia`, sem versão), sem número fixo na nossa configuração (o número muda com a base e com o tempo). Variantes `-open` entram quando recomendadas. O argumento `nvidia` limita a instalação à NVIDIA: sem ele o `ubuntu-drivers install` instalaria também os drivers de outros dispositivos (Broadcom, VirtualBox, `open-vm-tools`, meta de OEM). |
| Instalação, com rede | Na instalação, etapa `shellprocess@danos-gpu` do Calamares, **dentro do sistema novo**, depois de `packages` e antes de `initramfscfg`. |
| Instalação, sem rede | `danos-gpu-setup.service` no primeiro boot com rede. Tenta a cada boot (espera o NetworkManager conectar, até 90 s, só quando há NVIDIA) e a cada conexão nova (dispatcher do NetworkManager) até dar certo; depois cria a marca `/var/lib/danos/gpu-setup/concluido` e para. Se não há driver para a placa (`sem-driver`) ou só há DKMS com Secure Boot ligado (`secureboot-dkms`), tenta de novo no máximo uma vez por semana, para não baixar índices a cada boot. Se os índices do apt não baixaram (DNS dentro do chroot do instalador, portal cativo, espelho fora do ar), o estado é `pendente sem-indices` e a nova tentativa vem no próximo boot ou conexão, não depois de uma semana. |
| Aviso | Uma notificação por estado, na sessão do usuário (`danos-gpu-aviso.path`/`.service`): "instalado, reinicie", "pendente, conecte-se à internet", "falhou", "sem driver disponível" ou "Secure Boot". Instalado pelo Calamares não avisa (o primeiro boot já usa o driver). |
| Sessão live | Só detecta. O live roda em RAM e o driver não ficaria no sistema; a `.service` não roda lá (`ConditionPathExists=!/rofs/etc`). |

Tudo vive em um script, `/usr/lib/danos/danos-gpu-setup` (`detectar`, `instalar [--calamares]`, `avisar`, `estado`). Ele **sempre sai com 0**: o instalador nunca para por causa do driver e o serviço não aparece como falho num primeiro boot sem rede. Todo comando de rede tem prazo (`apt-get update` 120 s, `ubuntu-drivers list` 60 s, `ubuntu-drivers install` 1200 s; pior caso 1440 s, abaixo dos 1800 s da etapa do Calamares), e o `timeout` mata o grupo de processos. Roda com ambiente limpo (`PATH` com os diretórios do sistema, `LC_ALL=C` no apt, `umask 022`, sem `UBUNTU_DRIVERS_SYS_DIR`, `UBUNTU_DRIVERS_DETECT_DIR` e `APT_CONFIG` herdados) e nunca monta comando de shell com texto lido do `lspci` ou do `ubuntu-drivers`: só decide por uma lista fixa de fabricantes e pela presença de `nvidia-driver-N`. No primeiro boot, antes do `apt`, roda `dpkg --configure -a` (um desligamento no meio de uma instalação anterior pode ter deixado pacote a meio). O resultado fica em `/var/lib/danos/gpu-setup/estado` e o log do apt em `instalacao.log` na mesma pasta.

## Secure Boot (#49)
| Situação | O que o DanOS faz |
|---|---|
| Há módulos **pré-compilados e assinados** pelo Ubuntu (`linux-modules-nvidia-*`) | Instala. O kernel os aceita com Secure Boot ligado, sem MOK. É o caminho normal (`ubuntu-drivers install` não considera DKMS por padrão). |
| Só há DKMS e o Secure Boot está **desligado** | Instala com `--include-dkms`. |
| Só há DKMS e o Secure Boot está **ligado** | **Não instala** e avisa. O kernel recusaria o módulo não assinado e a placa ficaria sem driver e sem aviso do motivo; a placa segue com o driver livre (nouveau). |

O último caso depende do fluxo MOK da #49 (chave, `mokutil --import` com senha de uso único, tela azul do MokManager), **que ainda não foi implementado**. Quando for, o `danos-gpu-setup` passa a chamá-lo em vez de avisar. Enquanto isso, quem quiser o driver DKMS com Secure Boot pode fazer o fluxo à mão (**[a confirmar em hardware]**: é o comportamento padrão do Ubuntu, não testado no DanOS):
1. `sudo apt install dkms` e `sudo ubuntu-drivers install --include-dkms`. O Ubuntu pergunta uma senha de uso único para a chave MOK (`update-secureboot-policy`).
2. Reinicie. Na tela azul (MokManager): **Enroll MOK**, **Continue**, **Yes**, digite a senha, **Reboot**.
3. Confira com `mokutil --sb-state` (deve dizer `SecureBoot enabled`) e `nvidia-smi`.

Instalar ou usar o driver **não altera** `PK`, `KEK` nem `db`: a chave MOK é só do `shim`.

## Wayland
O Plasma em Wayland precisa de `nvidia-drm.modeset=1`. O pacote `nvidia-kernel-common` do Ubuntu já grava isso em `/usr/lib/modprobe.d`. Se não gravar, o DanOS grava `/etc/modprobe.d/danos-nvidia-drm.conf` (`options nvidia-drm modeset=1`) e refaz o initramfs. Não mexe na linha de comando do kernel. **[a confirmar com GPU real]**: que a sessão Wayland abre sem tela preta (roteiro abaixo).

## Notebooks híbridos (Optimus/Prime)
Padrão: a GPU integrada desenha o desktop e a NVIDIA entra **sob demanda** (`prime-select on-demand`, quando o pacote `nvidia-prime` está instalado; é o padrão dele). Para abrir um programa na NVIDIA no Plasma: menu de contexto do programa, **Abrir com a placa de vídeo dedicada**, ou `prime-run <programa>`. Para usar sempre a NVIDIA: `sudo prime-select nvidia` e reinicie; para voltar: `sudo prime-select on-demand`. **[a confirmar com GPU real]**: que o `nvidia-prime` vem junto do driver na base 26.04; se não vier, o DanOS só registra isso no log e o comportamento padrão do driver vale (ver #71).

## Trocar de driver
```sh
ubuntu-drivers list              # drivers disponíveis para esta máquina
sudo ubuntu-drivers install      # o recomendado
sudo ubuntu-drivers install nvidia:580   # uma versão específica (exemplo)
```
Reinicie depois. Para voltar ao driver livre: `sudo apt purge '~nnvidia' && sudo apt autoremove`. O DanOS não reinstala: a marca `/var/lib/danos/gpu-setup/concluido` impede o serviço de rodar de novo.

## Tamanho e rede
- A ISO não leva driver: o hook `0290-nvidia-driver` **reprova a build** se aparecer pacote `nvidia-driver-*`, `nvidia-kernel-*`, `nvidia-dkms-*`, `linux-modules-nvidia-*`, `libnvidia-*` ou `nvidia-smi`.
- Pacotes declarados em `desktop.list.chroot`: `ubuntu-drivers-common`, `pciutils` e `mokutil`. A base do Kubuntu já os traz. Medido no CI do PR #222: ISO de 3,39 GiB e 2308 pacotes, iguais aos da `main` (limite 3,5 GiB).
- Nenhuma porta de rede aberta e nenhum serviço novo de rede. O `danos-gpu-setup.service` só faz o `apt` falar com o repositório do Ubuntu (e só quando há NVIDIA). O driver pesa algumas centenas de MiB no disco do sistema instalado.
- Nada de telemetria. O `ubuntu-drivers` roda com `--no-oem` (não habilita repositório de OEM).

## Arquivos
| Arquivo | Papel |
|---|---|
| `/usr/lib/danos/danos-gpu-setup` | Detecção, instalação e aviso. |
| `/usr/lib/systemd/system/danos-gpu-setup.service` | Primeiro boot com rede (fora do live). |
| `/etc/NetworkManager/dispatcher.d/90-danos-gpu-setup` | Tenta de novo quando uma conexão sobe. |
| `/etc/calamares/modules/shellprocess_danos-gpu.conf` | Etapa do instalador. Declarada como instância `danos-gpu` (`module: shellprocess`) no `settings.conf` próprio (#46) e ligada na sequência `exec` depois de `packages` e antes de `initramfscfg`. |
| `/usr/lib/systemd/user/danos-gpu-aviso.{path,service}` | Notificação ao usuário. |
| `iso/config/hooks/normal/0290-nvidia-driver.hook.chroot` | Confere tudo na build e simula `ubuntu-drivers list` com NVIDIA. |

## Testes
- `tests/iso/nvidia-driver.bats` (CI, sem GPU): detecção com saídas do `lspci -Dnn` (`tests/iso/fixtures/lspci`: NVIDIA, híbrida com Intel e com AMD, AMD, Intel, VM; as linhas seguem o formato real e os IDs de PCI são reais, mas foram escritas à mão, não capturadas de máquinas), escolha do caminho com e sem Secure Boot, falhas que não derrubam o instalador, avisos, e conferência dos arquivos reais e do hook.
- Hook `0290`, na build da ISO: `ubuntu-drivers list --include-dkms` com `UBUNTU_DRIVERS_SYS_DIR` apontando para um sysfs de mentira (GeForce RTX 4090, `10de:2684`, deve listar `nvidia-driver-N`; Intel UHD 630, não deve listar). Na base 26.04.1 do CI listou `nvidia-driver-620-open` para a RTX 4090 e nada para a Intel.

## Roteiro com NVIDIA real (não executado; lista única #212)
Em máquina com NVIDIA, de preferência uma de mesa e um notebook híbrido, cada uma com Secure Boot ligado e desligado:
1. Instalar com rede. No primeiro login: sem aviso; `nvidia-smi` lista a placa (T-INS-05); `mokutil --sb-state`; `lsmod | grep nvidia`; `journalctl -u danos-gpu-setup` vazio (a instalação já tinha feito).
2. Instalar **sem rede** e conectar no primeiro boot: aparece "pendente"; ao conectar, o serviço instala e avisa "reinicie"; depois de reiniciar, `nvidia-smi` funciona.
3. Sessão Wayland do Plasma abre sem tela preta (`echo $XDG_SESSION_TYPE` dá `wayland`; `cat /sys/module/nvidia_drm/parameters/modeset` dá `Y`).
4. Secure Boot ligado: o driver carrega sem MOK (`dmesg | grep -i nvidia`, sem `Key was rejected`). Se o Ubuntu só oferecer DKMS, o aviso de Secure Boot aparece e nada é instalado.
5. Híbrido: `prime-select query` dá `on-demand`; o desktop roda na integrada; `prime-run glxinfo | grep "OpenGL renderer"` mostra a NVIDIA.
6. Anotar a saída de `lspci -nn` e de `ubuntu-drivers list` de cada máquina (para virar fixture real).
