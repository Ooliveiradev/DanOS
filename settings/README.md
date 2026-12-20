<!-- SPDX-License-Identifier: MIT -->
# Configurações do DanOS (shell do app, CF22)

App próprio de Configurações (ADR 0005): janela Kirigami, barra lateral **agrupada** e páginas registradas em um catálogo. Este diretório é o shell (#149); a busca (#150) está em `src/search*` e `ui/SearchBox.qml`, e as páginas reais são a #151 em diante. O nome do app e o ícone são provisórios (pendência do dono): ficam **só** em `CMakeLists.txt` (`DANOS_SETTINGS_APP_NAME`, `DANOS_SETTINGS_APP_ICON`), de onde saem o título da janela, o `.desktop` e o `appinfo.h`. O texto de `--help` e o pacote `.deb` (nome do pacote e resumo) usam a mesma constante.

## Estrutura
| Caminho | O que é |
|---|---|
| `data/catalog.json` | Catálogo: grupos e páginas (versão 1). Dados puros, sem apresentação. |
| `src/catalog.*` | Lê e valida o catálogo (ids únicos, tipos de fonte, versão). |
| `src/sidebarmodel.*` | A barra lateral é uma view do catálogo: uma linha por página, com o grupo como papel. |
| `src/shell.*` | Estado do shell: página aberta, estado dela (`ready`, `unavailable`, `noPermission`, `error`) e a mensagem. |
| `src/modulehost.*` | Hospeda um KCM QML por `KQuickConfigModuleLoader::loadModule` (ADR 0006) e expõe os botões do módulo. |
| `src/servicecheck.*` | Sondas de leitura dos serviços de `needs` (PipeWire, KWin): sem o serviço a página fica indisponível (CF25). |
| `src/launch.*` | Linha de comando (`--page`, `--help`, `--version`), validação do id e tratamento de uma segunda execução. |
| `ui/Main.qml`, `ui/Sidebar.qml`, `ui/PageMessage.qml` | Janela, barra lateral e a mensagem da área da página. Só componentes padrão do Kirigami. |
| `po/pt_BR/danos_settings.po` | Tradução pt-BR (en-US é o texto de origem). |
| `src/searchindex.*`, `src/searchmodel.*`, `src/recentstore.*` | Busca (CF23, #150): índice em memória, a lista da caixa de busca e os recentes. Só Qt Core. |
| `ui/SearchBox.qml` | Caixa de busca no alto da barra lateral, resultados e recentes. |
| `data/synonyms.json` | Lista editável de sinônimos da busca (aprovada pelo dono em 2026-12-19). |
| `data/coletores.json`, `ui/pages/PrivacyPage.qml` | Página Privacidade (CF18, #142): a lista de coletores de dados (declarativa, validada por `scripts/check-coletores.sh`) e a página QML própria que a mostra, sem backend. |
| `tests/` | Qt Test em `offscreen` (catálogo, linha de comando, shell e o processo real), páginas de teste (inclusive defeituosas) e o KCM de teste `probe-kcm`. |

## Como criar uma página
1. **Registre** a página em `data/catalog.json`, dentro de um grupo:
   ```json
   { "id": "sound", "title": "Sound", "icon": "audio-volume-high",
     "description": "Output, input and volume", "keywords": ["audio", "speaker"],
     "source": { "type": "qml", "url": "qrc:/qt/qml/Danos/Settings/pages/SoundPage.qml" } }
   ```
   `source.type` é `kcm` (`"id": "kcm_..."`, módulo QML do KDE ou nosso), `qml` (`"url"` de um componente próprio) ou `none` (a página aparece como indisponível). Títulos e descrições estão em inglês (texto de origem); adicione-os ao `po/pt_BR/danos_settings.po`, senão o teste `catalog` falha.
2. **Páginas QML próprias**: crie um `Kirigami.Page` (ou `ScrollablePage`) em `ui/pages/` e liste-o em `QML_FILES` no `CMakeLists.txt`. O contrato (todas as propriedades são opcionais):
   - `pageState`: `"ready"` (padrão), `"unavailable"` ou `"noPermission"`;
   - `pageReason`: a razão, já traduzida (por exemplo, "Sem Btrfs.");
   - as entradas de busca da página **não** vêm do QML: declare-as em `options` no catálogo (veja Busca).
3. **Páginas KCM**: nada a fazer além do registro. Os botões Aplicar, Restaurar e Padrões saem de `buttons()` do módulo. KCMs QtWidgets não carregam e viram página própria (ADR 0006).
4. **Regras do ADR 0005**: a página não grava arquivo de configuração do sistema; ela chama o motor (CLI, D-Bus ou serviço). Ação privilegiada passa por `polkit`; o app nunca roda como administrador. Nada de terminal nem de comando para o usuário copiar (RF26).

Uma página que falha ao carregar (arquivo QML com erro, módulo ausente, estado inválido) mostra uma mensagem na área da página e o app continua aberto.

## Busca (CF23, #150)
A caixa no alto da barra lateral acha **páginas** (título, grupo, descrição e `keywords` do catálogo) e **opções** dentro das páginas. Sem texto, mostra as últimas 10 entradas abertas.

- **Opções** ficam no catálogo, no campo `options` da página: `{ "id": "dark-theme", "title": "Dark theme", "anchor": "darkCard", "keywords": ["escuro", "dark"] }`. `anchor` é o `objectName` do controle na página: abrir o resultado muda de página e leva o foco a esse controle (se não existir, só a página abre). `"toConfirm": true` marca opção ainda não conferida na página real. Título e descrição são texto de origem (en-US) e entram no `po`; as palavras-chave **não** são traduzidas: liste pt-BR e en-US.
- **KCM do KDE**: as palavras-chave extras vêm de `X-KDE-Keywords` (e `X-KDE-Keywords[<idioma>]`) do plugin, quando existirem. As opções internas de um KCM do KDE não vêm do plugin e ficam **a confirmar** no catálogo.
- **Casamento**: sem diferença de maiúsculas e acentos (`aparencia` acha `Aparência`), `wifi` e `wi-fi` são iguais, prefixo e fragmento de palavra, todos os termos precisam casar. Ordem: título exato, prefixo no título, palavra-chave, descrição; empate: páginas antes das opções, depois a ordem do catálogo. **Sinônimos** em `data/synonyms.json` (grupos de termos equivalentes; aprovada pelo dono em 2026-12-19).
- **Recentes**: só local, em `${XDG_STATE_HOME:-~/.local/state}/org.danos.settings/recentes.json` (pasta segue o id do app), no máximo 10; o botão "Limpar" apaga a lista e o arquivo. Sem rede, sem telemetria, sem processo residente; o índice vive só com o app aberto e é refeito ao mudar o idioma.
- **Teclado**: `Ctrl+F` foca a caixa com o foco em qualquer lugar da janela, inclusive dentro de uma página hospedada; não age dentro de popups e diálogos (um Manter/Reverter) nem no campo de busca do próprio módulo (um `Kirigami.SearchField` de um KCM), onde a tecla fica com quem a usa. A tecla é tratada no C++ (`src/findshortcut.cpp`), antes do mapa de atalhos do Qt: dois `Shortcut` com `Ctrl+F` (o do `Kirigami.SearchField` e o da janela, ou o de um KCM com busca) ficam ambíguos e o Qt não dispara nenhum. Com o foco fora do campo de busca de um KCM, o `Ctrl+F` é do app e não o do módulo; `↓` vai aos resultados, `↑` volta, Enter abre, Esc fecha e devolve o foco à barra lateral. A caixa, a lista e cada resultado têm `Accessible.name`, e a contagem de resultados é um texto na tela (lido pelo leitor de tela).
## Página Aparência (CF24, #151)
A Aparência é o primeiro módulo hospedado: `catalog.json` a registra no grupo **Personal** com `source: {"type": "kcm", "id": "kcm_danos_appearance"}`, e o `ModuleHost` carrega o plugin de `kcm/appearance` por `KQuickConfigModuleLoader` (ADR 0006, caminho L). **O QML da página existe só em `kcm/appearance/ui/`**: o app não tem cópia dele, e o mesmo plugin abre pelo `systemsettings` e aqui. O app nunca grava `appearance.conf` nem chama o KWin; quem muda o sistema é o `danos-appearance`, chamado pelo motor do KCM.

- **Busca:** título, descrição e palavras-chave (pt-BR e en-US) da página e 5 opções (tema claro, tema escuro, cor de destaque, vidro fosco, intensidade do blur) no catálogo. Cada `anchor` é o `objectName` de um controle de `AppearancePage.qml`, conferido pelo teste `search`.
- **Manter/Reverter:** o diálogo e o estado sem 3D funcionam hospedados. **Trocar de página** (ou fechar o app) durante o Manter/Reverter reverte, como fechar o KCM: o `ModuleHost` destrói o módulo e o motor reverte antes de morrer (limite de 3 s).
- **Pacote:** o `.deb` do app **recomenda** `danos-appearance-kcm` (não exige: ele puxa o `systemsettings`). Sem o KCM o app abre e a página fica **indisponível**, com a mensagem "O módulo desta página não está instalado" (teste `missingKcmShowsMessage`), sem derrubar o app. Recomenda, e não exige, também porque o pacote ainda não está em nenhum repositório: um `Depends` faria `apt install ./danos-settings_*.deb` falhar.
- **Testes:** `appearancehost` (offscreen, janela real, catálogo de produção, plugin real e o dublê do `danos-appearance` no `PATH`) e o caso `appearancePageLoadsTheKcmAndReadsTheCliState` do `instance` (`danos-settings --page appearance` de ponta a ponta). Eles só existem com `-DDANOS_SETTINGS_APPEARANCE_KCM=<kcm_danos_appearance.so>`; o `scripts/build-settings.sh` compila o plugin de `kcm/appearance` e passa o caminho.
## Páginas Tela, Som e Notificações (CF25, #152)
O grupo **System** do catálogo tem três páginas, todas KCM do KDE hospedados pelo `ModuleHost` (ADR 0006, caminho L; o spike provou que carregam):

| Página (`--page`) | Módulo | Pacote | Serviço de que depende (`needs`) |
|---|---|---|---|
| `display` (Tela) | `kcm_kscreen` | `kscreen` | `compositor` (KWin no barramento de sessão) |
| `sound` (Som) | `kcm_pulseaudio` | `plasma-pa` | `pipewire` (soquete na pasta de execução do usuário) |
| `notifications` (Notificações) | `kcm_notifications` | `plasma-workspace` | nenhum (só lê e grava configuração) |

- **Indisponível com o motivo:** o campo opcional `needs` do catálogo lista serviços (`pipewire`, `compositor`, `bluez`, `cups`, `upower` e `powerdevil`; outro nome é recusado, e `needs` numa página que não é `kcm` também; vale `"needs": ["pipewire"]` ao lado de `source`). Antes de carregar o módulo, o `Shell` confere cada um (`src/servicecheck.*`, só leitura: `stat` do soquete do PipeWire, que segue `PIPEWIRE_REMOTE`, `PIPEWIRE_RUNTIME_DIR` e `XDG_RUNTIME_DIR`, e `org.kde.KWin` ou `org.kde.Solid.PowerManagement` no barramento de sessão, e `org.bluez` ou `org.freedesktop.UPower` no do sistema). Faltando um, a página fica `unavailable` com "O serviço de som (PipeWire) não está em execução." ou "O compositor da área de trabalho (KWin) não está em execução.", e o módulo nem é carregado. Sem o pacote do módulo, `unavailable` com "O módulo desta página não está instalado." A conferência roda a cada abertura da página, então abrir de novo depois de iniciar o serviço funciona. O soquete é um `stat` e o KWin é uma pergunta `NameHasOwner` ao daemon do barramento com limite de 1 s (nada é iniciado nem fica bloqueado por mais tempo).
- **Avisos do KDE nos logs do teste `systemhost`** (sem falha, vêm do código do KDE): `Binding loop detected for property "shortHeaderMargins"` em `OverlaySheet.qml` do Kirigami (Som) e `Cannot install element 'SourcesModel' into protected module 'org.kde.private.kcms.notifications'` (Notificações). O segundo é do construtor do `KCMNotifications` (plasma-workspace, `kcms/notifications/kcm.cpp`), que chama `qmlRegisterUncreatableType` e `qmlProtectModule` a cada instância; o systemsettings tem o mesmo aviso ao reabrir a página. O `ModuleHost` não registra tipo QML nenhum.
- **Pacote:** o `.deb` do app **recomenda** `kscreen`, `plasma-pa` e `plasma-workspace` (e o `danos-appearance-kcm`), sem exigir: sem eles o app abre e a página fica indisponível. O `Depends` continua só com o que a janela importa.
- **Busca:** título, descrição e palavras-chave pt-BR e en-US das três páginas e 13 opções (resolução, escala, orientação, taxa de atualização, vários monitores, luz noturna; dispositivo de saída, de entrada, volume e volume por aplicativo; ligar ou desligar, por aplicativo e Não perturbe). As opções dos KCMs do KDE não têm âncora conferida: ficam `toConfirm` e abrem só a página.
- **Testes:** `services` (sondas com soquete e nome D-Bus de teste, `needs` do catálogo, página indisponível com o motivo, ausência de terminal nos textos) roda sempre; `systemhost` carrega os **três plugins reais** pelo `ModuleHost` e pelo `Shell` e só existe com `-DDANOS_SETTINGS_SYSTEM_KCMS=ON` (o `scripts/build-settings.sh` instala `kscreen`, `plasma-pa` e `plasma-workspace` no contêiner e liga a opção). O contêiner não tem PipeWire nem compositor: o **funcionamento com serviços reais está a confirmar** (roteiro em `docs/roteiro-sistema-tela-som-notificacoes.md`). Esta página não adiciona diálogo Manter/Reverter próprio: o módulo do KDE é o que muda a tela.

## Energia e Bateria (CF27, #154)
O grupo **Sistema** registra duas páginas de KCM do KDE, hospedadas pelo `ModuleHost` (ADR 0006), com ícone do Breeze e opções a confirmar:

| Página (`--page`) | Módulo | Pacote | Serviço de que depende (`needs`) |
|---|---|---|---|
| `power` (Energia) | `kcm_powerdevilprofilesconfig` | `powerdevil` | `powerdevil` |
| `battery` (Bateria) | `kcm_energyinfo` | `kinfocenter` | `upower` |

- **`needs` novos:** `powerdevil` (nome `org.kde.Solid.PowerManagement` no barramento de sessão, `NameHasOwner`) e `upower` (nome `org.freedesktop.UPower` no barramento do sistema, com dono ou ativável por D-Bus, como o `bluez`). Sem o serviço, a página fica indisponível com "O serviço de gerenciamento de energia (PowerDevil) não está em execução." ou "O serviço de bateria (UPower) não está em execução.", e o módulo nem é carregado. O `power-profiles-daemon` não é `needs`: o modo de energia é um campo do `kcm_powerdevilprofilesconfig`, que o esconde sozinho sem o serviço.
- **`ModuleHost::findMetaData`** procura também em `plasma/kcms`, onde mora o `kcm_energyinfo` (fora das duas pastas do `systemsettings`).
- **Testes:** `services` cobre as duas sondas e os `needs`; `search` cobre pt-BR e en-US (e o sinônimo aprovado energia/power/bateria/battery); `powerhost` (só com `-DDANOS_SETTINGS_POWER_KCMS=ON` e `powerdevil`, `kinfocenter` e `upower` instalados, como no `scripts/build-settings.sh`) carrega os **dois plugins reais**, abre as páginas pelo `Shell` e confere que o tempo para suspender gravado na página hospedada vai para o `powerdevilrc` e persiste numa leitura nova do arquivo (com `HOME` e as pastas `XDG_*` temporários, sem espera de tempo fixo) e que o `ModuleHost` acha cada plugin na pasta certa (`systemsettings` antes de `plasma/kcms`). O contêiner não tem notebook, PowerDevil nem UPower: **a suspensão, a tampa, o botão de energia, o modo de energia ativo e a bateria estão a confirmar** (roteiro em `docs/roteiro-energia-bateria.md`).
- **Avisos do KDE nos logs do teste `powerhost`** (sem falha, vêm do código do KDE): `Cannot read property 'temperature' of null` e semelhantes em `kcm_energyinfo` (`main.qml:432`, sem bateria no contêiner) e `UPowerManager::allDevices() ... Not connected to D-Bus server` (do Solid, sem barramento do sistema). O `ModuleHost` não os causa nem os esconde.
- **`.deb`:** passa a recomendar também `powerdevil`, `upower` e `kinfocenter`, nunca exigir.

## Dispositivos (CF29, #156)
O grupo **Conectividade** registra 10 páginas de dispositivos, todas `source: {"type": "kcm"}` (mapa, estado e roteiro do dono em `docs/configuracoes-paginas.md`). Os módulos QML do KDE (Bluetooth, Impressoras, Mouse, Teclado, Atalhos, Mesa digitalizadora, Tela de toque, Controles de jogo) abrem pelo `ModuleHost`. **Touchpad** (`kcm_touchpad`) e **Ações dos dispositivos** (`kcm_solid_actions`) não são KCM QML: o `ModuleHost` recusa o plugin (`notQml()`, motivo `not-a-qml-kcm`) e o `Shell` mostra a página como **indisponível**, com a razão, em vez de erro. O ícone do catálogo é o que o próprio módulo declara; as palavras-chave do plugin (`X-KDE-Keywords`) entram na busca junto com as do catálogo. Bluetooth declara `needs: ["bluez"]` (nome `org.bluez` no barramento do sistema, já rodando ou ativável por D-Bus) e Impressoras `needs: ["cups"]` (soquete `/run/cups/cups.sock`, ou o caminho de `CUPS_SERVER`; servidor de rede não se confere, sem rede): sem o serviço a página fica **indisponível** com o motivo e o módulo nem é carregado. O `.deb` só **recomenda** `bluedevil`, `bluez`, `print-manager`, `cups` e `plasma-desktop`. A página inicial do app é o campo `defaultPage` do catálogo (hoje `appearance`), não a primeira página da barra lateral: acrescentar ou reordenar grupos não a muda. As sondas têm limite de 1 s no total (o BlueZ faz no máximo duas perguntas ao daemon do barramento dentro desse limite, e nem conecta sem o soquete do barramento do sistema). Na ISO, o `cupsd` escuta só na máquina e o `cups-browsed` fica mascarado (`iso/config/hooks/normal/0140-cups-so-local.hook.chroot`). O teste `devicehost` só existe com `-DDANOS_SETTINGS_DEVICE_KCMS=ON` e esses pacotes instalados (o `scripts/build-settings.sh` faz isso no contêiner).
## Acessibilidade (CF33, #160)
O grupo **Pessoal** ganha seis páginas, todas `source: {"type": "kcm"}` hospedadas pelo `ModuleHost`: `accessibility` (`kcm_access`, de `plasma-desktop`: zoom e lupa, aviso visual, teclas de aderência, lentas e filtro, mouse pelo teclado, leitor de tela, daltonismo, inverter cores), `text-size` (`kcm_fonts`), `cursor-size` (`kcm_cursortheme`), `contrast` (`kcm_colors`; **não há esquema de alto contraste do DanOS**, decisão de design do dono), `reduce-motion` (`kcm_animations`) e `on-screen-keyboard` (`kcm_virtualkeyboard`). As duas últimas declaram `needs: ["compositor"]` (KWin); `accessibility` não declara o Orca porque o próprio módulo mostra "Orca não instalado" só na seção Leitor de tela. O `.deb` **recomenda** também `kwin-common` e `orca`, sem exigir. A escala de texto em % com Manter/Reverter (RF26-28) **não** está nesta entrega: está descrita em `docs/roteiro-acessibilidade.md`. O teste `accesshost` só existe com `-DDANOS_SETTINGS_ACCESS_KCMS=ON` e os pacotes instalados (o `scripts/build-settings.sh` faz isso no contêiner); ele carrega os seis plugins reais, simula o Orca com um `orca` e um `gsettings` falsos no `PATH`, confere que as teclas de aderência persistem no `kaccessrc` e leva o foco só pelo teclado da barra lateral até dentro da página. Os controles do KDE que a heurística não conseguiu nomear aparecem como **candidatos** no log (`a11y <página> ... candidatos sem nome:`); não são defeito confirmado, só o leitor de tela real confirma. As capturas offscreen só rodam por pedido (`DANOS_SETTINGS_SHOT_ACCESS=1`, execução manual do workflow `settings` com `capturas`). Roteiro com leitor de tela real: `docs/roteiro-acessibilidade.md`.
## Privacidade (CF18, #142)
O grupo **Privacy and security** do catálogo tem a página própria `privacy` (QML puro, `ui/pages/PrivacyPage.qml`, primeira página própria do app) e `feedback` (`kcm_feedback` do KUserFeedback, hospedado). A `privacy` lê `data/coletores.json` do recurso do app (`../../data/coletores.json`, por `XMLHttpRequest`, sem rede) e mostra, por coletor: nome e o que envia (pt-BR ou en-US pelo idioma do usuário), o padrão da imagem e o estado agora. **Sem backend próprio** (o contrato é o do PR #192): o estado agora é sempre "Unknown" (nunca "Off" sem leitura) e "Turn off all" fica desabilitado. Testes: `privacy` (offscreen, janela real), `instance` (`--page privacy` abre do recurso do app, sem aviso; o `main()` liga `QML_XHR_ALLOW_FILE_READ` porque o Qt trata `qrc:` como arquivo local), `catalog`/`search` (pt-BR e en-US) e, no contêiner, `systemhost` (o `kcm_feedback` real abre no padrão e não grava). Esquema, ISO e pendências: `docs/privacidade-coletores.md`.
## Hora e idioma (CF32, #159)
O grupo **Pessoal** ganha duas páginas, entre a Aparência e a Acessibilidade: `language-region` (`kcm_regionandlang`, de `plasma-workspace`, QML, hospedada) e `date-time` (`kcm_clock`, de `plasma-desktop`, QtWidgets: fica indisponível com a razão do ADR 0006). O teclado (`kcm_keyboard`) já era hospedado no CF29 e ganhou as opções de busca "adicionar layout" e "atalho para trocar o layout". A página própria de data, hora e fuso (`org.freedesktop.timedate1`, `polkit`, sem terminal) espera o contrato de página com backend do PR #192; o escopo está em `docs/configuracoes-paginas.md`. Sem pacote novo. O teste `timehost` (opção `DANOS_SETTINGS_DEVICE_KCMS`) carrega os módulos reais no contêiner do CI.
## Contas (CF31, #158)
O grupo **Pessoal** ganha três páginas logo depois da Aparência, todas `source: {"type": "kcm"}` hospedadas pelo `ModuleHost`: `users` (`kcm_users`, de `plasma-workspace`: nome de exibição, foto, trocar a senha, adicionar e remover usuário, tipo de conta), `login-screen` (`kcm_sddm`, de `kde-config-sddm`: login automático) e `online-accounts` (`kcm_kaccounts`, de `kaccounts-integration`). Só `users` declara `needs: ["accountsservice"]` (nome `org.freedesktop.Accounts` no barramento do sistema, já rodando ou ativável por D-Bus): sem o serviço a página fica **indisponível** com o motivo e o módulo nem é carregado. O `kcm_sddm` grava por um helper do KAuth (`org.kde.kcontrol.kcmsddm`) depois do `polkit`; se o pacote faltar, a página fica indisponível ("O módulo desta página não está instalado"). O `.deb` só **recomenda** `accountsservice`, `kde-config-sddm` e `kaccounts-integration`. O teste `accountshost` (opção `DANOS_SETTINGS_ACCOUNTS_KCMS`) roda no contêiner do CI com o barramento do sistema, o AccountsService, o `polkitd` e o helper reais, **como usuário comum** (`alice`, UID 1001): o app nunca roda como administrador. Detalhes, medições e o que fica a confirmar: `docs/configuracoes-paginas.md`.
## Teclado e acessibilidade
Tab leva o foco à lista da barra lateral; ↑ e ↓ movem a seleção, Enter abre a página, Esc devolve o foco à lista. O foco tem contorno na cor de foco do tema. Cada item tem `Accessible.name` (o título traduzido) e `Accessible.description`.

## Compilar e testar
O CI roda tudo no contêiner Ubuntu 26.04 (`scripts/build-settings.sh`, workflow `settings`); evite rodar na máquina de desenvolvimento.
```sh
cmake -S settings -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DKDE_INSTALL_USE_QT_SYS_PATHS=ON
cmake --build build
dbus-run-session -- env QT_QPA_PLATFORM=offscreen ctest --test-dir build --output-on-failure
```
O teste `instance` abre o app de verdade e precisa de um barramento de sessão: use `dbus-run-session` (o CI faz o mesmo) para não falar com a sua sessão.
`DANOS_SETTINGS_BUILD_TESTS=OFF` deixa de fora os testes e o KCM de teste `kcm_danos_spike_probe`, que **não deve ser instalado** (use essa opção ao empacotar).

## Linha de comando e instância única
| Comando | O que faz |
|---|---|
| `danos-settings` | Abre na página inicial do catálogo (`defaultPage` do `data/catalog.json`, hoje a Aparência; sem o campo, a primeira página). |
| `danos-settings --page <id>` | Abre direto na página `<id>` (o id do `data/catalog.json`; `--help` lista os ids). Id desconhecido abre a página inicial e imprime um aviso em pt-BR no terminal (o app abre mesmo assim). |
| `danos-settings --help`, `--version` | Imprimem e saem, sem abrir janela. |

O app é de **instância única** (`KDBusService`, modo `Unique`, serviço `local.<id do app>` no barramento de sessão). Uma segunda execução entrega os argumentos à janela que já está aberta (que troca para a página pedida, se houver `--page`, e vem para a frente) e termina com código 0; não abre outra janela. Sem barramento de sessão o app não abre (como os apps do KDE). Fechar a janela encerra o processo: nada fica residente (RNF01). O D-Bus não tem método para fechar a janela; os testes encerram o app pelo `quit` do `QCoreApplication`, que o `KDBusService` exporta em `/MainApplication`.

Id do app e nome no barramento: `org.danos.settings` (DNS reverso, no mesmo prefixo `org.danos` dos pacotes Look and Feel; ADR 0006). O id vive só em `DANOS_SETTINGS_APP_ID` no `CMakeLists.txt`; dele saem o serviço do `KDBusService`, o arquivo `org.danos.settings.desktop`, o `StartupWMClass` e o `desktopFileName` (app_id no Wayland). O executável e o pacote continuam `danos-settings` (`DANOS_SETTINGS_EXE_NAME`).

## Pacote `.deb`
```sh
cmake -S settings -B build-pkg -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
  -DKDE_INSTALL_USE_QT_SYS_PATHS=ON -DDANOS_SETTINGS_BUILD_TESTS=OFF
cmake --build build-pkg
(cd build-pkg && cpack -G DEB)
```
O pacote leva o executável, o `.desktop`, o catálogo pt-BR (`.mo`), a página de manual `danos-settings.1.gz` (pt-BR, com resumo em en-US; molde em `data/danos-settings.1.in`, gerado pelo CMake com o nome, a versão e o id do app), o `copyright` em DEP-5 (MIT, as mesmas licenças do `REUSE.toml`) e o `changelog.Debian.gz` (uma entrada, com a versão do CMake e a data de `SOURCE_DATE_EPOCH`, ou 1970-01-01 sem ela; ambos vêm de `cmake/DanosDebDocs.cmake`). A versão do pacote leva a revisão `-1` (`0.1.0-1`), o que o torna não nativo e deixa `changelog.Debian.gz` como o nome certo. `Depends`: as bibliotecas vêm do `dpkg-shlibdeps`; a mão entram só os módulos QML que a janela importa (`qml6-module-org-kde-kirigami`, `qml6-module-qtquick`, `qml6-module-qtquick-controls`, `qml6-module-qtquick-layouts`). Os módulos QML das páginas hospedadas (por exemplo `qml6-module-org-kde-kcmutils`) vêm nos pacotes das próprias páginas. Nenhum pacote `-dev` (RNF02). O nome do pacote sai de `DANOS_SETTINGS_EXE_NAME` e o resumo de `DANOS_SETTINGS_APP_NAME`. Use sempre `DANOS_SETTINGS_BUILD_TESTS=OFF` ao empacotar: o KCM de teste `kcm_danos_spike_probe` não deve ser instalado. O CI faz isso, instala o `.deb` em um contêiner novo (só com dbus, procps e locales, para provar o `Depends`) e roda `scripts/check-settings-installed.sh` (versão, ajuda, `--page` em pt-BR, segunda execução e encerramento sem processo residente) e `scripts/check-package-docs.sh` (copyright, changelog e manual instalados). O `lintian` reprova o job (`scripts/lintian-gate.sh`) por `no-copyright-file`, `no-changelog` e `no-manual-page`; os demais avisos ficam no relatório `lintian.txt` do artefato, só informativos.

## Hospedagem e segunda execução (R17-2)

- O `ModuleHost` chama `load()` no módulo depois do `mainUi()`, como o `systemsettings` (o `kcm_fonts` usa `engine()` em `load()`): o `kcm_kscreen` só monta o modelo das saídas em `load()`; sem a chamada a página Tela abria vazia.
- A segunda execução ativa a janela com o token xdg-activation (`XDG_ACTIVATION_TOKEN`, repassado pelo `KDBusService`) por `KWindowSystem`. De um terminal não há token (o compositor do Wayland pode só pedir atenção); de um lançador (menu, `StartupNotify=true`) há.
