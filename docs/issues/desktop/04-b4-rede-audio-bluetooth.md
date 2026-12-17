---
key: B4
size: M
---
**Épico:** {{EB}}
**Requisitos:** RF30, RF34
**Dependências:** {{B1}}

## Problema
Rede, áudio e Bluetooth são os primeiros motivos de desistência de uma distro nova. Precisam funcionar sem configuração, e a VM não prova isso.

## Dados verificados (24.04 e 26.04)
Existem: `network-manager`, `plasma-nm`, `network-manager-openvpn`, `network-manager-vpnc`, `network-manager-openconnect`, `bluez`, `bluedevil`, `pipewire`, `pipewire-pulse`, `pipewire-audio`, `wireplumber`, `plasma-pa`.

## Especificação
- **Rede:** NetworkManager gerencia tudo. Applet `plasma-nm` no painel. Plugins de VPN: OpenVPN, VPNC e OpenConnect. WireGuard: confirmar o suporte nativo do NetworkManager na versão da base e documentar a importação de perfis.
- **Áudio:** PipeWire com `pipewire-pulse` (compatível com PulseAudio) e `wireplumber`. Widget de volume `plasma-pa`.
- **Bluetooth:** `bluez` e `bluedevil`. Pareamento pelo applet. Suporte a áudio Bluetooth (A2DP) e perfis de headset.
- **Firmware:** drivers e firmware ficam em {{G2}}.
- **Sem configuração manual:** nada em `/etc` que o usuário precise editar para o caso comum.

## Tarefas
- [ ] Incluir pacotes na lista e confirmar as dependências no build
- [ ] Verificar o applet de rede, VPN e Bluetooth no painel
- [ ] Teste T-SYS-01 (Wi-Fi, Ethernet, VPN) em pelo menos dois computadores reais
- [ ] Teste T-SYS-02 (áudio e Bluetooth) em pelo menos dois computadores reais
- [ ] Documentar problemas conhecidos em `docs/hardware.md` ({{G1}})

## Critérios de aceite
- [ ] T-SYS-01 e T-SYS-02 passam em hardware real, com os modelos registrados
- [ ] Uma VPN OpenVPN de teste conecta pelo applet
- [ ] Fones Bluetooth pareiam e tocam som
