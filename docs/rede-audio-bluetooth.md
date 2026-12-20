# Rede, áudio e Bluetooth por padrão (#24, RF30, RF34)

A ISO nasce com rede, áudio e Bluetooth funcionando sem configuração manual: nada em `/etc` precisa ser editado no caso comum. Quase tudo já vem na base (Kubuntu 26.04.1, Plasma 6.6.6); este trabalho confere que continua assim, habilita os serviços de forma explícita e prova no boot que eles sobem.

## O que a ISO leva

Conferido no manifesto da base (`kubuntu-26.04.1-desktop-amd64.manifest`, 2293 pacotes) e no índice `resolute` do Ubuntu.

| Parte | Pacotes | Origem |
|---|---|---|
| Rede | `network-manager` 1.54.3, `plasma-nm` 6.6.6 (applet no painel) | base |
| VPN | `network-manager-openvpn` 1.12.5, `network-manager-openconnect` 1.2.10 | base |
| VPN | **`network-manager-vpnc` 1.4.0 e `vpnc` 0.5.3** | **novos**, universe |
| VPN | WireGuard | nativo do NetworkManager e do kernel, sem pacote |
| Áudio | `pipewire`, `pipewire-pulse`, `pipewire-audio`, `wireplumber` 0.5.13, `plasma-pa` 6.6.5 (widget de volume) | base |
| Bluetooth | `bluez` 5.85, `bluedevil` 6.6.4 (applet e módulo), `libspa-0.2-bluetooth` (A2DP e headset no PipeWire) | base |

O daemon do PulseAudio não está na base (só o `pulseaudio-utils`, com o `pactl`): o servidor de áudio é o PipeWire, com o `pipewire-pulse` falando o protocolo do PulseAudio para os aplicativos.

### Pacote novo: `network-manager-vpnc` e `vpnc`

A spec pede plugins de VPN para OpenVPN, VPNC e OpenConnect. A base traz os de OpenVPN e OpenConnect (e o de PPTP, que não é pedido), mas **não** o de VPNC. Entram os dois pacotes do universe abaixo (as outras dependências, como `vpnc-scripts`, `libgcrypt20` e `libgnutls30t64`, já estão na base).

| Pacote | Versão | Instalado | Download |
|---|---|---|---|
| `network-manager-vpnc` | 1.4.0-3build1 | 698 kB | 122 kB |
| `vpnc` | 0.5.3+git20241220-2build1 | 243 kB | 86 kB |

Total: cerca de 0,94 MiB instalados e 208 kB de download, 2 pacotes a mais (2293 para 2295). **Medido** na build do PR #209 (job `measure`): ISO de 3,38 GiB, igual à da `main` (limite 3,5 GiB; folga de cerca de 0,12 GiB). RAM em repouso na VM do CI: 1514 MiB contra 1496 MiB da `main` (+1,2%, limite de alta de 5%); a diferença vem em parte da placa de som HDA que o `boot-test.sh` passou a ligar na VM (o WirePlumber enumera uma saída ALSA), então o valor da `main` sem placa de som não é diretamente comparável. **Portas de rede:** nenhuma. O `vpnc` é um cliente que roda sob demanda, sem daemon e sem soquete em escuta.

## O que o hook e a sonda garantem

- **Hook `0230-rede-audio-bluetooth`** (`iso/config/hooks/normal/`): reprova a build se faltar o NetworkManager, o applet `plasma-nm`, qualquer um dos três plugins de VPN, o PipeWire, o `pipewire-pulse`, o WirePlumber, o widget `plasma-pa`, o `bluetoothd` ou o applet do `bluedevil`; se o daemon do PulseAudio estiver instalado; ou se `/etc/bluetooth/main.conf` (ou `main.conf.d`) tiver `AutoEnable=false`. Depois habilita `NetworkManager.service` e `bluetooth.service` (sistema) e `pipewire.socket`, `pipewire-pulse.socket` e `wireplumber.service` (usuário, `systemctl --global`), em vez de depender do preset da base. Nenhum arquivo de configuração é escrito: os padrões da base servem.
- **Sonda `danos-boot-rede-audio-probe`** (`/usr/lib/danos/`, só roda com `danos.boot-test` no kernel): escreve no serial a linha `DANOS-REDE-AUDIO ...`. O `scripts/boot-test.sh` reprova se algum campo não tiver o valor esperado:

| Campo (valor esperado) | Resultado se falhar | O que prova |
|---|---|---|
| `nm=ativo` | `nm-inativo` | `NetworkManager.service` ativo |
| `conexao=ok` | `sem-rede` | `nmcli` diz `connected` (a VM tem Ethernet com DHCP; espera até 180 s) |
| `plasma-nm=ok` | `plasma-nm-ausente` | applet de rede no painel |
| `vpn=ok` | `vpn-sem-plugin` | plugins OpenVPN, VPNC e OpenConnect |
| `wireguard=ok` | `wireguard-ausente` | módulo `wireguard` do kernel (o NetworkManager o usa sem plugin) |
| `pipewire=ok` | `sem-pipewire` | `pactl info` responde e diz `on PipeWire` |
| `saida=ok` | `sem-saida-de-audio` | saída padrão que não é a de mentira (`auto_null`); a VM leva uma placa HDA sem saída real (`-audiodev none`) |
| `wireplumber=ativo` | `wireplumber-inativo` | serviço de usuário ativo |
| `pulseaudio=ausente` | `pulseaudio-presente` | sem o daemon do PulseAudio |
| `plasma-pa=ok` | `plasma-pa-ausente` | widget de volume |
| `bluez=ok` | `bluetooth-fora` | `bluetooth.service` habilitado e `bluetoothd` presente; ativo se a VM tiver adaptador |
| `bluedevil=ok` | `bluedevil-ausente` | applet de Bluetooth |
| `autoenable=ok` | `bluetooth-desligado-no-boot` | sem `AutoEnable=false` |

Sem resposta da sonda: `rede-audio-sem-sonda`. A linha também informa `adaptadores=N`, o número de adaptadores Bluetooth da VM (0 no CI). A sonda é um serviço próprio (`danos-boot-rede-audio-probe.service`) e não mexe na `danos-boot-session-probe`, para os dois evoluírem sem conflito.

**O que o CI não prova:** a VM do CI não tem rádio Wi-Fi nem Bluetooth, então o pareamento, o áudio por Bluetooth, o Wi-Fi e uma VPN real só se provam em hardware (roteiro abaixo).

## Bluetooth ligado no boot (decisão do dono, mudável)

**Padrão: ligado.** O BlueZ 5.85 liga o adaptador sozinho (`AutoEnable=true`, o padrão do `main.conf`, que o hook só impede de ser desligado). Escolha do dono em 2026-12-20, via coordenação, entre ligado, desligado e lembrar o último estado. Motivo: o RF34 pede Bluetooth que funcione sem configuração, e um fone já pareado reconecta sozinho. Custo: o rádio fica ligado em todo boot, com um pouco mais de bateria em notebook. **O dono pode mudar:** para nascer desligado, `AutoEnable=false` em `/etc/bluetooth/main.conf` (ou num arquivo de `main.conf.d`), e remover a checagem `autoenable` do hook e da sonda.

**O `bluedevil` já guarda o último estado, por usuário.** Conferido no código do `bluedevil` (`src/kded/devicemonitor.cpp` e `src/settings/bluedevilglobalsettings.kcfg`, ramo `master`; a versão da ISO é 6.6.4): o módulo `kded` do `bluedevil` tem a opção `launchState` (`remember`, `enable` ou `disable`), com padrão **`remember`**. Com `remember`, ao fechar a sessão, suspender ou desligar ele grava, para cada adaptador, `<endereço>_powered` no grupo `[Adapters]` de `~/.config/bluedevilglobalrc` e, ao entrar, religa ou desliga o adaptador conforme esse valor (sem registro, o adaptador fica ligado). Na prática: se o usuário desligar o Bluetooth no applet, ele continua desligado nos próximos logins; para quem nunca mexeu, fica ligado. O `AutoEnable` do BlueZ vale só até o `bluedevil` assumir, a cada login. **A confirmar na VM com adaptador USB (roteiro, item 4):** que o estado desligado persiste entre logins na versão 6.6.4 da ISO.

## Padrões que o DanOS não muda

- **Teste de conectividade do NetworkManager** (`connectivity-check.ubuntu.com`): continua como na base, decisão em aberto do dono em [privacidade-rede.md](privacidade-rede.md).
- **Firewall:** a saída é livre e o DHCP é aceito, então Wi-Fi, Ethernet e VPN conectam ([firewall.md](firewall.md)). Nenhuma porta de entrada é aberta por este trabalho.
- **Wi-Fi:** MAC aleatório e economia de energia ficam nos padrões do NetworkManager da base.

## WireGuard: importar um perfil

O NetworkManager 1.54 cria conexões WireGuard sem plugin (o módulo vem no kernel; a sonda do boot-test confere). Para importar um `.conf` do provedor:

1. Applet de rede no painel, **Configurar conexões de rede**, botão **+**, **Importar uma configuração VPN salva** e escolher o arquivo; ou
2. no terminal: `nmcli connection import type wireguard file perfil.conf`.

A conexão aparece no applet, que a liga e desliga como as outras VPNs. O `wg` (`wireguard-tools`, 319 kB) não é necessário e não vai na ISO.

## Roteiro de teste em hardware real (dono)

Tudo que exige rádio ou fone reais. O CI não cobre; a #24 fecha com o código e a documentação deste trabalho, e estes testes (T-SYS-01 e T-SYS-02, em pelo menos dois computadores, com os modelos registrados em [hardware.md](hardware.md)) ficam como caixas de marcar na issue #212 (Testes em hardware real, lista única).

1. **T-SYS-01, Wi-Fi e Ethernet:** conectar a uma rede Wi-Fi (WPA2 ou WPA3) pelo applet, navegar; trocar para Ethernet (cabo) e ver a conexão continuar.
2. **T-SYS-01, VPN:** importar um perfil OpenVPN de teste e conectar pelo applet (critério de aceite); repetir com WireGuard e, se houver servidor, VPNC ou OpenConnect.
3. **T-SYS-02, áudio:** tocar um som pelo alto-falante, ajustar o volume no widget do painel, trocar de saída (fone com fio) e conferir `pactl info` com `Server Name: ... on PipeWire`.
4. **T-SYS-02, Bluetooth:** com o Bluetooth ligado no boot (sem tocar em nada), parear um fone pelo applet, tocar som (A2DP) e testar o microfone do fone (perfil de headset); reiniciar e ver o fone reconectar. Desligar o Bluetooth no applet, sair e entrar na sessão e conferir que continua desligado (comportamento do `bluedevil`).
5. Anotar o que não funcionar em [hardware.md](hardware.md) (#68).

## Quando a base mudar

Se uma versão nova da base trouxer o `pulseaudio` ou tirar um plugin, o hook `0230` reprova a build com o pacote faltando. O `network-manager-vpnc` vem do universe: se sair de lá, `scripts/check-packages.sh` reprova a lista.
