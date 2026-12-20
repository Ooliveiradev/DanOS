# ADR 0006: Como o app de Configurações hospeda as páginas (KCMUtils ou QML extraído)

- **Status:** Aceito (2026-12-18, decisão do DanOSeiro, com teste em Plasma real pendente do dono)
- **Data:** 2026-12-18
- **Issue:** #148 (CF21, spike). Bloqueia #149 (CF22, shell) e #151 (CF24, Aparência no app).
- **Complementa:** o [ADR 0005](0005-app-proprio-de-configuracoes.md), seção "Como a Aparência entra no app" e linha "Páginas dos KCMs do KDE".
- **Requisitos:** RF26 (base), RF13, RNF01, RNF05.
- **Decisão:** **alternativa L** (recomendada pelo spike, aceita pelo DanOSeiro em 2026-12-18). O shell carrega o `kcm_danos_appearance` e os KCMs QML do KDE por `KQuickConfigModuleLoader::loadModule` (API pública do KCMUtils). A alternativa X (extrair o QML para um módulo comum) não é necessária agora.

## Contexto
O ADR 0005 manda reaproveitar o KCM de Aparência (`kcm/appearance`, PR #128) como página do app próprio, sem duplicar o QML, e permite hospedar KCMs QML do KDE. Faltava saber se um KCM carrega dentro de um app Kirigami que não é o `systemsettings`, quanto custa em memória e tempo, e como ficam os botões Aplicar, Restaurar e Padrões. O spike responde com um protótipo em `settings/` medido no CI.

## O que foi feito
- **Protótipo** (`settings/`): janela `Kirigami.ApplicationWindow` com barra lateral de 3 itens (Aparência, um KCM de teste e um módulo extra) e a página do módulo escolhido. `ModuleHost` (`settings/src/modulehost.*`) carrega o módulo com `KQuickConfigModuleLoader::loadModule`, usando o **mesmo** `QQmlEngine` do app, empilha o `mainUi()` no `pageStack` e desenha Aplicar, Restaurar e Padrões quando o módulo os pede (`buttons()`), chamando `save()`, `load()` e `defaults()` como o `systemsettings` faz. Nome do app em um só lugar: `DANOS_SETTINGS_APP_NAME` em `settings/CMakeLists.txt` (provisório "Configuracoes do DanOS").
- **KCM de teste** (`settings/probe-kcm/` no spike; hoje `settings/tests/probe-kcm/`, só dos testes): tem Aplicar e Padrões de verdade, porque a Aparência não usa nenhum dos dois (muda na hora e oferece Desfazer).
- **Medição:** `scripts/build-settings-spike.sh` roda `settings/spike/run-spike.sh` no contêiner `ubuntu:26.04` fixado pelo mesmo digest de `scripts/build-kcm.sh`, com `QT_QPA_PLATFORM=offscreen`, `QT_QUICK_BACKEND=software`, sessão D-Bus própria (`dbus-run-session`) e o dublê `kcm/appearance/tests/fake-danos-appearance` no lugar do CLI. Cada módulo roda em um processo próprio. Workflow `settings-spike`; resultado no resumo do job e no artefato `settings-spike-resultados`.
- **Fonte da API:** `kquickconfigmoduleloader.h` e `kquickconfigmodule.h` em `invent.kde.org/frameworks/kcmutils` (ramo `master`, consultado em 2026-12-18): `KQuickConfigModuleLoader::loadModule(metaData, parent, args, engine)` é exportada (`KCMUTILSQUICK_EXPORT`), documentada e existe desde o KF 6.0. O protótipo compila contra os cabeçalhos instalados de `libkf6kcmutils-dev` 6.24.0, então a API está no pacote do `resolute`.

Convenção: **[V]** verificado no CI deste PR (execução 50302622504 do workflow `settings-spike`, na cabeça `646b309` da branch do PR, runner `ubuntu-24.04` do GitHub; o artefato `settings-spike-resultados` dessa execução guarda os números brutos), **[A confirmar]** não verificado, fica para a VM ou o Plasma real do dono.

## Versões testadas
| Pacote | Versão | Origem |
|---|---|---|
| `libkf6kcmutils6`, `libkf6kcmutilsquick6`, `qml6-module-org-kde-kcmutils`, `libkirigami-dev` | 6.24.0-0ubuntu1 | `resolute`. A mesma versão aparece como única publicada para o 26.04 (consulta ao Launchpad, `kf6-kcmutils`, sem entrada em `resolute-updates`; **[A confirmar]**, fora do CI). |
| `qt6-declarative-dev` | 6.10.2+dfsg-3 | `resolute` |
| `plasma-pa` | 4:6.6.5-0ubuntu0.1 | `resolute-updates` (em `resolute`: 4:6.6.4-0ubuntu1) |
| `kscreen` | 4:6.6.5-0ubuntu0.1 | `resolute-updates` (em `resolute`: 4:6.6.4-0ubuntu1) |
| `bluedevil`, `plasma-workspace`, `plasma-desktop`, `powerdevil`, `plasma-nm` | 4:6.6.7-0ubuntu0.1 | `resolute-updates` (em `resolute`: 4:6.6.4-0ubuntu1, `plasma-workspace` 4:6.6.4-0ubuntu2) |

O contêiner instala o que o `apt` escolhe, ou seja, as versões de `resolute-updates`. **[A confirmar]** os mesmos módulos nas versões 6.6.4 de `resolute` (a ISO do dono vem com 6.6.6, ADR 0003).

## Resultados por módulo
Medido no contêiner, sem Plasma, sem barramento do sistema (só a sessão D-Bus), sem GPU. "Abrir até a imagem" é o tempo entre pedir o módulo e a primeira imagem da janela com a página. RSS do processo inteiro (app mais página), em MiB.

| Módulo | Pacote | Resultado | Botões pedidos | Abrir até a imagem | RSS | Observação |
|---|---|---|---|---|---|---|
| `kcm_danos_appearance` | (este repositório) | **carrega e funciona** [V, com o dublê do CLI] | nenhum | 35 ms | 81 | Muda o tema pelo motor (dublê do CLI) e o Desfazer volta (abaixo). |
| `kcm_pulseaudio` | `plasma-pa` | **carrega** [V]; funcionamento [A confirmar] | Ajuda | 61 ms | 93 | O contêiner não tem PipeWire; o que a página mostra nesse caso não foi verificado. Um aviso de laço de binding no `OverlaySheet` do Kirigami. |
| `kcm_bluetooth` | `bluedevil` | **carrega** [V]; funcionamento [A confirmar] | Ajuda | 53 ms | 89 | O contêiner não tem BlueZ; o que a página mostra nesse caso não foi verificado. |
| `kcm_kscreen` | `kscreen` | **carrega** [V]; funcionamento [A confirmar] | Aplicar | 95 ms | 91 | O contêiner não tem compositor; o que a página mostra nesse caso não foi verificado. |
| `kcm_users` | `plasma-workspace` | **carrega com defeito** [V] no CI; [A confirmar] no Plasma real | Aplicar | 87 ms | 93 | 14 erros `TypeError` em `UserDetailsPage.qml` (propriedades de um objeto nulo) e a mensagem "Not connected to D-Bus server". **[A confirmar]** a causa: a hipótese é a falta do barramento do sistema (AccountsService), ou seja, defeito do ambiente e não do host. **Conferido no CF31 (#158):** a causa é o usuário do processo (root), que não está na lista do AccountsService; como usuário comum listado, abre sem erro (`docs/configuracoes-paginas.md`). |
| `kcm_access` | `plasma-desktop` | **carrega** [V]; funcionamento [A confirmar] | Ajuda, Padrões, Aplicar | 169 ms | 105 | |
| `kcm_powerdevilprofilesconfig` | `powerdevil` | **carrega** [V]; funcionamento [A confirmar] | Ajuda, Padrões, Aplicar | 198 ms | 105 | O contêiner não tem UPower nem o serviço do PowerDevil. |
| `kcm_notifications` | `plasma-workspace` | **carrega** [V]; funcionamento [A confirmar] | Ajuda, Padrões, Aplicar | 95 ms | 98 | |
| `kcm_networkmanagement` | `plasma-nm` | **não carrega** [V] (esperado) | - | - | - | `load-failed (not-a-qml-kcm)`: plugin QtWidgets em `systemsettings_qwidgets/`, a fábrica não cria `KQuickConfigModule`. |
| `kcm_clock` | `plasma-desktop` | **não carrega** [V] (esperado) | - | - | - | Igual ao anterior. |

Todos os módulos QML mostram o aviso "Trying to use rootObject before initialization is completed, whilst using setInitializationDelayed" ao criar o `mainUi()`. É um aviso interno do KCMUtils e não impede a página de abrir. **[A confirmar]** se aparece também no `systemsettings`.

## Medições da Aparência
Cinco execuções seguidas, depois de uma de aquecimento (execução 50302622504). Os tempos variam de uma execução do runner para outra (a execução anterior, 50300719570, deu mediana de 162 ms na primeira imagem); trate-os como ordem de grandeza.

| Medida | Valor |
|---|---|
| Janela vazia pronta (do início do processo) | mediana 98 ms |
| Abrir o módulo até a primeira imagem | mediana 35 ms |
| Primeira imagem com a página, do início do processo (estimada: janela pronta mais abertura, sem a espera de 500 ms que a sonda faz entre as duas) | 128 a 138 ms, mediana 133 ms |
| RSS com a janela vazia | 75 MiB |
| RSS com a página Aparência aberta | 81 MiB (pico 81 MiB) |

Metas provisórias da issue: primeira imagem em até 1 s e RSS de até 150 MiB com a Aparência aberta. **Cumpridas no contêiner** [V]. **[A confirmar]** na VM e no Plasma real: o renderizador por software e a plataforma `offscreen` não carregam drivers de GPU, o tema Breeze completo nem o Wayland, então os números reais devem ser maiores. Com os KCMs do KDE testados, o RSS fica entre 89 e 105 MiB, ou seja, de 14 a 30 MiB acima da janela vazia.

## Botões, Desfazer, tema e tradução
- **Aplicar, Restaurar, Padrões [V]** (KCM de teste): editar liga `needsSave`; Aplicar chama `save()`, grava e desliga `needsSave`; Restaurar chama `load()` e volta ao valor gravado; Padrões chama `defaults()`, liga `representsDefaults` e deixa `needsSave` ligado até Aplicar. O host só precisa ler `buttons()`, `needsSave` e `representsDefaults` e chamar `save()`, `load()` e `defaults()`, que são API pública de `KAbstractConfigModule`. Nenhum contexto do `systemsettings` foi necessário.
- **Aparência e o motor [V, com o dublê do CLI]:** `danos-appearance status` antes: `Tema: dark`; depois de `setDark(false)` pela página hospedada: `Tema: light`, com Desfazer disponível; depois de `undo()`: `Tema: dark`. `needsSave` continua desligado, como o módulo declara (`NoAdditionalButton`). **[A confirmar]** com o `danos-appearance` real no Plasma (o contêiner não tem `plasma-apply-colorscheme` nem KWin).
- **Desfazer com o diálogo Manter/Reverter** (decisão do dono: sem escolha em 10 s, reverte): é comportamento da página (CF12/CF24), não do shell. O host não atrapalha: o motor e o temporizador do Desfazer vivem no módulo e funcionaram hospedados.
- **Tema e fonte herdados [V, parcial]:** a página usa a mesma fonte e a mesma paleta da janela do app (comparadas por propriedade). **[A confirmar]** com o tema Breeze e os esquemas DanOS no Plasma real, onde a paleta vem do `plasma-integration`.
- **Tradução [V]:** com `LC_ALL=pt_BR.UTF-8`, `i18nd("kcm_danos_appearance", "Light")` dentro da página hospedada devolve "Claro". O catálogo do módulo é achado sem nada no shell.

## Critério e decisão
Critério da issue: **L vence** se o `kcm_danos_appearance` carregar com os botões e o Desfazer funcionando **e** a API de carga não for privada nem instável entre as versões do `resolute` e do `resolute-updates`.

| Condição | Resultado |
|---|---|
| A Aparência carrega no app próprio | Sim [V] |
| Aplicar, Restaurar e Padrões funcionam pelo host | Sim [V], no KCM de teste (a Aparência não usa nenhum dos três) |
| O Desfazer funciona hospedado | Sim [V], com o dublê do CLI |
| A API é pública | Sim [V]: `KQuickConfigModuleLoader::loadModule`, exportada e documentada, sem `friend` nem cabeçalho privado no lado do host |
| A API é a mesma em `resolute` e `resolute-updates` | Parcial: a API está no KCMUtils, que o CI mostra em 6.24.0 [V]; a versão única no 26.04 vem do Launchpad [A confirmar]. Os KCMs do Plasma 6.6.5 e 6.6.7 de `resolute-updates` carregaram por ela [V]. Versões 6.6.4 dos módulos do KDE: [A confirmar] |

**Decisão: L** (aceita pelo DanOSeiro em 2026-12-18; o teste em Plasma real, do dono, continua pendente e pode reabrir a decisão se um módulo falhar). Consequências para o #149 e o #151:
- O shell tem um `ModuleHost` (ou equivalente) que carrega o plugin pelo id (`plasma/kcms/systemsettings/<id>`) com o motor QML do próprio app e desenha os botões a partir de `buttons()`.
- O `kcm/appearance` continua sendo o **único** lugar do QML da Aparência (`git grep` acha um só `ui/main.qml` dessa página) e segue funcionando no `systemsettings` do KDE.
- Páginas novas do DanOS podem nascer como KCM QML (mesmo esqueleto do #128) e funcionam nos dois lugares.
- Módulos QtWidgets do KDE (rede, data e hora, e os outros em `systemsettings_qwidgets/`) não carregam: viram página própria ou ficam fora, como o ADR 0005 já prevê.
- Faixa de versão no `Depends` do app: a API existe desde o KF 6.0 (fonte acima), então `libkf6kcmutilsquick6 (>= 6.0)` seria o piso; a faixa final fica para o empacotamento (#149). **[A confirmar]** que nenhuma versão 6.x posterior a 6.24.0 mude a assinatura.

**Alternativa X** (extrair o QML e o motor para um módulo comum): não foi prototipada, porque L passou em todos os critérios e a issue só pede X se L falhar. Custo estimado: mover `ui/main.qml` e `src/appearancebackend.*` para uma biblioteca e um módulo QML comuns e reescrever o `CMakeLists.txt` do KCM, sem ganho de função. Fica como plano B se uma versão futura do KCMUtils quebrar a API.

## Tabela por página (módulos testados)
| Página do app (`docs/configuracoes-paginas.md`) | Módulo testado | Caminho recomendado |
|---|---|---|
| Aparência | `kcm_danos_appearance` | **KCM hospedado** (nosso) |
| Som | `kcm_pulseaudio` | **KCM hospedado**, a confirmar com áudio real |
| Bluetooth e dispositivos | `kcm_bluetooth` | **KCM hospedado**, a confirmar com BlueZ real |
| Tela | `kcm_kscreen` | **KCM hospedado**, a confirmar com compositor real |
| Contas | `kcm_users` | **A confirmar**: carrega, com erros sem o barramento do sistema |
| Acessibilidade | `kcm_access` | **KCM hospedado**, a confirmar |
| Energia | `kcm_powerdevilprofilesconfig` | **KCM hospedado**, a confirmar com PowerDevil real |
| Notificações | `kcm_notifications` | **KCM hospedado**, a confirmar |
| Rede | `kcm_networkmanagement` | **Página própria** (QtWidgets, não carrega) |
| Hora e idioma (data e hora) | `kcm_clock` | **Página própria** (QtWidgets, não carrega) |

"KCM hospedado" significa que o módulo carregou sem erro no contêiner. A decisão de página por página (inclusive se o conteúdo do KDE atende ao mapa do Windows) fica com cada issue de página, depois do teste em Plasma real.

## Não verificado (a confirmar)
1. Os 8 módulos QML **funcionando** com os serviços reais (PipeWire, BlueZ, compositor, AccountsService, UPower, PowerDevil). O CI só prova que carregam e desenham.
2. Os mesmos módulos nas versões 6.6.4 de `resolute` e 6.6.6 da ISO.
3. Tempo e RSS na VM de CI com GPU virtual e no hardware do dono (roteiro manual do #163).
4. O `danos-appearance` real mudando o tema do Plasma pela página hospedada.
5. Paleta e fonte do tema DanOS herdadas no Plasma real.
6. Módulos que pedem autorização (`needsAuthorization`, KAuth): nenhum dos testados pediu; o comportamento do host com eles fica para o #149.
7. Subpáginas (`push`, `columnWidth`) de KCMs com mais de um nível, como `kcm_users`: o protótipo só empilha o `mainUi()`. **CF31 (#158):** `push` e `pop` resolvidos (o `ModuleHost` repassa `pagePushed` e `pageRemoved`); `columnWidth` e `currentIndex` ainda não.

## Roteiro para o dono (Plasma real)
1. Baixe o artefato `settings-spike-resultados` do workflow `settings-spike` só para conferir os números do CI.
2. Em uma VM ou no DanOS com Plasma 6, compile `kcm/appearance` e `settings` (`cmake -S <pasta> -B build && cmake --build build && sudo cmake --install build`) ou peça ao DanOSeiro um `.deb` do protótipo. O `cmake --install` de `settings` também instala o KCM de teste (`kcm_danos_spike_probe`), que aparece no `systemsettings`; remova-o depois com `sudo xargs rm < build/install_manifest.txt`.
3. Rode `danos-settings-spike`. Abra Aparência pela barra lateral, troque para Claro e confira o tema e `danos-appearance status`; clique em Desfazer.
4. Rode `danos-settings-spike --probe kcm_pulseaudio` (e os outros ids da tabela) e anote a linha `SPIKE_RESULT` (tempo e RSS). Abra cada um pela opção "Módulo extra" (`danos-settings-spike --extra <id>`) e confira se a página funciona como no `systemsettings`.
5. Registre o resultado na issue #148 ou no #163.

## Riscos
| Risco | Mitigação |
|---|---|
| Uma versão futura do KCMUtils muda `loadModule` | A API é pública e exportada. A política de compatibilidade do KDE Frameworks dentro da série 6 **[A confirmar]** (não verificada neste spike); o plano B é a alternativa X. |
| KCMs do KDE dependem de serviços ausentes e mostram erro | Cada página declara o estado `indisponível` (CF22); o teste em Plasma real decide página por página. |
| O app hospeda um KCM que trava | Cada página carrega sob demanda; o #149 trata a falha de carga sem derrubar o app (o protótipo já mostra o erro na área da página). |

## Adendo (CF22, #149, R10-1): o protótipo virou o shell
O protótipo do spike foi substituído pelo shell real em `settings/` (`danos-settings`): o `ModuleHost` e a decisão **L** continuam; o catálogo declarativo, a barra lateral agrupada e os estados de página são novos. O modo `--probe`, `settings/spike/run-spike.sh`, `scripts/build-settings-spike.sh` e o workflow `settings-spike` foram removidos. O KCM de teste passou para `settings/tests/probe-kcm/` e serve só aos testes. Para repetir as medições do spike (passos 3 e 4 do roteiro acima), use o commit `035ada5` (`git checkout 035ada5`): a execução citada neste ADR e o artefato `settings-spike-resultados` seguem valendo como registro, enquanto o GitHub os mantiver (artefatos expiram; os números principais estão na tabela deste ADR).

## Adendo (CF22, #149, R12-1): id do app e nome no barramento
**Decisão do DanOSeiro (arquitetura):** o id do app e o nome do serviço D-Bus é `org.danos.settings`, no mesmo prefixo `org.danos` já usado pelos pacotes Look and Feel (`org.danos.dark`, `org.danos.light`). O nome provisório `local.danos-settings` (o `KDBusService` usa `local.` quando não há domínio de organização) deixa de existir.
- **Um lugar só:** `DANOS_SETTINGS_APP_ID` em `settings/CMakeLists.txt`. Dele saem o serviço do `KDBusService` (domínio `danos.org` e nome `settings`, derivados do id no CMake), o arquivo `org.danos.settings.desktop`, o `StartupWMClass` e o `desktopFileName` (app_id no Wayland). O CMake recusa um id sem pelo menos três componentes. Não há AppStream neste PR; quando houver, o `<id>` do componente é este.
- **Executável e pacote** continuam `danos-settings` (`DANOS_SETTINGS_EXE_NAME`): o id de DNS reverso é identidade, não o comando.
- **Efeito colateral:** o `applicationName` do Qt passa a `settings` depois da leitura dos argumentos (a opção `--version` ainda imprime `danos-settings <versão>`). O app não grava nada por `QStandardPaths` ainda; a busca (#150) deve usar o caminho explícito `danos-settings/` e não o `applicationName`.
- **A confirmar no Plasma real:** o casamento entre o `.desktop`, o `app_id` (Wayland) e a classe da janela (X11) no painel de tarefas e a ativação por segunda execução.

## Adendo (CF33, #160, R18-1): página QML própria com backend C++
O app passa a ter páginas que não são KCM do KDE e precisam de código C++ (a escala de texto em %, RF26-28). Contrato, sem mudar nada do `ModuleHost` nem dos KCMs hospedados:
- **Catálogo:** `source: {"type": "qml", "url": "qrc:/...", "backend": "<nome>"}`. `backend` é opcional e só vale em `qml`; em `kcm` o catálogo é recusado. O nome tem de estar em `Catalog::knownBackends()` (hoje `text-scale`, `updates` e `privacy`), senão o catálogo é recusado com a lista dos nomes válidos.
- **Fábrica:** `PageBackends::create(nome, pai)` (`settings/src/pagebackend.cpp`) devolve um `QObject`. Backend novo = um nome em `knownBackends()` + uma linha na fábrica (o teste `everyKnownBackendHasAFactory` falha se faltar uma delas). Sem rede, como o resto do núcleo.
- **Ciclo de vida igual ao do `ModuleHost`:** o `Shell` cria o backend em `openPage()`, antes de `pageChanged`, e o destrói de forma **síncrona** ao trocar ou reabrir a página e em `shutdown()` (o destrutor pode gravar: a escala de texto reverte o que ficou sem Manter). Se a fábrica não conhece o nome, a página fica em `error` com mensagem na área da página, sem derrubar o app.
- **Entrega à página:** `Shell::backend` (`QObject *`, `NOTIFY pageChanged`). `Main.qml` cria a página com `createObject(null, {"backend": shell.backend})`; a página declara `property var backend`. Página sem backend não recebe nada. Ao largar a página, `Main.qml` põe `backend = null` antes do `destroy()` (que só age na volta ao laço de eventos), para nenhuma ligação ler um backend já destruído.
- **Manter/Reverter:** a página usa o mesmo `KeepRevertDialog.qml` da Aparência. Como a Aparência o instala dentro do plugin do KCM, `settings/ui/KeepRevertDialog.qml` é uma **cópia**, e o teste `dialogIsTheSameAsTheAppearanceOne` falha se as duas divergirem. Mover para um módulo comum continua pendente (README do `kcm/appearance`, "Localização do diálogo").
- **Teste:** `settings/tests/tst_textscale.cpp` (CI, sem KCM do KDE): catálogo, fábrica, ciclo de vida no `Shell`, backend e a página na janela real em `offscreen`.

**Onde a escala de texto grava:** as chaves candidatas do #182 (`forceFontDPI` no `kdeglobals`, `forceFontDPIWayland`) **não valem** no Plasma 6.6 Wayland (`forceFontDPI` é do arquivo `kcmfonts`, só X11; `forceFontDPIWayland` foi removida no 6.0). A página grava o tamanho de cada fonte por papel no `kdeglobals`, com `KConfig::Notify`, e envia `/KDEPlatformTheme org.kde.KDEPlatformTheme refreshFonts`. A escala parte da **base** de cada fonte (o tamanho do usuário antes da primeira mudança, guardado em `danos-settings-textscalerc`), para ser reversível sem perda e respeitar o que ele ajustou no `systemsettings`. Evidência por arquivo do Plasma, decisões do dono e o que é **[NV]** estão em `docs/roteiro-acessibilidade.md`, seção "Escala de texto em porcentagem".

**Decisões do dono (2026-12-20):** o tamanho do texto vai de 100% a 225% em passos de 25%, igual ao app Configurações do Windows, e a escala aumenta o tamanho de cada fonte do sistema (as fontes por papel do `kdeglobals`).