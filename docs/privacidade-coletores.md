# Coletores de dados: padrão da ISO, hook e página Privacidade (CF18, #142)

Requisitos: RF18, RNF06 (sem telemetria), RF26. Este documento registra **o que foi verificado**, o que a ISO faz com cada coletor e o que a página Privacidade já mostra. A auditoria de tráfego e a decisão sobre remover pacotes são da #62 (`docs/privacidade.md`, quando existir).

## Como foi verificado

Fontes (consultadas em 2026-12-20, `resolute` = Ubuntu 26.04):

- **Pacotes da imagem:** o manifesto da base, `kubuntu-26.04.1-desktop-amd64.manifest` (2293 pacotes), em `cdimage.ubuntu.com/kubuntu/releases/26.04/release/`. É a lista do que a ISO do Kubuntu instala.
- **Padrões de cada pacote:** os `.deb` do `archive.ubuntu.com/ubuntu/pool/` abertos e lidos (`/etc/default/apport`, unidades do systemd, `postinst`, `uaclient/config.py`).
- **Padrão do KDE:** `kcms/feedback/feedbacksettings.kcfg` no ramo `Plasma/6.6` do `plasma-workspace`.
- **No contêiner do CI** (Ubuntu 26.04, os mesmos pacotes): `scripts/build-settings.sh` lista os `kcm_*.so` de coleta em `.build/settings/kcms-coleta.txt`, exige o `kcm_feedback.so` na pasta dos módulos QML e reprova se aparecer um `kcm_whoopsie.so`. O teste `systemhost` abre o `kcm_feedback` real pelo `ModuleHost`.

**Confirmado na build real do CI (ISO de 3,27 GiB, a mesma de antes):** o hook rodou no chroot e imprimiu `user-feedback`, `apport`, `whoopsie`, `motd-news`, `apt-news` e `release-check` desligados, `popularity-contest` e `ubuntu-report` ausentes, "nenhum coletor ligado".

Nada disto foi medido em Plasma real nem em VM: a leitura do estado vivo e o tráfego de rede (critério de aceite da #142) ficam no roteiro do fim deste documento.

## Módulos de coleta do KDE (a pergunta 9 e o contêiner)

| Módulo | Pacote | Tipo | Está na ISO | O que a página faz |
|---|---|---|---|---|
| `kcm_feedback` (KUserFeedback) | `plasma-workspace` | **QML** (`KQuickManagedConfigModule`), em `qt6/plugins/plasma/kcms/systemsettings/`, categoria `security-privacy` | sim | Página **Feedback de uso** (`feedback`), hospedada pelo `ModuleHost`. Decisão do dono: mostrar o estado desligado, não esconder. |
| `kcm_whoopsie` | `kde-config-whoopsie` 15.10ubuntu6 | **Qt 5**/KF5 (`usr/lib/x86_64-linux-gnu/qt5/plugins/kcm_whoopsie.so`, `kservices5/`) | **não** | Não carrega no Plasma 6 (o `KQuickConfigModuleLoader` não vê pasta Qt 5). **Sem página**: o whoopsie aparece só na lista da página Privacidade. |
| `kcm_notificationhelper` | `kubuntu-notification-helper` | QtWidgets (`systemsettings_qwidgets/`) | **não** | Sem página (ADR 0006: QtWidgets vira página própria em issue separada, se o pacote entrar um dia). |

## O que a ISO traz e como nasce (hook `0170-coletores-desligados`)

O hook `iso/config/hooks/normal/0170-coletores-desligados.hook.chroot` **desliga** o que vem ligado e depois **confere**; se algum coletor continuar ligado, a build reprova (exit 1). `tests/iso/coletores.bats` roda o hook sobre um rootfs de mentira (padrão de fábrica, cada coletor ligado, cada coletor ausente, idempotência, `verificar` sem mudar nada). Os ids são os de `settings/data/coletores.json`, na mesma ordem (o teste compara).

| Id | Coletor | Padrão do pacote | Na ISO base | O que o hook faz | Estado final |
|---|---|---|---|---|---|
| `user-feedback` | KUserFeedback (`plasma-workspace`) | `FeedbackLevel = NoTelemetry` (0): desligado | sim | grava `/etc/xdg/PlasmaUserFeedback` com `FeedbackLevel=0` e zera o do `/etc/skel` se existir | desligado |
| `apport` | relatórios de falha (`apport` 2.34.1) | `/etc/default/apport`: `enabled=1` (**ligado**) | sim | `enabled=0` | desligado |
| `whoopsie` | envio ao Error Tracker (`whoopsie` 0.2.82) | `whoopsie.path` habilitada pelo `postinst`; envia o que cair em `/var/crash` para `daisy.ubuntu.com` (**ligado**). Não há arquivo de configuração: o `postinst` apaga `/etc/whoopsie` ("neither report_crashes nor report_metrics is used") | sim | mascara `whoopsie.path` e `whoopsie.service` (`/etc/systemd/system/<unidade>` → `/dev/null`) | desligado |
| `popularity-contest` | estatística de pacotes | `PARTICIPATE="no"` | **não** | só age se o pacote aparecer: força `PARTICIPATE="no"` em `/etc/popularity-contest.conf` | ausente |
| `ubuntu-report` | relatório de hardware | duas unidades de usuário (`ubuntu-report.path`, autostart `send upgrade`); só envia depois que o usuário consente | **não** | só age se o pacote aparecer: mascara a unidade de usuário e esconde o autostart no `/etc/skel` | ausente |
| `motd-news` | notícias do `motd.ubuntu.com` | o `motd-news.timer` vem no `base-files`, mas o script sai se `ENABLED` não for 1; `/etc/default/motd-news` traz `ENABLED=1` | **sim** (o manifesto não lista o `motd-news-config`, mas o arquivo existe na imagem: a build do CI mostrou `motd-news desligado`, isto é, o hook achou o arquivo e o desligou) | `ENABLED=0` | desligado |
| `apt-news` | notícias do Ubuntu Pro no `apt update` (`ubuntu-pro-client`) | `UAConfig.apt_news` devolve **True** sem valor; no máximo uma busca por dia | sim | grava `ua_config:` / `apt_news: false` em `/etc/ubuntu-advantage/uaclient.conf` (o cliente aplica o `ua_config` por cima do `user-config.json`, `uaclient/config.py`) | desligado |
| `release-check` | verificação de nova versão (`update-notifier-common`) | `update-notifier-motd.timer` semanal, consulta o servidor de versões da Canonical | sim | mascara `update-notifier-motd.timer` e `.service` | desligado |

**Mantido de propósito:** `update-notifier-download.timer` (baixa dados de pacotes que falharam na instalação, só de pacotes que o usuário instalou; não envia dados sobre ele) e o `fwupd` (metadados do LVFS, necessário para firmware). Decisão do dono se quiser mascarar também.

**Pacote novo na ISO:** nenhum. O hook só escreve arquivos de configuração e links; o tamanho da imagem não muda (limite de 3,5 GiB, base de 2293 pacotes) e nenhuma porta de rede é aberta (nenhuma unidade nova; as de rede são mascaradas).

## Página Privacidade (esta entrega) e o que falta

A página `privacy` (grupo **Privacidade e segurança**) é só QML (`settings/ui/pages/PrivacyPage.qml`), sem backend próprio: o contrato oficial de página com backend C++ é o do PR #192 (ainda aberto) e esta entrega não cria outro mecanismo.

- **Já faz:** lista cada coletor de `settings/data/coletores.json` (nome pt-BR e en-US, o que envia, o padrão desta imagem, se desligar exige administrador) e abre sem rede (a lista é um recurso do app; o teste `privacy` proíbe link, `openUrlExternally` e qualquer URL na página).
- **Estado agora = "Desconhecido" para todos.** Ler o estado vivo precisa executar comandos e ler `/etc` (processo), o que é backend. Pela regra da issue ("falha de leitura aparece como desconhecido, nunca como desligado"), o que não foi lido nunca aparece como desligado. O **padrão desta imagem** (desligado ou ausente) aparece à parte, e vem da conferência do hook na build.
- **"Desligar tudo"** fica desabilitado, com o motivo escrito na página, até haver leitura do estado.
- **Depois do #192 (próximo PR):** um backend lê o estado de cada coletor com os `read` do `coletores.json` (quatro estados: ligado, desligado, ausente por `package` e desconhecido para qualquer falha ou valor fora de `on` e `off`) e executa os `disable`. Os coletores `needsAdmin: true` (apport, whoopsie, popularity-contest, motd-news, apt-news, release-check) precisam de `polkit`; a issue manda a ação separada e com aviso, **decisão do dono antes de implementar** (ver pendências).
- **Limite conhecido da leitura:** `apt_news` pode estar em `/var/lib/ubuntu-advantage/private/user-config.json` (só root lê); a leitura pelo `uaclient.conf` nunca afirma "desligado" sem ver o valor, mas pode dizer "ligado" quando o `pro config set apt_news=false` do usuário valer. Por isso o `disable` do `apt-news` é `pro config set apt_news=false` e a leitura final deve vir de um auxiliar com administrador.

`coletores.json` (esquema validado por `scripts/check-coletores.sh` e `tests/settings/coletores.bats`): `id`, `name` e `sends` (pt-BR e en-US), `package`, `page` (opcional), `isoDefault` (`off` ou `absent`), `needsAdmin`, `read` (`argv` **ou** `file`+`key`, com `on`, `off` e `missing`) e `disable.argv`. **Nenhuma entrada usa shell:** o esquema só aceita como programa `kreadconfig6`, `kwriteconfig6`, `sed`, `systemctl`, `ubuntu-report` e `pro` (lista fechada: interpretador, `curl` e afins reprovam, e incluir um programa exige mexer no validador), recusa texto no lugar de lista, shell e lançador, caminho ou metacaractere no nome do programa, quebra de linha e endereço de rede, e aceita o `sed` só no formato `-i -e s/padrão/troca/ caminho` (sem flags que executam comando ou gravam em outro arquivo). O teste confere cada recusa.

## Pendência técnica: `QML_XHR_ALLOW_FILE_READ` no `main()`

A página lê o `coletores.json` por `XMLHttpRequest` e o Qt trata `qrc:` como arquivo local, que o XHR nega por padrão; por isso o `main()` liga `QML_XHR_ALLOW_FILE_READ=1` (só se o usuário não tiver definido a variável). **Alcance real:** vale para todo QML do processo (as páginas do app e os KCMs hospedados) e os processos filhos a herdam. Não muda nada na rede (o XHR de rede já era permitido); o que muda é que qualquer página futura com XHR poderia ler arquivo local. Hoje nenhuma outra página usa XHR, e a Licenças (#198) evitou a variável pelo mesmo motivo.

**Alternativa mais estreita:** entregar a lista por C++ com o carregador que o app já tem para recursos (`Catalog::fromFile` e a leitura do `synonyms.json` no `main()`, ambos de `:/danos/settings/`), sem variável de ambiente. Isso exige uma propriedade ou página com backend, que é o contrato do PR #192 (ainda não mesclado). Esta entrega não cria esse mecanismo. **Pendente para o PR do backend da Privacidade:** ler o `coletores.json` por C++, trocar o `loadCollectors()` por essa fonte e remover a variável do `main()` (o teste `instance` já cobre a página abrindo do recurso).

## Decisão já tomada

**Pergunta 9** (esconder ou mostrar as páginas de coleta do KDE): o dono decidiu **mostrar** com o estado desligado. A página `feedback` (módulo real) aparece; o whoopsie não tem módulo que carregue e fica só na lista.

## Pendências do dono

1. **`apport` desligado** também desliga a coleta **local** de falhas (`/var/crash`). A alternativa é manter o apport ligado e só o whoopsie mascarado; recomendado: desligar tudo, porque o apport é o que alimenta o envio (RNF06).
2. **`update-notifier-download.timer` e `fwupd`** seguem ligados (acima).
3. **Ações que exigem administrador** na primeira versão do "Desligar tudo": uma ação separada, com aviso e `polkit`, ou só orientar. Decidir antes do próximo PR.
4. **Texto, ícones e cores de estado:** a página não usa ícone nem cor de estado (usa só componentes padrão do Kirigami e texto). O texto do aviso de privacidade e o nome do grupo ("Privacidade e segurança") e dos ícones (`preferences-security`, `preferences-desktop-feedback`, do Breeze) são **provisórios**.
5. **Caminho do `coletores.json`:** a issue diz `settings/pages/privacidade/coletores.json` (provisório); ficou em `settings/data/coletores.json`, ao lado do `catalog.json` e do `synonyms.json`, que é a estrutura da #149.

## Roteiro de teste em Plasma real (worker de VM e dono)

1. Instalar a ISO numa VM, abrir **Configurações → Privacidade e segurança → Privacidade**: devem aparecer os 8 coletores, "Padrão desta imagem" e "Estado agora: Desconhecido"; "Desligar tudo" desabilitado.
2. Abrir **Feedback de uso**: a coleta aparece desligada ("nenhum") e a página não grava nada ao abrir (`~/.config/PlasmaUserFeedback` não existe).
3. Conferir a imagem (testador, fora da regra de RF26): `systemctl is-enabled whoopsie.path update-notifier-motd.timer` → `masked`; `grep enabled /etc/default/apport` → `enabled=0`; `grep -A1 ua_config /etc/ubuntu-advantage/uaclient.conf` → `apt_news: false`; `ls /etc/xdg/PlasmaUserFeedback`.
4. Tráfego (critério da #142, 60 s com a página aberta): `ss -tupn state established` e `ss -tupn` a cada 5 s por 60 s; nenhuma conexão de saída com o PID do `danos-settings` (`pgrep -x danos-settings`).
5. O que o hook não cobre e a #62 confirma: captura de 30 minutos ocioso com `tcpdump` (destinos DNS e IP).
