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

**Mantido de propósito:** `update-notifier-download.timer` (baixa dados de pacotes que falharam na instalação, só de pacotes que o usuário instalou; não envia dados sobre ele) e o `fwupd` (metadados do LVFS, necessário para firmware). Os dois ficam ligados e o hook `0220-atualizacoes` confere que não estão mascarados (`docs/atualizacoes.md`; o `fwupd-refresh.timer` roda uma vez por dia e só na tomada). Decisão do dono se quiser mascarar também.

**Pacote novo na ISO:** nenhum. O hook só escreve arquivos de configuração e links; o tamanho da imagem não muda (limite de 3,5 GiB, base de 2293 pacotes) e nenhuma porta de rede é aberta (nenhuma unidade nova; as de rede são mascaradas).

## Página Privacidade: leitor de estado ([R23-1], parte 2a da #142)

A página `privacy` (grupo **Privacidade e segurança**) tem backend C++ pelo contrato oficial de página com backend (ADR 0006, adendo CF33, PR #192): `"backend": "privacy"` no catálogo, `Catalog::knownBackends()`, `PageBackends::create` e `property var backend` na página. O `PrivacyBackend` (`settings/src/privacybackend.*`, só Qt Core: sem rede, e o teste confere que o Qt Network não é carregado) nasce ao abrir a página e morre ao sair dela. A página relê o estado ao voltar para a janela.

### Lista de coletores por C++ (sem `QML_XHR_ALLOW_FILE_READ`)

O backend lê `settings/data/coletores.json` do recurso do módulo QML do app (`:/qt/qml/Danos/Settings/data/coletores.json`) e entrega à página a lista pronta (`collectors`: id, nome e texto no idioma do usuário, padrão da imagem, `needsAdmin` e estado). A página não tem mais `XMLHttpRequest`, e o `main()` **não liga mais `QML_XHR_ALLOW_FILE_READ`** (pendência da R21-2 resolvida). O teste `privacy` confere as duas coisas lendo o código. A lista é validada de novo na carga (cada comando é lista de argumentos, `argv[0]` é só um nome de programa, sem quebra de linha); lista inválida deixa a página indisponível com o motivo.

### Como o estado de cada coletor é lido

Quatro estados: `on` (ligado), `off` (desligado), `absent` (pacote não instalado) e `unknown`. **Falha de leitura é sempre `unknown`, nunca `off`.**

| Leitura (`read` do coletores.json) | O que o backend faz | Resultado |
|---|---|---|
| `argv` | executa o programa direto (`QProcess`, sem shell), com `LC_ALL=C`, entrada nula e limite de 5 s; só a primeira linha da **saída** conta (o `systemctl is-enabled` sai com código diferente de zero para "disabled") | a linha em `on` → ligado; em `off` → desligado; programa que não existe, tempo esgotado, morto por sinal ou saída fora das duas listas → `unknown`, **a menos que** o pacote não esteja instalado (`absent`) |
| `file` + `key` (+ `separator` `=` ou `:`, `fallbackFile`) | lê o arquivo como texto; o último valor da chave vale, sem aspas e sem comentário no fim da linha | valor em `on` → ligado; em `off` → desligado; outro valor → `unknown`; arquivo que existe e não abre → `unknown` |
| `file` sem a chave, ou sem nenhum dos arquivos | pacote não instalado (conforme o dpkg) → `absent`; dpkg ilegível → `unknown`; pacote instalado → vale o `missing` do coletores.json (`on` ou `off`) | |

"Pacote não instalado" vem de `/var/lib/dpkg/status`, lido como texto (sem processo): só `Status: ... ok installed` conta como instalado, e uma linha `Package:` dentro de uma descrição (começa com espaço) não conta.

### O que ainda falta (parte 2b da #142: "Desligar tudo")

O botão **Desligar tudo** segue desabilitado, com a página dizendo isso. A decisão do dono (ação de administrador separada, `polkit`, com aviso antes e senha; auxiliar privilegiado que só desliga os coletores listados, sem argumentos livres; ação própria `org.danos.settings.privacy.disable-collectors` com `auth_admin_keep`; resultado por coletor) é o PR seguinte ([R24-1], depende deste). O backend já valida o `disable.argv` de cada coletor na carga, mas **não executa nenhum**.

### Limites conhecidos da leitura

- `apt-news`: a leitura sem administrador é pelo `/etc/ubuntu-advantage/uaclient.conf`; ela não afirma "desligado" sem ver o valor, e se o arquivo não tem a chave a página mostra "ligado" (o `missing` do coletor), mesmo que o `pro config set apt_news=false` do usuário valha em `/var/lib/ubuntu-advantage/private/user-config.json` (só root lê). O auxiliar do PR seguinte lê com administrador.
- Textos e ícones continuam provisórios (decisão do dono).

### Testes no CI

`tst_privacybackend` (coletores falsos: scripts no `PATH`, arquivos temporários e `dpkg/status` de mentira; cobre cada tipo de leitura, falha de leitura, tempo esgotado, argumento hostil sem shell, lista inválida, idioma e que nenhuma biblioteca de rede nem shell entra) e `tst_privacy` (janela real offscreen: estado lido, "Unknown" nunca "Off", botão desabilitado, página indisponível sem a lista, sem `XMLHttpRequest`, `main()` sem `QML_XHR_ALLOW_FILE_READ`, busca em pt-BR e en-US). Nenhum teste usa rede.

## Decisão já tomada

**Pergunta 9** (esconder ou mostrar as páginas de coleta do KDE): o dono decidiu **mostrar** com o estado desligado. A página `feedback` (módulo real) aparece; o whoopsie não tem módulo que carregue e fica só na lista.

## Decisões do dono

Respondidas em 2026-12-20:

1. **`apport` desligado:** sim, mesmo que isso pare a coleta **local** de falhas (`/var/crash`). O hook mantém `enabled=0`.
2. **`update-notifier-download.timer` e `fwupd`:** seguem ligados (ver acima).
3. **"Desligar tudo" com administrador:** uma **ação separada de administrador (`polkit`), com aviso e senha**. Fica para o PR seguinte ([R24-1], depende do [R23-1]); a leitura do estado entrou no [R23-1] e o botão segue desabilitado.
4. **Texto, nome do grupo e ícones** (`preferences-security`, `preferences-desktop-feedback`): seguem **provisórios**; a página não usa ícone nem cor de estado.
5. **Caminho do `coletores.json`:** fica em `settings/data/` (ao lado do `catalog.json` e do `synonyms.json`), em vez de `settings/pages/privacidade/` (decisão do coordenador).
## Roteiro de teste em Plasma real (worker de VM e dono)

1. Instalar a ISO numa VM, abrir **Configurações → Privacidade e segurança → Privacidade**: devem aparecer os 8 coletores, "Padrão desta imagem" e "Estado agora" **lido de verdade** (esperado na imagem: `KUserFeedback`, `apport`, `whoopsie`, `motd-news`, `apt-news` e `release-check` em "Desligado"; `popularity-contest` e `ubuntu-report` em "Não instalado"). Se algum aparecer "Desconhecido", anotar qual (o `apt-news` é o caso conhecido, acima). "Desligar tudo" desabilitado.
2. Ligar um coletor de propósito (por exemplo `sudo systemctl unmask update-notifier-motd.timer && sudo systemctl enable update-notifier-motd.timer`), voltar à janela (a página lê de novo ao ganhar foco) e conferir "Ligado"; desligar de novo e conferir "Desligado".
3. Abrir **Feedback de uso**: a coleta aparece desligada ("nenhum") e a página não grava nada ao abrir (`~/.config/PlasmaUserFeedback` não existe).
4. Conferir a imagem (testador, fora da regra de RF26): `systemctl is-enabled whoopsie.path update-notifier-motd.timer` → `masked`; `grep enabled /etc/default/apport` → `enabled=0`; `grep -A1 ua_config /etc/ubuntu-advantage/uaclient.conf` → `apt_news: false`; `ls /etc/xdg/PlasmaUserFeedback`.
5. Tráfego (critério da #142, 60 s com a página aberta): `ss -tupn state established` e `ss -tupn` a cada 5 s por 60 s; nenhuma conexão de saída com o PID do `danos-settings` (`pgrep -x danos-settings`).
6. O que o hook não cobre e a #62 confirma: captura de 30 minutos ocioso com `tcpdump` (destinos DNS e IP).
