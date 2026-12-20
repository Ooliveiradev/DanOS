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

## Página Privacidade: leitor de estado e "Desligar tudo" ([R23-1], fecha a parte 2 da #142)

A página `privacy` (grupo **Privacidade e segurança**) tem backend C++ pelo contrato oficial de página com backend (ADR 0006, adendo CF33, PR #192): `"backend": "privacy"` no catálogo, `Catalog::knownBackends()`, `PageBackends::create` e `property var backend` na página. O `PrivacyBackend` (`settings/src/privacybackend.*`, só Qt Core: sem rede, e o teste confere que o Qt Network não é carregado) nasce ao abrir a página e morre ao sair dela.

### Lista de coletores por C++ (sem `QML_XHR_ALLOW_FILE_READ`)

O backend lê `settings/data/coletores.json` do recurso do módulo QML do app (`:/qt/qml/Danos/Settings/data/coletores.json`) e entrega à página a lista pronta (`collectors`: id, nome e texto no idioma do usuário, padrão da imagem, `needsAdmin`, estado e resultado). A página não tem mais `XMLHttpRequest`, e o `main()` **não liga mais `QML_XHR_ALLOW_FILE_READ`** (pendência da R21-2 resolvida). O teste `privacy` confere as duas coisas lendo o código. A lista é validada de novo na carga (cada comando é lista de argumentos, `argv[0]` é só um nome de programa, sem quebra de linha); lista inválida deixa a página indisponível com o motivo.

### Como o estado de cada coletor é lido

Quatro estados: `on` (ligado), `off` (desligado), `absent` (pacote não instalado) e `unknown`. **Falha de leitura é sempre `unknown`, nunca `off`.**

| Leitura (`read` do coletores.json) | O que o backend faz | Resultado |
|---|---|---|
| `argv` | executa o programa direto (`QProcess`, sem shell), com `LC_ALL=C`, entrada nula e limite de 5 s; só a primeira linha da **saída** conta (o `systemctl is-enabled` sai com código diferente de zero para "disabled") | a linha em `on` → ligado; em `off` → desligado; programa que não existe, tempo esgotado, morto por sinal ou saída fora das duas listas → `unknown`, **a menos que** o pacote não esteja instalado (`absent`) |
| `file` + `key` (+ `separator` `=` ou `:`, `fallbackFile`) | lê o arquivo como texto; o último valor da chave vale, sem aspas e sem comentário no fim da linha | valor em `on` → ligado; em `off` → desligado; outro valor → `unknown`; arquivo que existe e não abre → `unknown` |
| `file` sem a chave, ou sem nenhum dos arquivos | pacote não instalado (conforme o dpkg) → `absent`; dpkg ilegível → `unknown`; pacote instalado → vale o `missing` do coletores.json (`on` ou `off`) | |

"Pacote não instalado" vem de `/var/lib/dpkg/status`, lido como texto (sem processo): só `Status: ... ok installed` conta como instalado, e uma linha `Package:` dentro de uma descrição (começa com espaço) não conta. Estados `unknown` e `on` entram no "Desligar tudo"; `off` e `absent`, não.

### "Desligar tudo" (decisão do dono: ação de administrador separada)

1. O botão só abre um **aviso**: o que será desligado, que desligar o `apport` também para a coleta **local** de falhas, que nada vai pela rede e **quais coletores exigem administrador**, com a frase de que uma janela separada vai pedir a senha.
2. Cancelar fecha o aviso e não roda nada (nem o `pkexec`).
3. Confirmar: os coletores **sem administrador** (`needsAdmin: false`: KUserFeedback e `ubuntu-report`) são desligados aqui, com a conta do usuário, pelo `disable.argv` do coletores.json (lista de argumentos, sem shell, 15 s de limite).
4. Os que exigem administrador vão por **uma única** ação polkit `org.danos.settings.privacy.disable-collectors` (**`auth_admin_keep`** só em `allow_active`; `allow_any` e `allow_inactive` são `no`): o backend executa `/usr/bin/pkexec <auxiliar>`, **com um só argumento, o caminho do auxiliar**. Se nenhum coletor de administrador está ligado ou desconhecido, o `pkexec` nem é chamado (não pede senha à toa).
5. O backend lê o estado de novo e mostra, **por coletor**, o resultado: `Desligado agora`, `Já estava desligado`, `Não instalado`, `Não foi possível desligar`, `Não alterado: a permissão de administrador não foi dada` ou `O comando rodou, mas não foi possível confirmar que o estado é desligado` (o auxiliar disse "ok" e a leitura seguinte não mostrou "desligado": a página nunca afirma "desligado" sem ter lido isso).
6. Resultado geral (`outcome`): `done`, `denied` (o `pkexec` saiu com 126 ou 127: senha recusada, janela fechada ou sem agente do polkit na sessão), `helperMissing` (sem `pkexec` ou sem auxiliar instalado) ou `failed`. Em `denied` e `helperMissing` os coletores de usuário já foram desligados e os de administrador ficam como estavam (a página diz isso e dá para tentar de novo).

Se a pessoa trocar de página no meio, o `pkexec` não é morto (não é filho do backend): o auxiliar termina o que começou.

### O auxiliar privilegiado (`danos-privacy-disable`): fronteira de privilégio

Instalado em `/usr/libexec/danos-settings/danos-privacy-disable` (root, 755). Roda como root pelo `pkexec`, só depois da ação polkit. O processo do usuário é tratado como hostil:

- **Nenhum argumento, nenhuma variável de ambiente, nenhuma entrada padrão.** Com qualquer argumento sai com 2 sem ler nada. Só roda como root.
- **A lista de coletores não vem do usuário:** é a cópia instalada `/usr/share/danos-settings/coletores.json`. O auxiliar confere que o arquivo é comum (não link simbólico), é de root e ninguém mais grava, e que a pasta também.
- **Cada comando é validado de novo, com formato fechado por programa** (e conferido outra vez logo antes de rodar): `sed -i -e s/^CHAVE=.*/CHAVE=valor/ <arquivo em /etc>` (mesma chave nos dois lados, sem flag, sem `..`), `systemctl mask <unidade>.path|.service|.timer` (até 4 unidades) e `pro config set apt_news=false`. Qualquer outra coisa recusa a lista **inteira** (falha fechada: nada roda, saída 2). Só os coletores `needsAdmin: true` são tratados.
- **Programa em pasta fixa** (`/usr/sbin`, `/usr/bin`, `/sbin`, `/bin`), nunca no `PATH` de quem chamou; `fork` e `execve` direto, **sem shell**, ambiente próprio (`PATH`, `LC_ALL=C`, `HOME=/root`), saída descartada e 30 s de limite por comando. O `sed -i` só age em arquivo comum de root (nunca link simbólico).
- **Pacote ausente sem arquivo de configuração:** não faz nada e relata `absent` (não mascara unidade de pacote que não existe).
- **Saída:** uma linha `<id>=<ok|absent|failed>` por coletor. O processo do usuário só aceita ids que ele mesmo conhece.

A decisão do mecanismo (não é decisão de design): o `pkexec` com a ação `org.danos.settings.privacy.disable-collectors` e o anotador `org.freedesktop.policykit.exec.path` apontando para o auxiliar. Conferido nas outras páginas que pedem administrador (Contas, #196, e Hora e idioma, #193): nenhuma tem mecanismo de privilégio **do app**. Contas hospeda `kcm_users` e `kcm_sddm` e a Hora e idioma hospeda `kcm_regionandlang` (o `kcm_clock` está indisponível, sem página própria de `timedate1` ainda); quem pede a senha é o helper do KAuth que vem **dentro dos pacotes do KDE**, não código do DanOS. Então hoje o app não tem helper de privilégio algum e este é o primeiro: não há dois mecanismos. **Por que não KAuth:** um helper próprio em KAuth exigiria `KF6AuthCore` no backend (que é só Qt Core de propósito, RNF06, e testado para isso), um serviço D-Bus de sistema ativado pelo barramento (arquivo `.service`, política do `dbus` e ação `.actions`) e um segundo arquivo de política, tudo para uma ação sem argumentos que roda um comando por coletor. O `pkexec` com a ação polkit própria dá a mesma janela de senha, o mesmo `auth_admin_keep`, e deixa o auxiliar como um executável pequeno e testável sem barramento. Se o dono preferir KAuth, a troca fica dentro do `PrivacyBackend::startHelper()` e do auxiliar.

### Arquivos instalados pelo `.deb` (pacote `danos-settings`)

| Arquivo | Para quê |
|---|---|
| `/usr/libexec/danos-settings/danos-privacy-disable` | auxiliar privilegiado |
| `/usr/share/danos-settings/coletores.json` | a lista que **só o auxiliar** lê (cópia de `settings/data/coletores.json`) |
| `/usr/share/polkit-1/actions/org.danos.settings.privacy.disable-collectors.policy` | a ação (`auth_admin_keep`, texto em en-US e pt-BR provisório) |

`pkexec` (pacote `pkexec`) é só recomendado: sem ele a leitura do estado funciona e o "Desligar tudo" avisa que falta o auxiliar de administrador.

### Limites conhecidos

- `apt-news`: o `pro config set apt_news=false` grava em `/var/lib/ubuntu-advantage/private/user-config.json` (só root lê). A leitura sem administrador é pelo `uaclient.conf`: ela não afirma "desligado" sem ver o valor, e se o `uaclient.conf` não tem a chave a página mostra "ligado" (o `missing` do coletor) mesmo depois do comando. Nesse caso o resultado é "não foi possível confirmar", nunca "desligado".
- `systemctl mask` não para uma unidade que já está rodando (igual ao hook da ISO): vale daqui para frente.
- O auxiliar não usa trava de execução: rodar duas vezes junto é inofensivo (os comandos são idempotentes).
- O `pkexec` precisa de um agente do polkit na sessão (o Plasma traz o `polkit-kde-agent`). Sem agente a pessoa vê "permissão não dada".
- Textos e ícones continuam provisórios (decisão do dono).

### Testes no CI

`tst_privacybackend` (coletores falsos: scripts no `PATH`, arquivos temporários, `dpkg/status` de mentira e `pkexec` de mentira; cobre cada tipo de leitura, falha de leitura, argumento hostil sem shell, "Desligar tudo" com e sem permissão, auxiliar ausente, resultado por coletor), `tst_privacyhelper` (executor falso: formatos permitidos e recusados, lista fora do esquema, arquivo gravável por outros, pacote ausente, `sed` e link simbólico, argumento, saída e código de saída, executor real com ambiente limpo e tempo limite, binário recusa argumento, ação polkit com `auth_admin_keep` e o mesmo caminho do backend), `tst_privacy` (janela real offscreen: estados lidos, "Unknown" nunca "Off", aviso antes, resultado por coletor, busca em pt-BR e en-US) e, no contêiner limpo depois de instalar o `.deb`, o auxiliar real (root) recusa argumento e, sem argumento, trata os seis coletores de administrador. Nenhum teste usa rede nem roda comando de administrador no sistema de quem testa.

## Decisão já tomada

**Pergunta 9** (esconder ou mostrar as páginas de coleta do KDE): o dono decidiu **mostrar** com o estado desligado. A página `feedback` (módulo real) aparece; o whoopsie não tem módulo que carregue e fica só na lista.

## Decisões do dono

Respondidas em 2026-12-20:

1. **`apport` desligado:** sim, mesmo que isso pare a coleta **local** de falhas (`/var/crash`). O hook mantém `enabled=0`.
2. **`update-notifier-download.timer` e `fwupd`:** seguem ligados (ver acima).
3. **"Desligar tudo" com administrador:** uma **ação separada de administrador (`polkit`), com aviso e senha**. **Implementada no [R23-1]** (`org.danos.settings.privacy.disable-collectors`, `auth_admin_keep`; ver acima).
4. **Texto, nome do grupo e ícones** (`preferences-security`, `preferences-desktop-feedback`): seguem **provisórios**; a página não usa ícone nem cor de estado.
5. **Caminho do `coletores.json`:** fica em `settings/data/` (ao lado do `catalog.json` e do `synonyms.json`), em vez de `settings/pages/privacidade/` (decisão do coordenador).
## Roteiro de teste em Plasma real (worker de VM e dono)

1. Instalar a ISO numa VM, abrir **Configurações → Privacidade e segurança → Privacidade**: devem aparecer os 8 coletores, "Padrão desta imagem" e "Estado agora" **lido de verdade** (na imagem: `apport`, `whoopsie`, `motd-news`, `apt-news` e `release-check` em "Desligado"; `popularity-contest` e `ubuntu-report` em "Não instalado"; `KUserFeedback` em "Desligado"). Se algum aparecer "Desconhecido", anotar qual (é o limite do `apt-news`, abaixo).
2. Ligar um coletor de propósito (por exemplo `sudo systemctl unmask update-notifier-motd.timer && sudo systemctl enable update-notifier-motd.timer`, e `sudo sed -i s/^enabled=.*/enabled=1/ /etc/default/apport`), voltar à janela (a página lê de novo ao ganhar foco) e conferir "Ligado".
3. **Desligar tudo:** o botão abre o aviso com os nomes dos coletores que pedem administrador. Cancelar: nada muda e nenhuma janela de senha aparece. Confirmar: o Plasma pede a senha de administrador (texto da ação em pt-BR); com a senha certa, cada coletor mostra o resultado e o estado volta "Desligado". Conferir fora do app: `systemctl is-enabled update-notifier-motd.timer` → `masked`; `grep enabled /etc/default/apport` → `enabled=0`.
4. **Senha errada ou janela fechada:** a mensagem diz que a permissão de administrador não foi dada, os coletores de usuário (KUserFeedback) já estão desligados e os de administrador ficam como estavam; o botão continua disponível.
5. **Segunda vez com tudo desligado:** o botão fica desabilitado ("Nada para desligar") e nenhuma senha é pedida.
6. Segurança do auxiliar (como usuário comum): `/usr/libexec/danos-settings/danos-privacy-disable` sem `pkexec` sai com 2; `pkexec /usr/libexec/danos-settings/danos-privacy-disable x` recusa o argumento (sai com 2, depois da senha); `polkit` mostra a ação `org.danos.settings.privacy.disable-collectors` com `pkaction --action-id org.danos.settings.privacy.disable-collectors --verbose` (`implicit active: auth_admin_keep`).
7. Tráfego (critério da #142, 60 s com a página aberta, **e** durante um "Desligar tudo"): `ss -tupn state established` e `ss -tupn` a cada 5 s por 60 s; nenhuma conexão de saída com o PID do `danos-settings` (`pgrep -x danos-settings`) nem do auxiliar.
8. O que o hook não cobre e a #62 confirma: captura de 30 minutos ocioso com `tcpdump` (destinos DNS e IP).
