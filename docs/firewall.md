# Firewall ativo por padrão

Issue #63 (F2, RF34). A ISO e o sistema instalado nascem com o firewall ligado: **entrada negada, saída permitida, tráfego local permitido, nenhuma porta aberta**. A ferramenta é o `ufw`, com a interface `plasma-firewall` (módulo "Firewall" das Configurações do Sistema). O `firewalld` fica de fora, para não haver dois sistemas.

## O que a build faz

O hook `iso/config/hooks/normal/0175-firewall-ufw.hook.chroot` roda na construção da ISO e o Calamares copia o resultado para o sistema instalado.

| Arquivo | Ajuste |
|---|---|
| `/etc/ufw/ufw.conf` | `ENABLED=yes` (o pacote vem com `no`) |
| `/etc/default/ufw` | `DEFAULT_INPUT_POLICY="DROP"`, `DEFAULT_OUTPUT_POLICY="ACCEPT"`, `DEFAULT_FORWARD_POLICY="DROP"`, `IPV6=yes`, `MANAGE_BUILTINS=no` |
| `ufw.service` | habilitado (`systemctl enable`); aplica as regras no boot, antes da rede, sem exigir rede |

O hook também **confere**, sem alterar, que `/etc/ufw/before.rules` e `before6.rules` aceitam o tráfego local (`lo`), as respostas a conexões de saída e o DHCP (udp 67→68) e DHCPv6 (udp 546). Sem eles a rede não pegaria endereço. Se algo faltar, ou se `user.rules` trouxer porta aberta de fábrica, a **build falha**.

Pacotes: `ufw` (0.36.2) e `plasma-firewall` (6.6.4) já vêm na ISO base do Kubuntu 26.04.1 (conferido no manifesto da base); a lista `desktop.list.chroot` só os declara. A ISO não ganha pacote nem tamanho; o relatório do `build-iso` confirma o número de pacotes e o tamanho (limite 3,5 GiB).

## Testes no CI

- `tests/iso/firewall-ufw.bats` (job `tests`): o hook sobre um rootfs de mentira (liga, política, idempotência, regras base ausentes reprovam).
- Na build: o hook reprova a ISO se o ufw não ficar ligado com a política acima.
- No `boot-test` (BIOS e UEFI): a sonda `danos-boot-session-probe` escreve `DANOS-FIREWALL ufw=ativo entrada=deny saida=allow servico=enabled escutando=...`. O teste reprova com `firewall-desligado` se o ufw não estiver ativo no boot real, e reprova com `porta-aberta` se algo escutar fora de `localhost` (`ss -tuln`) além do mDNS do avahi (udp 5353, IPv4 e IPv6; medido nas duas runs do CI: é a única). A lista `escutando` vai ao log e ao resumo. Sem o `ss` a sonda escreve `escutando=ss-ausente` (reprova como `porta-aberta`, nunca aprova sem medir); sem a sonda ou com o campo vazio, o resultado é `firewall-sem-sonda`.

## Decisões do dono (#63)

- **Descoberta de rede (mDNS e SSDP).** O `before.rules` padrão do ufw aceita o **multicast** `224.0.0.251:5353` (mDNS) e `239.255.255.250:1900` (SSDP); não abre unicast. O DanOS mantém o arquivo do ufw intacto: o nome `.local` e a descoberta continuam. O `cups-browsed` segue mascarado (hook 0140).
- **KDE Connect.** A ISO nao traz mais o `kdeconnect` (removido na #202, R22-3), entao nenhuma porta 1714:1764 e aberta. Se o usuario instalar o KDE Connect, ele **nao pareia** ate liberar `1714:1764` em TCP e UDP pelo `plasma-firewall` (veja abaixo).

## Como liberar uma porta

Pelas Configurações do Sistema: **Segurança de rede → Firewall → Adicionar regra** (Entrada, Permitir, porta e protocolo). Pelo terminal:

```sh
sudo ufw allow 1714:1764/tcp
sudo ufw allow 1714:1764/udp   # KDE Connect
sudo ufw allow 8080/tcp        # exemplo: servidor de desenvolvimento acessado de outra máquina
sudo ufw status numbered       # ver
sudo ufw delete <número>       # remover
```

Acesso a `localhost` não precisa de regra. Para desligar (não recomendado): `sudo ufw disable`.

## Docker e contêineres

- **Podman rootless** usa rede em espaço de usuário (pasta, `slirp4netns`/`pasta`) e não depende de encaminhamento: funciona com a política de encaminhamento `DROP`.
- **Docker Engine (#59, modo B do [`danos-docker`](docker.md))** publica portas manipulando o `iptables` por conta própria e **contorna o `ufw`**: `docker run -p 8080:80` ficaria acessível de fora mesmo com `ufw` negando a entrada. O `danos-docker enable` grava `/etc/docker/daemon.json` com `"ip": "127.0.0.1"`, então `-p 8080:80` publica só em `127.0.0.1`; para publicar para a rede é preciso dizer `-p 0.0.0.0:8080:80`, e **o `ufw` não barra essa porta** (use a cadeia `DOCKER-USER` para barrar). O encaminhamento da ponte do Docker é feito pelo próprio Docker, sem regra `route` no `ufw` (a confirmar na VM, roteiro em [docker.md](docker.md)). Veja [docker.md](docker.md), "Firewall".
- **Podman com compatibilidade Docker (modo A, padrão)** não toca o `iptables` nem o `ufw` (rede rootless).

## VPN e Wi-Fi

O firewall só filtra **entrada** e **encaminhamento**; a saída é livre, então conectar a Wi-Fi, a VPN e a DHCP (regras base acima) não é bloqueado. Perfis do NetworkManager não são alterados.

## Roteiro de teste no hardware (a confirmar pelo dono)

Não feito em máquina real neste PR (só CI e QEMU). Na ISO instalada:

1. `sudo ufw status verbose` mostra `Status: active` e `Default: deny (incoming), allow (outgoing)` (a parte "routed" depende de o encaminhamento de IP estar ligado).
2. `ss -tulpn`: nada escutando fora de `localhost`, exceto o `avahi-daemon` (udp 5353, mDNS).
3. Conectar a uma rede Wi-Fi e a uma VPN (WireGuard ou OpenVPN pelo NetworkManager): conecta e navega.
4. Imprimir em uma impressora de rede adicionada por endereço (IPP, saída).
5. `podman run --rm docker.io/library/alpine wget -qO- example.com`: responde.
6. Abrir **Configurações do Sistema → Firewall**: o módulo mostra "ativo" e permite adicionar regra.