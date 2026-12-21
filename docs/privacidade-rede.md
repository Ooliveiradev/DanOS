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
| `*.mozilla.org`, `*.mozilla.com`, `*.mozilla.net`, `detectportal.firefox.com`, `mozilla.map.fastly.net` | Firefox | listas de segurança, certificados, configuração remota, portal cativo; a telemetria fica desligada por política (`DisableTelemetry`, `DisableFirefoxStudies`) e a geolocalização e a detecção de país também (`geo.enabled` e `browser.region.*`, ver abaixo) | não abrir o Firefox |
| `connectivity-check.ubuntu.com` | NetworkManager | teste de conectividade e detecção de portal cativo de Wi-Fi (decisão do dono: fica ligado) | ver "Checagem de conectividade" |
| `ntp.ubuntu.com`, `*.ntp.ubuntu.com`, `ntp-bootstrap.ubuntu.com` | systemd-timesyncd | acerto do relógio | `timedatectl set-ntp false` |
| `fwupd.org`, `*.fwupd.org` | fwupd | metadados de firmware do LVFS | `systemctl disable --now fwupd-refresh.timer` |
| `dl.flathub.org`, `flathub.org` | Flatpak | repositório Flathub (hook 0100) | `flatpak remote-delete flathub` |
| `*.arpa` | resolvedor | consultas reversas e de descoberta do resolvedor; sem contato com terceiros | não se aplica |

A lista é um ponto de partida: cada destino que aparecer como **NOVO** vira uma de duas ações, desligar o componente ou acrescentar a linha em `rede-destinos.conf` com o motivo (e uma linha nesta tabela).

## Primeira medição (CI, boot BIOS, 529 pacotes capturados)

O live contatou 12 destinos. Entraram na lista: o Firefox (`*.mozilla.org`, `*.mozilla.com`, `*.mozilla.net`, `mozilla.map.fastly.net`) e o acerto do relógio do systemd-timesyncd (`*.ntp.ubuntu.com` por NTS na tcp 4460 e udp 123, `ntp-bootstrap.ubuntu.com`). **Ficaram como NOVO**, porque não era possível decidir só pelo log:

| Destino | Contato | Origem provável | Situação |
|---|---|---|---|
| `api.beacondb.net` | tcp 443 | geolocalização do Firefox (serviço de localização por Wi-Fi; `location.services.mozilla.com` também foi consultado; é a detecção de país, desligada em seguida, ver "Detecção de país do Firefox") | **Decidido pelo dono (R23-4): geolocalização desligada por padrão.** Ver "Geolocalização do Firefox" abaixo. O destino deve sumir da próxima medição do CI. |
| `changelogs.ubuntu.com` | tcp 443 | verificação de nova versão do Ubuntu. Ver "changelogs.ubuntu.com: origem" abaixo | **Continua NOVO, de propósito**: origem rastreada e registrada, comportamento não mudado. |

## Geolocalização do Firefox: desligada por padrão

Decisão do dono (R23-4, partes da #22 e da #62): o Firefox não faz mais geolocalização por padrão. A política do sistema `iso/config/includes.chroot/etc/firefox/policies/policies.json` fixa `Preferences` → `geo.enabled` = `false` com `Status` `locked` (o usuário não religa em `about:config` nem em `about:preferences`). O Firefox desativa a API `navigator.geolocation` e, com ela, as consultas ao serviço de localização por Wi-Fi (`api.beacondb.net`). O `location.services.mozilla.com` **não é coberto** pela `geo.enabled`: ele continuou aparecendo no boot-test do CI depois do R23-4 (PR 211, run 50636971298); ver "Detecção de país do Firefox". Os sites que pedem a localização recebem negação. As outras proteções não mudam (`DisableTelemetry`, `DisableFirefoxStudies`, `DisableAppUpdate`).

Garantia na build: o hook `0105-firefox-mozilla` reprova a build se a entrada faltar, estiver ligada ou sem a trava; a sonda `danos-boot-session-probe` só escreve `politicas=ok` com ela, e o `boot-test` reprova com `firefox-sem-politicas`. Testes bats `T-FFMOZ-15` a `18` (job `tests`). Para religar numa máquina: apague a entrada de `/etc/firefox/policies/policies.json` (ou mude o valor) e reinicie o Firefox; a próxima build da ISO volta a reprovar enquanto o arquivo do repositório não mudar.

## Detecção de país do Firefox: desligada por padrão

Decisão do dono (R24-2): o Firefox também não detecta o país. O `location.services.mozilla.com` seguia no log do `boot-test` depois do R23-4 e é o serviço de região do Firefox (`browser.region.network.url`, lido por `Region.sys.mjs`). A mesma política de sistema trava em `Preferences`: `browser.region.network.url` = `""` (sem URL o Firefox não faz a consulta), `browser.region.update.enabled` = `false` (sem a atualização periódica da região) e `browser.region.network.scan` = `false` (não envia pontos de Wi-Fi). Todas com `Status` `locked`. Os nomes foram conferidos no código do Firefox (`Region.sys.mjs`) e `browser.` está na lista de prefixos aceitos pela política `Preferences` (`Policies.sys.mjs`).

Efeito: o Firefox fica sem região detectada. O efeito sobre o mecanismo de busca padrão e as ofertas regionais **não foi medido numa VM**; está no roteiro de teste de `docs/firefox.md` (abrir o Firefox em pt-BR e pesquisar). Pelo código do Firefox, sem região o `SearchService.sys.mjs` seleciona a configuração de busca com a região `unknown` (`Region.home || "unknown"`), e o `Region.sys.mjs` volta sem consultar a rede quando `browser.region.network.url` está vazia; a escolha do mecanismo então depende só do idioma (pt-BR). O hook `0105-firefox-mozilla` reprova a build se faltar alguma das três, e a sonda do boot só escreve `politicas=ok` com elas (`T-FFMOZ-19` a `22`). **Lista de destinos:** `location.services.mozilla.com` nunca teve linha própria em `iso/config/rede-destinos.conf`; ele passava pelo curinga `*.mozilla.com`, que também cobre `firefox.settings.services.mozilla.com` e `services.addons.mozilla.org` (ainda usados), então o curinga fica. Confirmado no CI (PR 213, run 50643798455): `location.services.mozilla.com` não aparece na tabela de destinos do `boot-test` em BIOS nem em UEFI, e `api.beacondb.net` também não; o único NOVO é `changelogs.ubuntu.com`. Para religar numa máquina: apague as três entradas de `/etc/firefox/policies/policies.json` e reinicie o Firefox; a próxima build da ISO reprova enquanto o arquivo do repositório não mudar.

## `changelogs.ubuntu.com`: origem

O que está comprovado: `https://changelogs.ubuntu.com/meta-release-lts` é o arquivo de versões do `ubuntu-release-upgrader` (`/etc/update-manager/meta-release`), que informa se há versão nova do Ubuntu; o `do-release-upgrade` e os avisos de nova versão o leem. O Kubuntu avisa a nova versão pelo `plasma-distro-release-notifier` (o `update-notifier-common`, dependência dele, está declarado em `desktop.list.chroot`), e a frequência e o tipo de aviso (`Prompt=lts|normal|never`) vêm de `/etc/update-manager/release-upgrades`. Esse é o candidato principal e substitui os dois da primeira medição. O `apt changelog` e o painel de detalhes de atualização do Discover (PackageKit) também podem buscar listas de mudanças nesse servidor, mas só quando o usuário pede, não no boot, então não explicam o contato visto no live. **Não está provado por captura de processo**: não há VM com rede nesta rodada, e a captura do CI só vê nomes de destino, não o processo. Nada foi mudado: `/etc/update-manager/release-upgrades` fica como a base traz, a linha não entra em `rede-destinos.conf` (continua NOVO no aviso do `boot-test`, que só avisa) e `update-notifier-motd.timer` segue mascarado pelo hook 0170.

Para fechar a origem numa VM com a ISO (dono ou testador): `sudo resolvectl flush-caches`, rode `sudo ss -tpn dport = :443` repetidamente durante a primeira meia hora e anote o processo dono da conexão para `changelogs.ubuntu.com` (confira o IP com `resolvectl query changelogs.ubuntu.com`). Com o processo conhecido, a escolha seria entre manter (documentar na tabela de destinos esperados) e `Prompt=never` em `/etc/update-manager/release-upgrades` (some o aviso de nova versão; produto, decisão do dono).

## Checagem de conectividade do NetworkManager: fica ligada

Decisão do dono (R23-4): a checagem **fica ligada**. O NetworkManager do Ubuntu consulta `connectivity-check.ubuntu.com` periodicamente, um contato com a Canonical, e é com ele que o sistema detecta o **portal cativo de Wi-Fi** (hotel, aeroporto, faculdade) e abre a página de login. O destino está em `iso/config/rede-destinos.conf` como esperado, com esse motivo (teste `T-REDE-17`). Quem quiser desligar: `[connectivity]` com `enabled=false` em `/etc/NetworkManager/conf.d/` (perde a detecção de portal cativo). A auditoria passa a tratar o destino como novo se a linha sair da lista.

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
