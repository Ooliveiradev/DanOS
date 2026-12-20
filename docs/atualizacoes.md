# Atualizações pelo Discover, sem reinício forçado

Issue #26 (RF35, T-SYS-03). O Discover é a central de atualizações. Atualiza com o sistema em uso, avisa uma vez por dia no máximo e **nunca reinicia o computador sozinho**. A instalação automática de correções é opcional e vem **desligada**.

Este documento cobre a ISO (pacotes, configuração, conferências no CI) e o roteiro de teste na VM. A página **Atualizações** do app de Configurações (#195) não muda: ela abre o Discover e mostra o aviso "Reinício necessário"; a página **Opções de atualização** hospeda o módulo do KDE. Nada disso foi duplicado aqui.

## O que a ISO faz

| Peça | Onde | Papel |
|---|---|---|
| `plasma-discover` com os backends PackageKit, Flatpak (hook `0200`) e fwupd | `desktop.list.chroot` | Mostra e aplica atualizações `.deb`, de Flatpak e de firmware. Sem o backend Snap (RF32). |
| `plasma-discover-notifier` | `desktop.list.chroot` | Ícone na bandeja e notificação de atualizações e de reinício recomendado. Inicia com a sessão (`/etc/xdg/autostart/org.kde.discover.notifier.desktop`). |
| `packagekit`, `fwupd` | `desktop.list.chroot` | Os motores. O PackageKit atende o Discover por D-Bus; o `fwupd` baixa os metadados de firmware do LVFS (decisão do dono). |
| `unattended-upgrades` | `desktop.list.chroot` | Instala sozinho as correções de segurança, **só se o usuário ligar**. |
| `/etc/xdg/discoverrc` e `/etc/xdg/PlasmaDiscoverUpdates` | `includes.chroot` | Padrões do Discover escritos por extenso (abaixo). |
| `/etc/apt/apt.conf.d/21danos-atualizacoes` | `includes.chroot` | Verificação diária e o **estado** da opção de segurança automática (`"0"` de fábrica). |
| `/etc/apt/apt.conf.d/52danos-unattended-upgrades` | `includes.chroot` | O que a opção instala quando ligada: só o canal de segurança do Ubuntu. |
| drop-ins de `fwupd-refresh.timer` e `.service` | `includes.chroot/etc/systemd/system` | Busca de metadados de firmware **uma vez por dia** e **só na tomada**. |
| `/usr/bin/danos-auto-seguranca` e a ação do polkit | `includes.chroot` | Liga, desliga e mostra a opção. Sem janela própria (abaixo). |
| Hook `0220-atualizacoes` | `iso/config/hooks/normal/` | Confere tudo e **reprova a build** se algo faltar ou estiver fora do combinado. O `build-iso` roda de novo sobre o rootfs final. |
| `DANOS-ATUALIZACOES` | sonda do boot (`danos-boot-session-probe`) e `boot-test.sh` | Confere no boot real (live) o que o `apt` e o Discover enxergam: verificação diária, segurança automática desligada, uma origem só, sem reinício automático, sem atualização offline. O autostart do notificador e os timers vão só para o log: a sessão live não traz o autostart do notificador (medido no CI, provavelmente removido pelo casper), então quem o confere é o hook `0220` sobre a imagem. |

O painel do DanOS não personaliza a bandeja: o notificador aparece nela como em qualquer Plasma (nenhuma configuração de painel é necessária).

## Padrões escolhidos e por quê

Todos vêm da especificação da issue (RF35). Nenhum é decisão nova.

| Padrão | Valor | Origem |
|---|---|---|
| Atualização "offline" (instala ao reiniciar) | **desligada**: `UseOfflineUpdates=false` em `[Software]` do `discoverrc` | "Não usar atualização offline que obrigue reiniciar, a menos que o usuário escolha". É o padrão do pacote (6.6.7); fica escrito para uma mudança do pacote não ligá-la sem aparecer num arquivo. O usuário pode escolher "Depois de reiniciar" em **Opções de atualização**. |
| Discover aplicando sozinho | **desligado**: `UseUnattendedUpdates=false` em `[Global]` do `PlasmaDiscoverUpdates` | "Sem atualizações automáticas que o surpreendam". |
| Frequência dos avisos | **diária**: `RequiredNotificationInterval=86400` | "Frequência de verificação (padrão diário)". |
| Verificação das listas do `apt` | **diária**: `APT::Periodic::Update-Package-Lists "1"` | Idem. O `apt-daily.timer` roda às 6 h e às 18 h com atraso aleatório e só atualiza uma vez por dia. |
| Bateria | `apt-daily.service` e `apt-daily-upgrade.service` já têm `ConditionACPower=true` (pacote `apt`). O DanOS acrescenta o mesmo ao `fwupd-refresh.service`. | "Sem consumir bateria". |
| `fwupd-refresh.timer` | **diário** (o pacote roda de hora em hora) | Idem. |
| Segurança automática | **desligada** de fábrica | "Desligado por padrão. O usuário liga nas Configurações". |
| Reinício automático | **nunca**: `Unattended-Upgrade::Automatic-Reboot "false"` e `InstallOnShutdown "false"` | RF35. Se uma correção pedir reinício, o Discover avisa e a página Atualizações mostra "Reinício necessário"; o usuário decide quando. |
| Origens da segurança automática | **só** `Ubuntu:${distro_codename}-security` | "Apenas o canal de segurança". O Ubuntu também lista o pocket da versão e o ESM; a lista do pacote é esvaziada (`#clear`). Mozilla (#22) e DanOS (#18) **não** entram: o Firefox atualiza pelo Discover quando o usuário aplica. |

`update-notifier-download.timer` e o `fwupd` ficam ligados por decisão do dono (`docs/privacidade-coletores.md`); o hook só confere que não estão mascarados.

### A armadilha do `${distro_id}`

O arquivo `50unattended-upgrades` do Ubuntu permite `"${distro_id}:${distro_codename}-security"`. O `unattended-upgrade` lê `distro_id` de `lsb_release -i -s`, que lê `DISTRIB_ID` do `/etc/lsb-release`. O hook `0130-marca` grava `DISTRIB_ID=DanOS`. Com o texto do pacote, o filtro viraria `DanOS:resolute-security`, que não casa com o `Origin: Ubuntu` do repositório de segurança: **nenhuma atualização seria instalada, sem erro visível**. Por isso o `52danos-unattended-upgrades` escreve `Ubuntu` por extenso. O codinome (`resolute`) continua o da base (`DISTRIB_CODENAME`). O hook `0220` e `tests/iso/atualizacoes.bats` reprovam se o `${distro_id}` voltar.

## A opção "atualizações de segurança automáticas"

O estado fica numa linha de `/etc/apt/apt.conf.d/21danos-atualizacoes`. O programa `danos-auto-seguranca` a troca:

```sh
danos-auto-seguranca estado      # ligado ou desligado (sem administrador)
sudo danos-auto-seguranca ligar
sudo danos-auto-seguranca desligar
```

Ele recusa ligar se o `52danos-unattended-upgrades` não estiver como o DanOS o entrega (uma origem só, a de segurança; sem reinício; sem instalar ao desligar) (assim a opção nunca passa a instalar mais do que segurança), não usa rede, não reinicia nada e não envia nada. A ação do polkit `org.danos.autoseguranca.alterar` pede a senha do administrador (`auth_admin_keep` só em `allow_active`, sessão ativa e local; `allow_any` e `allow_inactive` são `no`, igual à ação da Privacidade, e o hook `0220` reprova a build se mudar; mecanismo único: `pkexec` com `org.freedesktop.policykit.exec.path`, o app nunca roda como administrador). O programa usa ambiente limpo (`PATH`, `LC_ALL` e `IFS` fixos; descarta `ENV`, `BASH_ENV` e `CDPATH`), recusa qualquer argumento fora de `estado`, `ligar` e `desligar` e, como administrador, recusa a variável de testes `DANOS_APT_CONF_DIR`; o app de Configurações poderá chamar `pkexec /usr/bin/danos-auto-seguranca ligar`.

**O que falta nesta issue:** o interruptor na página do app de Configurações (QML e busca pt-BR/en-US, que dependem de Qt e do leiaute da página, decisão de design do dono). Até lá o usuário liga pelo terminal. A issue #26 continua aberta por isso.

Com a opção ligada, o `apt-daily-upgrade.timer` (6 h, só na tomada) instala as correções do canal de segurança. Para ver o que ele aceita: `sudo unattended-upgrade --dry-run -d` mostra `Allowed origins are: o=Ubuntu,a=resolute-security`.

O módulo do KDE em **Opções de atualização** tem também "Atualizar software: Automaticamente". É a opção do próprio Discover (`UseUnattendedUpdates`), diferente da opção acima; o padrão do DanOS é "Manualmente". O roteiro abaixo confere o que ela faz.

## Privacidade

Nenhum serviço de relatório está ativo: o hook `0170-coletores-desligados` segue desligando `apport`, `whoopsie`, `apt-news` e os outros, e o Discover usa o mesmo `PlasmaUserFeedback` (`FeedbackLevel=0`). O `unattended-upgrades` não tem e-mail configurado. O tráfego novo é o que a spec permite: o `apt` para os repositórios do Ubuntu, o PackageKit, o Flathub e o LVFS (metadados de firmware, uma vez por dia).

## Medição de tamanho e rede

- **Pacotes:** `plasma-discover` recomenda `plasma-discover-backend-fwupd` e `plasma-discover-notifier` (e o `kubuntu-desktop` lista o `fwupd` e o notificador); o `plasma-discover` recomenda `software-properties-qt`, que traz o `python3-software-properties`, e este recomenda o `unattended-upgrades`. Por isso a base do Kubuntu deve trazer os quatro. A lista só os declara (a build usa `--no-install-recommends`). No pior caso (a base não traz o `unattended-upgrades`) o acréscimo é `unattended-upgrades` 448 KiB, `ucf` 148 KiB e `lsb-base` 12 KiB (Installed-Size do índice `resolute`), cerca de 0,6 MiB (0,0006 GiB), dentro da folga de 0,12 GiB. O tamanho real da ISO fica no resumo do job `build` do `build-iso`.
- **Portas de rede:** nenhuma. O `unattended-upgrades` roda pelo timer e não escuta nada; PackageKit e fwupd usam D-Bus. O `boot-test` segue reprovando porta aberta fora de localhost.

## Roteiro T-SYS-03 (VM, para o dono)

O CI prova a configuração (arquivos, hook, `apt-config` e a sonda no boot da ISO), mas não roda o Discover. O que precisa de sessão Plasma, rede e pacotes desatualizados está **a confirmar**; marque "não executado" até haver o ambiente.

Prepare uma VM com o DanOS instalado e rede. Deixe um pacote pequeno desatualizado de propósito: escolha um com duas versões (`apt list -a <pacote>`) e instale a antiga, por exemplo `sudo apt install --allow-downgrades <pacote>=<versão-antiga>`.

| # | Passo | Resultado esperado |
|---|---|---|
| 1 | No sistema **instalado** (o live não inicia o notificador), entre na sessão e confira o ícone do Discover na bandeja. | O notificador está ativo (`pgrep -a DiscoverNotifier`). |
| 2 | `sudo apt update` (ou espere o `apt-daily`). | Em até um dia, o Discover avisa "atualizações disponíveis"; no máximo uma vez por dia. |
| 3 | Abra o Discover, **Atualizações**, aplique. Continue usando o sistema (navegador, arquivos). | Aplica com o sistema em uso, com progresso e resultado. **Não pede reinício e não reinicia sozinho** (RF35). |
| 4 | Instale uma atualização que peça reinício (kernel). | O Discover avisa que um reinício é recomendado; a página Atualizações do app mostra "Reinício necessário"; nada reinicia sozinho. |
| 5 | **Opções de atualização**: confira "Atualizar software: Manualmente", "Frequência de aviso: Diariamente" e "Aplicar atualizações: Imediatamente". | Os padrões do DanOS. Anote o que acontece ao escolher "Automaticamente" e "Depois de reiniciar" (o usuário pode escolher; o padrão não). |
| 6 | `danos-auto-seguranca estado`. | `desligado`. `sudo unattended-upgrade --dry-run -d` não instala nada fora da segurança. |
| 7 | `sudo danos-auto-seguranca ligar` e `sudo unattended-upgrade --dry-run -d`. | `Allowed origins are: o=Ubuntu,a=resolute-security`. Com um pacote desatualizado de `-updates` e outro de `-security`, só o de segurança aparece em "Packages that will be upgraded". |
| 8 | `sudo unattended-upgrade -d` (ou espere o `apt-daily-upgrade`). | Instala só segurança, sem reiniciar. Se faltar reinício, `/var/run/reboot-required` existe e o Discover avisa. |
| 9 | `sudo danos-auto-seguranca desligar`. | `danos-auto-seguranca estado` diz `desligado`. |
| 10 | Firmware: `fwupdmgr get-updates` (em VM costuma não haver dispositivo). | O Discover lista firmware quando o `fwupd` o oferece. Em hardware real, depende do fabricante (LVFS). |
| 11 | Bateria (notebook): `systemctl show -p ConditionACPower apt-daily.service fwupd-refresh.service` e desconecte a tomada. | As verificações não rodam na bateria. |
| 12 | Tráfego (T-SYS-04): `tcpdump` por 10 min ocioso. | Só repositórios do Ubuntu, Flathub e LVFS. |

## Padrões que o dono pode mudar

1. **Segurança automática desligada de fábrica** (a spec manda). Para vir ligada, troque o `"0"` do `21danos-atualizacoes`; o hook e o teste precisam acompanhar.
2. **Aviso uma vez por dia** (`RequiredNotificationInterval`). Quem prefere mais ou menos muda em **Opções de atualização**.
3. **Só `-security` na instalação automática.** Incluir `-updates` ou o Firefox da Mozilla é decisão de produto: aumenta o que muda sem o usuário ver.
4. **`fwupd-refresh` diário** em vez de horário. O `Persistent=true` do pacote recupera a busca de quem estava desligado.
