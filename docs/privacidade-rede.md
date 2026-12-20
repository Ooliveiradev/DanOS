# Auditoria de rede: para onde o DanOS fala sozinho

Issue #62 (F1, RNF06). "Sem telemetria" só vale se for verificado. Esta página descreve a **auditoria automática de destinos de rede** feita no teste de boot da ISO e o roteiro manual de captura longa. A lista pública final "destino, motivo, como desligar" (`docs/privacidade.md`) e a remoção dos pacotes de relatório ficam para os próximos passos (veja o fim da página).

## Como funciona

1. O `scripts/boot-test.sh` inicia a ISO de teste no QEMU (BIOS e UEFI) com a placa de rede padrão (e1000, modo usuário) e uma **captura pcap feita pelo próprio QEMU** (`-object filter-dump`). A captura fica no host: nada é instalado na ISO, nenhum hook novo, nenhuma porta nova.
2. No fim do teste, o `scripts/audit-rede.sh` lê o pcap e extrai os destinos:
   - nomes consultados no DNS (porta 53);
   - conexões de saída (TCP SYN e UDP a endereço público), nomeadas pelo nome do TLS (SNI) ou pela resposta do DNS;
   - conexão sem nome conhecido entra como `ip:porta`;
   - consulta DNS feita direto a um resolvedor público (fora do resolvedor do QEMU) entra como `ip:53`.

   DHCP, mDNS (multicast) e o resolvedor do QEMU não contam.
3. Cada destino é comparado com `iso/config/rede-destinos.conf` (padrão, componente, motivo). O resultado vai para o log, para o **resumo do job** (tabela "esperado" ou **NOVO**) e para o artefato `boot-<modo>` (arquivo `rede.md`, 14 dias). O pcap em si não vai ao artefato.

## Destino novo: aviso ou reprovação

Decisão do dono (#62): **por padrão só avisa.** O `boot-test` escreve uma anotação `::warning::` com os destinos novos e a tabela no resumo do job, e o teste continua aprovado. Com `DANOS_REDE_ESTRITO=1` no ambiente do passo, o destino novo (ou a falta de captura válida) **reprova** o teste (`rede-destino-novo`, `rede-sem-captura`). O plano é medir 1 ou 2 rodadas, ajustar a lista e ligar o modo estrito no workflow.

## Destinos esperados

| Destino | Componente | Motivo | Como desligar |
|---|---|---|---|
| `archive.ubuntu.com`, `security.ubuntu.com`, `*.archive.ubuntu.com` | `apt` | pacotes e atualizações de segurança | trocar o espelho em Fontes de software |
| `packages.mozilla.org` | `apt` | repositório APT do Firefox (#22) | remover o repositório (o Firefox deixa de atualizar) |
| `*.mozilla.org`, `*.mozilla.com`, `*.mozilla.net`, `detectportal.firefox.com`, `mozilla.map.fastly.net` | Firefox | listas de segurança, certificados, configuração remota, portal cativo; a telemetria fica desligada por política (`DisableTelemetry`, `DisableFirefoxStudies`) | não abrir o Firefox |
| `connectivity-check.ubuntu.com` | NetworkManager | teste de conectividade e detecção de portal cativo | ver "Decisão em aberto" |
| `ntp.ubuntu.com`, `*.ntp.ubuntu.com`, `ntp-bootstrap.ubuntu.com` | systemd-timesyncd | acerto do relógio | `timedatectl set-ntp false` |
| `fwupd.org`, `*.fwupd.org` | fwupd | metadados de firmware do LVFS | `systemctl disable --now fwupd-refresh.timer` |
| `dl.flathub.org`, `flathub.org` | Flatpak | repositório Flathub (hook 0100) | `flatpak remote-delete flathub` |
| `*.arpa` | resolvedor | consultas reversas e de descoberta do resolvedor; sem contato com terceiros | não se aplica |

A lista é um ponto de partida: cada destino que aparecer como **NOVO** vira uma de duas ações, desligar o componente ou acrescentar a linha em `rede-destinos.conf` com o motivo (e uma linha nesta tabela).

## Primeira medição (CI, boot BIOS, 529 pacotes capturados)

O live contatou 12 destinos. Entraram na lista: o Firefox (`*.mozilla.org`, `*.mozilla.com`, `*.mozilla.net`, `mozilla.map.fastly.net`) e o acerto do relógio do systemd-timesyncd (`*.ntp.ubuntu.com` por NTS na tcp 4460 e udp 123, `ntp-bootstrap.ubuntu.com`). **Ficaram como NOVO, em aberto para o dono**, porque não é possível decidir só pelo log:

| Destino | Contato | Origem provável | Opções |
|---|---|---|---|
| `api.beacondb.net` | tcp 443 | geolocalização do Firefox (serviço de localização por Wi-Fi; `location.services.mozilla.com` também foi consultado) | A) documentar e manter; B) desligar a geolocalização por política do Firefox (`geo.enabled=false` em `policies.json`); recomendação: B, é o contato que mais se parece com telemetria de localização |
| `changelogs.ubuntu.com` | tcp 443 | ainda não identificado (candidatos: Discover/PackageKit ou `update-notifier`) | rastrear o processo numa VM; depois desligar ou documentar |

## Decisão em aberto (dono): checagem de conectividade

O NetworkManager do Ubuntu consulta `connectivity-check.ubuntu.com` periodicamente. Isso é um contato com a Canonical. Estado atual: **mantida** (o portal cativo de hotel e aeroporto continua sendo detectado), documentada aqui e na lista de destinos esperados. A alternativa é desligar (`[connectivity] enabled=false` em `/etc/NetworkManager/conf.d/`), ao custo de perder a detecção de portal cativo. O dono decide; a auditoria passa a tratar o destino como novo se a linha sair da lista.

## Limites desta auditoria

- A captura do CI cobre o **boot e a sessão live até a sonda do navegador** (alguns minutos), não os 30 minutos ociosos da spec. Serviços com temporizador longo (fwupd, atualizações do Discover) podem não aparecer. Use o roteiro abaixo para a medição longa.
- O SNI (nome do TLS) é lido no primeiro segmento do ClientHello. Vários nomes no mesmo IP aparecem todos. Sem nome, o destino aparece como `ip:porta` e conta como novo.
- DNS sobre HTTPS e QUIC com nome criptografado não são nomeados; também aparecem como `ip:porta`.
- Só TCP e UDP (IPv4 e IPv6, com cabeçalhos de extensão) são lidos; ICMP e outros protocolos não entram. O QEMU grava no máximo 2048 bytes por quadro (`maxlen`), o que só corta quadros agrupados. Captura sem nenhum pacote é erro (código 2), não aprovação.

## Roteiro manual: captura longa (T-SYS-04)

Para o dono ou quem testa, numa VM com a ISO instalada ou no live (não roda no CI):

1. Inicie a VM com rede em modo NAT e faça o primeiro login.
2. No host, capture a interface virtual (ou use `-object filter-dump` como o `boot-test`): `sudo tcpdump -i <interface> -w rede-30min.pcap` e **deixe 30 minutos ocioso**. Depois use o sistema **10 minutos** (Firefox, Discover, Configurações) numa segunda captura.
3. Analise cada captura: `scripts/audit-rede.sh rede-30min.pcap`. A saída é a tabela do resumo do job; o código de saída é 10 quando há destino novo.
4. Registre no PR os destinos novos e a decisão (desligar ou documentar).

Aprovado quando, em 10 minutos ocioso, só aparecem repositórios `apt` e destinos documentados (T-SYS-04).

## Testes

- `tests/iso/audit-rede.bats` (job `tests`): gera capturas pcap de mentira (DNS, TCP SYN, TLS ClientHello, DHCP, mDNS) e confere esperado, novo, `ip:porta`, higienização do nome vindo da rede, erros e a lista real.
- `scripts/boot-test.sh` (BIOS e UEFI): a auditoria roda no fim; o resultado entra no resumo do job.
- `shellcheck` cobre `scripts/audit-rede.sh` e o `boot-test`.

## Próximos passos (fora desta página)

- Remover `ubuntu-report`, `popularity-contest`, `whoopsie`, `apport` e `motd-news-config` da imagem, depois de verificar dependências reversas no sistema real (`scripts/inventory.sh` e `apt-cache rdepends`), via `iso/config/purge.list`. O hook 0130 já desliga o `motd-news`.
- `docs/privacidade.md`: tabela pública final, conferida por captura real. Os coletores do KDE (KUserFeedback) estão em [privacidade-coletores.md](privacidade-coletores.md).
- Ligar `DANOS_REDE_ESTRITO=1` no workflow depois de 1 ou 2 rodadas de medição.
