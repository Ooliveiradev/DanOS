# Configurações do DanOS: mapa de páginas e requisito RF26

Mapa do app de Configurações do DanOS (ADR 0005). Para cada página: o que o app Configurações do Windows mostra (**só conteúdo funcional**, sem texto, ícone, cor ou layout copiado), como o DanOS cumpre **sem terminal** (RF26) e qual issue entrega. Os nomes de grupos e páginas são **descritivos e provisórios**: nome final é pendência do dono (ADR 0005).

## Como ler
- **Motor** é o que já faz a coisa no sistema. A página só chama o motor e nunca duplica a lógica dele.
- **Caminho** é a técnica provisória da página, decidida por página depois do spike CF21 (ADR 0006, aceito em 2026-12-18: hospedar por KCMUtils é o padrão): **KCM** (hospedar o módulo do Plasma, se ele for QML e carregar no shell), **própria** (QML nosso falando com o motor) ou **a confirmar**.
- **"QtWidgets [V]"** nas tabelas significa: o plugin está em `systemsettings_qwidgets/` (**[V]**, no `Contents-amd64`); que ele seja de fato QtWidgets e não hospede no shell é **[NV]** até o spike CF21.
- **[V]** verificado no arquivo do Ubuntu `resolute` (índices `Packages` e `Contents-amd64`, 2026-12-17). **[NV]** não verificado. A lista do que o Windows 11 mostra foi escrita de memória do autor e **[NV]** contra a versão atual do Windows; o dono confere.
- Ação que pede administrador passa por `polkit` (janela de senha do sistema), nunca por terminal.

## Estrutura de grupos (barra lateral agrupada, estilo B, decidido; nomes provisórios)
| Grupo | Páginas |
|---|---|
| Conectividade | Rede e Internet, Bluetooth e dispositivos |
| Pessoal | Aparência, Painel e Dock, Aplicativos, Contas, Hora e idioma, Acessibilidade, Privacidade e segurança |
| Sistema | Sistema (Tela, Som, Notificações, Armazenamento, Multitarefa, Recuperação), Energia e bateria, Atualização, Snapshots, Sobre |

O dono decidiu manter a barra lateral agrupada; a página inicial de cartões do Windows 11 não entra.

## Conectividade

### Rede e Internet (CF28)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Estado da conexão e propriedades da rede ativa | Lista a conexão ativa com IP, gateway, DNS e tipo | NetworkManager (D-Bus), `libkf6networkmanagerqt` **[V]** | própria |
| Wi-Fi: ligar, listar redes, conectar com senha, redes conhecidas, esquecer rede, endereço MAC aleatório, rede limitada (medida) | Página lista, conecta, esquece; opções por conexão | NetworkManager | própria |
| Ethernet: estado, IP fixo ou automático, DNS | Editor de IPv4/IPv6 e DNS por conexão | NetworkManager | própria |
| VPN: adicionar, conectar, desconectar, remover | Importar perfil (OpenVPN, WireGuard) e conectar | NetworkManager; plugins de VPN **[NV]** | própria |
| Modo avião | Interruptor de rádios (Wi-Fi e Bluetooth) | NetworkManager (`WirelessEnabled`) e `rfkill` via serviço | própria |
| Ponto de acesso móvel | Criar hotspot com nome e senha | NetworkManager (modo AP) | própria, se o hardware permitir **[NV]** |
| Proxy: automático, manual, exceções | Campos de proxy do sistema | configuração do KDE (`kcm_proxy`, QtWidgets **[V]**) e variáveis do ambiente | própria |
| Ferramentas: uso de dados, redefinir rede | Esquecer todas as conexões, com confirmação | NetworkManager | própria |

### Bluetooth e dispositivos (CF29)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Bluetooth: ligar, buscar, parear, conectar, remover | Lista de dispositivos pareados e descoberta | BlueZ (`libkf6bluezqt` **[V]**; `kcm_bluetooth` existe **[V]**, QML provável **[NV]**) | KCM ou própria |
| Impressoras e scanners: adicionar, padrão, remover, fila | Adicionar e gerenciar impressoras | CUPS; `kcm_printer_manager` existe **[V]** | KCM ou própria |
| Mouse: botão principal, velocidade, rolagem | Opções do ponteiro | `kcm_mouse` **[V]** | KCM |
| Touchpad: ligar, toque para clicar, rolagem, gestos | Opções do touchpad | API D-Bus do KWin (`org.kde.KWin.InputDevice`) **[V]**; `kcm_touchpad` existe **[V]** mas não carrega no app | própria (CF37) |
| Teclado e digitação: repetição, atalhos | Repetição de teclas e atalhos | `kcm_keyboard`, `kcm_keys` **[V]** | KCM |
| Caneta e tablet, tela de toque | Opções de tablet e toque | `kcm_tablet`, `kcm_touchscreen` **[V]** | KCM |
| Controles de jogo | Calibrar e testar | `kcm_gamecontroller` **[V]** | KCM |
| USB e armazenamento removível: ação ao conectar (reprodução automática) | Ação por tipo de dispositivo | `kcm_solid_actions` (QtWidgets **[V]**) | própria (CF38) |
| Armazenamento removível: montar automaticamente | Interruptores de montagem ao conectar e ao entrar na sessão | `kcm_device_automounter` (em `systemsettings_qwidgets/` **[V]**; QML **[NV]**, sonda no CF39) | catálogo se for QML, senão própria (CF39) |
| Scanners | Lista de scanners e atalho para digitalizar | SANE (`libsane1`, `sane-airscan`) **[V]** | própria (CF40) |
| Câmeras e privacidade da câmera | Lista de câmeras; permissão de câmera por aplicativo (portal) | PipeWire e `org.freedesktop.portal.Camera` **[V]**; armazenamento da permissão **[NV]** | própria (CF40) |

**Estado após o CF29 (#156, R14-2).** Sonda no contêiner `ubuntu:26.04` com `bluedevil`, `print-manager` e `plasma-desktop` de `resolute` (job `settings`, teste `devicehost`):

| Página (id) | Módulo | Carrega no app? | Estado no app |
|---|---|---|---|
| Bluetooth (`bluetooth`) | `kcm_bluetooth` | sim | pronta |
| Impressoras (`printers`) | `kcm_printer_manager` | sim | pronta |
| Mouse (`mouse`) | `kcm_mouse` | sim | pronta |
| Touchpad (`touchpad`) | `kcm_touchpad` | **não** (`not-a-qml-kcm`: é um `KCModule` que embrulha o QML) | indisponível, com a razão |
| Teclado (`keyboard`) | `kcm_keyboard` | sim | pronta |
| Atalhos de teclado (`shortcuts`) | `kcm_keys` | sim | pronta |
| Mesa digitalizadora (`tablet`) | `kcm_tablet` | sim | pronta |
| Tela de toque (`touchscreen`) | `kcm_touchscreen` | sim | pronta |
| Controles de jogo (`game-controllers`) | `kcm_gamecontroller` | sim | pronta |
| Ações dos dispositivos (`device-actions`) | `kcm_solid_actions` | **não** (QtWidgets, `systemsettings_qwidgets`) | indisponível, com a razão |

Ficam fora desta entrega, com issue própria: o Touchpad (CF37), as Ações dos dispositivos (CF38), `kcm_device_automounter` (CF39) e scanners e câmeras (CF40). "Carrega" quer dizer que o `ModuleHost` cria a página sem erro em `offscreen`; **o funcionamento com hardware real é [a confirmar]**. Sem o pacote do módulo a página mostra "O módulo desta página não está instalado" (o `.deb` do app só recomenda `bluedevil`, `bluez`, `print-manager`, `cups` e `plasma-desktop`). Sem o BlueZ (`org.bluez` no barramento do sistema) a página do Bluetooth fica indisponível com "O serviço Bluetooth (BlueZ) não está em execução"; sem o CUPS (soquete `/run/cups/cups.sock`) as Impressoras mostram "O serviço de impressão (CUPS) não está em execução" (`needs` do catálogo, sondas só de leitura). Com o BlueZ rodando e sem adaptador, quem mostra "nenhum adaptador" é o próprio KCM (**[a confirmar]**, texto do KDE). Se o BlueZ só sobe com um adaptador presente, a página fica indisponível até lá (**[a confirmar]**).

**Pacotes da ISO, tamanho e rede (RNF02, RF34).** `bluedevil` (módulo Bluetooth e applet), `print-manager` (módulo Impressoras e applet) e `cups` (servidor de impressão que o `print-manager` usa) já vêm na ISO base do Kubuntu; a lista `desktop.list.chroot` só os declara, e o `bluez` já estava nela. Medido no artefato `danos-iso` do `build-iso` do PR contra o da `main` (mesmo tamanho de lista: 2293 pacotes; `Tamanho da ISO` 3,27 GiB nos dois, limite 3,5 GiB): o PR não acrescenta pacote. O que a build faz de novo é atualizar esses pacotes (e dependências: `cups-*`, `bluez-*`, `libcups2t64`) para a versão do arquivo do `resolute`. O `cupsd` do Ubuntu é compilado com `--disable-browsing`: `cupsd.conf` escuta só em `localhost:631` e em `/run/cups/cups.sock`, com `Browsing No`. O que **não** era local é o `cups-browsed` (Recomendado pelo `cups-daemon`), que descobre impressoras da rede por mDNS e cria filas sozinho; ele subia no boot da ISO do PR. O hook `0140-cups-so-local` o **mascara** e reprova a build se o `cupsd.conf` da base passar a escutar fora da máquina ou a ligar o `Browsing`. Impressora de rede continua possível, adicionada por endereço na página Impressoras; quem quiser a descoberta automática faz `systemctl unmask cups-browsed`. **Decisão do dono (pendente):** manter a descoberta de impressoras na rede desligada por padrão (assumido aqui por RF34 e RNF06).

**Roteiro do dono (hardware real, não executado).** Abrir `danos-settings --page <id>` e conferir, marcando "não executado" até haver o aparelho:
1. `bluetooth`: ligar o Bluetooth, buscar, parear um fone ou celular (PIN ou confirmação aparece na página), conectar, remover e ver sair da lista (RF26-11). Sem adaptador, conferir a mensagem do módulo.
2. `printers`: adicionar uma impressora (pedido de senha pelo `polkit`, sem terminal), defini-la como padrão, ver a fila e remover (RF26-12). Com o `cups` parado, conferir a mensagem do módulo.
3. `mouse`: mudar a velocidade do ponteiro e a rolagem, fechar e reabrir o app, e confirmar o valor por outra leitura (arquivo `kcminputrc` do usuário; o grupo exato é **[a confirmar]**), RF26-13.
4. `touchpad`: **página indisponível** até o CF37 (página própria sobre a API do KWin); a rolagem e o toque para clicar, até lá, só pelo `systemsettings`. Roteiro do CF37: ligar e desligar o toque para clicar, a rolagem natural, a de dois dedos e a velocidade, fechar e reabrir o app e conferir que valem (RF26-13, RF26-36).
5. `keyboard`, `shortcuts`, `tablet`, `touchscreen`, `game-controllers`: abrir cada uma e conferir que o módulo mostra os controles; teclado completo (Tab, setas, Enter).

## Pessoal

### Aparência (CF24; CF10, CF12 a CF15)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Tema: claro, escuro | Dois cartões com prévia | `danos-appearance dark\|light` | KCM `kcm/appearance` (PR #128), reaproveitado |
| Cor de destaque, transparência | 5 cores de destaque; vidro fosco liga e desliga; intensidade em 3 níveis | `danos-appearance accent`, `blur`, `blur-strength` (CF10) | idem |
| Plano de fundo (imagem, cor, apresentação) | Escolher imagem e modo | `kcm_wallpaper` **[V]** | KCM |
| Temas de cores, tela de bloqueio, fontes, ícones, cursor | Atalhos e módulos do Plasma | `kcm_colors`, `kcm_fonts`, `kcm_icons`, `kcm_cursortheme`, `kcm_screenlocker`, `kcm_splashscreen` **[V]** | KCM |
| Desfazer rápido | Diálogo Manter/Reverter por 10 s | motor `AppearanceBackend` (#128) | idem |

### Painel e Dock (CF16, CF17)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Barra de tarefas: alinhamento, ocultar automaticamente, comportamentos | **Lado do painel e do dock: embaixo, topo, esquerda ou direita** (pedido do dono), tamanho, flutuante, ocultar | scripting do `plasmashell` **[NV]** | própria (não há KCM de painel **[V]**) |
| Início, ícones da bandeja | Layouts predefinidos com prévia e Reverter (CF17) | idem | própria |

### Aplicativos (CF30)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Aplicativos instalados: lista, tamanho, desinstalar | Lista de pacotes `.deb` com ícone e Flatpak; desinstalar com `polkit` | PackageKit (`.deb`) **[NV]**, `flatpak` | própria |
| Aplicativos padrão por tipo de arquivo e por protocolo | Navegador, e-mail, arquivos, terminal e tipos de arquivo | `kcm_componentchooser`, `kcm_filetypes` (QtWidgets **[V]**) | KCM ou própria |
| Aplicativos de inicialização | Ligar e desligar o que inicia com a sessão | `kcm_autostart` **[V]** | KCM |
| Permissões e recursos opcionais | Permissões de aplicativos Flatpak | `kcm_app-permissions` **[V]** | KCM |

### Contas (CF31)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Suas informações: nome, foto | Nome de exibição e foto | AccountsService **[NV]**; `kcm_users` **[V]** | KCM |
| Opções de entrada: senha, entrada automática | Trocar senha; login automático ligado ou desligado | `kcm_users`, `kcm_sddm` **[V]** | KCM ou própria |
| Outros usuários: adicionar, remover, tipo (administrador ou padrão) | Criar e remover usuário, tipo de conta, com `polkit` | AccountsService **[NV]** | KCM ou própria |
| E-mail e contas online | Contas online do KDE | `kcm_kaccounts` **[V]** | KCM |
| Bloqueio e tempo ocioso | Bloquear a tela, tempo, ao despertar | `kcm_screenlocker` **[V]** | KCM |

**Estado após o CF31 (#158, R20-1, parcial).** Os três módulos do caminho preferido da issue (`kcm_users`, `kcm_sddm`, `kcm_kaccounts`) carregam e foram **hospedados** (ADR 0006), sem página própria. O CI os carrega no contêiner `ubuntu:26.04` (job `settings`, teste `accountshost`) com o barramento do **sistema**, o `accounts-daemon`, o `polkitd` e o helper do KAuth **reais**, e roda o teste como **usuário comum** (`alice`, UID 1001), nunca como root.

| Página (id) | Módulo (pacote) | Carrega no app? | Resultado no contêiner |
|---|---|---|---|
| Usuários (`users`, grupo Pessoal) | `kcm_users` (`plasma-workspace`, `KQuickManagedConfigModule`, classe `KCMUser`, QML) | sim | Com o usuário do processo **listado** no AccountsService: abre sem erro de QML e sem mudança pendente, lista os usuários e troca a senha pelo serviço. Como **root**: 15 `TypeError` em `UserDetailsPage.qml` |
| Tela de login (`login-screen`) | `kcm_sddm` (`kde-config-sddm`, QML, grava por helper do KAuth) | sim | Abre sem mensagem e sem mudança pendente; grava e remove o login automático pelo helper real (abaixo) |
| Contas online (`online-accounts`) | `kcm_kaccounts` (`kaccounts-integration`, QML) | sim | Abre sem mensagem, sem mudança pendente e **sem** botão Aplicar (o módulo grava na hora) |
| Bloqueio de tela | `kcm_screenlocker` (`kde-config-screenlocker`) | **não conferido** | pacote fora do contêiner e fora desta entrega (a linha "Bloqueio e tempo ocioso" do mapa acima fica para outra issue) |

- **Subpáginas dos módulos: o app passa a mostrá-las.** As tarefas das Contas ficam em subpáginas que o módulo empilha com `kcm.push()`: os detalhes do usuário (nome, foto, trocar a senha, tipo de conta, excluir) no `kcm_users`, que os abre já ao carregar, e o "Comportamento" (login automático) no `kcm_sddm`. O `ModuleHost` só mostrava o `mainUi()` (ADR 0006, item 7); agora repassa `pagePushed` e `pageRemoved` e a janela empilha e desempilha as subpáginas depois da principal, como o systemsettings. O teste `accountshost` confere, na janela real, que o `kcm_users` abre com os detalhes de `alice` e que o "Comportamento" do `kcm_sddm` entra e sai da pilha. Voltar pela janela (botão Voltar, Backspace) devolve a subpágina ao módulo (`takeLast` do KCMUtils, que a janela chama e o módulo não faz sozinho), para o `depth` e o próximo `kcm.pop()` ficarem em compasso com a pilha; o teste cobre os dois sentidos e o Ctrl+F com o foco dentro de uma subpágina. Vale para qualquer módulo hospedado que use subpáginas. Na captura offscreen do CI, o botão "Delete User…" fica desabilitado nos detalhes do próprio usuário. Ao trocar de página, o Kirigami registra avisos `TypeError` em `ColumnViewSeparator.qml` (código do Kirigami, sem efeito visto no teste) **[a confirmar]** na sessão real.
- **O spike errou a causa dos 14 `TypeError`.** A hipótese do ADR 0006 era a falta do AccountsService no barramento do sistema. O serviço já respondia (`ListCachedUsers` devolve `User1000` e `User1001`). A causa é o **usuário do processo**: o `kcm_users` mostra o usuário atual, e o `root` (UID 0) não consta na lista do AccountsService, então `UserDetailsPage.qml` abre sem usuário. Rodando como `alice` (listada), não há erro. Numa sessão real o usuário é sempre um usuário comum listado. A mensagem `net.reactivated.Fprint was not provided by any .service files` (leitor de digitais ausente) é só de depuração.
- **Login automático, ponta a ponta com o helper real.** O `kcm_sddm` não grava no processo do app: chama o helper `org.kde.kcontrol.kcmsddm` do KAuth (ativado pelo barramento do sistema, roda como root) depois do `polkit` (`org.kde.kcontrol.kcmsddm.save`). No teste, `alice` liga o login automático (usuário `alice`, sessão `plasma.desktop`) e o arquivo `/etc/sddm.conf.d/kde_settings.conf` passa a ter `[Autologin]` com `User=alice` e `Session=plasma.desktop`, lido **como texto puro** pelo teste, sem KConfig nem KAuth. Uma página nova (como abrir as Configurações outra vez) já mostra `alice`. Desligar tira o usuário: a leitura independente encontra `User` vazio na seção `[Autologin]`. No contêiner, uma regra do `polkit` (`/etc/polkit-1/rules.d/49-teste.rules`) libera só `alice` e só essas ações, porque não há agente de autenticação; numa sessão real o Plasma pede a senha de administrador (`auth_admin_keep`).
- **A página não executa como administrador.** O teste confere `geteuid() != 0` no processo que hospeda os módulos. Quem escreve em `/etc` é o helper do KAuth, depois do `polkit`, não o app.
- **Criar e remover usuário.** O teste chama `createUser` do módulo (o que o diálogo "Adicionar usuário" dele usa), com uma conta padrão `danosteste`; o AccountsService a cria e ela aparece na lista do módulo. `deleteUser` a remove e ela sai da lista. O modelo marca só o usuário do processo como atual (`isCurrentUser`), que é o que o módulo usa para não oferecer "Excluir" na própria conta.
- **Senha.** O teste chama `setPassword` do objeto de usuário do `kcm_users` (que manda o hash ao AccountsService) e espera `passwordSuccessfullyChanged`, a resposta do serviço. Nenhuma mensagem do Qt/KDE da chamada traz o texto da senha, e o script do CI procura o mesmo texto (sorteado por execução) no registro do teste e no do `accounts-daemon` e reprova se achar. **Limite honesto:** o serviço roda de verdade, não é simulado, e o registro do `polkitd` e do `dbus-daemon` não são capturados.
- **Aviso do login automático: não existe no módulo do KDE.** A issue pede o aviso de segurança em pt-BR antes de ligar. O `kcm_sddm` não o mostra, e o app hospeda a página inteira sem como acrescentar um aviso condicional ao botão dela. **Não fiz** um aviso fixo da página (texto e posição são decisão de design e de produto do dono). Opções: (A) aviso fixo no topo da página, sempre visível, sem tocar no módulo (a recomendação, é a menor mudança: um campo opcional `notice` do catálogo mostrado pelo shell, com texto provisório "Quem tiver acesso ao computador liga e entra sem digitar a senha"); (B) página própria sobre o arquivo do SDDM, que mostra o aviso ao ligar e só então grava (mais código; depende do contrato de página com backend do #192).
- **Critérios de aceite da issue ainda abertos.** Remover o usuário atual (recusa) e rebaixar o último administrador (recusa) são regras do `kcm_users` e do AccountsService **a confirmar** em sessão real: o CI prova que o módulo carrega, cria, lista, remove e troca senha, **não** que o módulo recusa essas duas operações com mensagem em pt-BR (a mensagem seria a do KDE, em inglês traduzido pelo catálogo dele). O teclado completo dentro dos módulos do KDE também fica a confirmar.
- **Contas online e RNF06.** A página abre sem criar conta nem conectar a nada: a lista vem vazia e o módulo só fala com o `signond` quando o usuário adiciona uma conta. Sem o `kaccounts-providers`, a lista de provedores (Nextcloud, Google, etc.) fica vazia. **Serviços que enviam dados ou sincronizam sozinhos (pendência do dono):** o `kaccounts-integration` em si não traz nenhum (o CI lista as unidades de systemd dos três pacotes e do `signond`: só `accounts-daemon.service`, sem `Listen*`); os serviços de conta (sincronizar contatos e agenda, arquivos do Google Drive ou do Nextcloud, calendário) vêm de **outros** pacotes (`kio-gdrive`, recursos do Akonadi, `kdeconnect` etc.) que não estão na ISO nem são recomendados por este PR. Se o dono incluir o `kaccounts-providers` ou um desses pacotes, cada serviço deve nascer **desligado** até o usuário ligar, ou a decisão de RNF06 precisa ser tomada por serviço. **Decisão do dono (pendente):** incluir o `kaccounts-providers`, que depende do Qt WebEngine (pacote grande: o `apt` o instala só com Recommends) e abre páginas de login dos provedores no navegador embutido, ou deixar só a lista vazia.
- **Outros usuários, foto e disposição.** O `kcm_users` traz foto, nome, e-mail, tipo de conta e as outras contas numa página só; a disposição por seções da issue ("Suas informações", "Opções de entrada", "Outros usuários") é a do módulo. O `kcm_sddm` mistura o login automático com o tema da tela de login e comandos de desligar/reiniciar do SDDM; a entrada "Tela de login" é provisória. **Decisões do dono:** foto de perfil (origem e recorte), disposição das seções, o texto do aviso e o nome da página do SDDM.

**Pacotes da ISO, tamanho e rede (RNF02, RF34).** Declarados em `desktop.list.chroot`: `accountsservice` (motor de usuários do `kcm_users`; Installed-Size 536 KiB), `kde-config-sddm` (`kcm_sddm` e o helper; 787 KiB) e `kaccounts-integration` (`kcm_kaccounts`; 520 KiB, mais `signond` e as bibliotecas dele). `kaccounts-providers` **não** entra (Qt WebEngine). **Rede:** nenhum dos três abre porta. `accountsservice` e o helper do SDDM são serviços de D-Bus do **sistema** (`Type=dbus`, sem `Listen*`); o `signond` e o `kaccounts` ficam no barramento de **sessão**; nenhum acessa a rede antes de o usuário adicionar uma conta. Tamanho medido: ver o corpo do PR (artefato do `build-iso`).

**Roteiro do dono (sessão real, não executado).** (1) `danos-settings --page users`: abrir como o usuário da sessão e conferir nome e foto; trocar a senha e entrar de novo com a nova; criar um usuário de teste (aparece na lista e na tela de login) e removê-lo; tentar remover o próprio usuário e tentar tirar o tipo administrador do único administrador (ver se o módulo recusa e com que mensagem). (2) `--page login-screen`: ligar o login automático, **reiniciar** e ver o desktop abrir sem senha; desligar e reiniciar e ver a tela de login. (3) `--page online-accounts`: abrir sem nenhuma conta e sem conexão de rede; (com o `kaccounts-providers`) adicionar e remover uma conta de teste.

### Hora e idioma (CF32)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Data e hora: automática, fuso, formato | Hora por rede (NTP) ligada ou desligada, fuso, 12 ou 24 h | `timedated` (D-Bus) **[NV]**; `kcm_clock` é QtWidgets **[V]** | própria (indisponível até o contrato de página com backend, #192) |
| Idioma e região: idioma de exibição, idiomas preferidos, formatos regionais | Idioma do sistema (pt-BR, en-US), formatos | `kcm_regionandlang` (QML **[V]**, grava `plasma-localerc`) | KCM (hospedado) |
| Digitação: layouts, atalhos de troca | Adicionar e remover layouts de teclado | `kcm_keyboard` (QML **[V]**) | KCM (hospedado, CF29) |

**Estado após o CF32 (#159, R19-2).** Sonda nas fontes do Plasma/6.6 (`plasma-desktop` e `plasma-workspace`); o CI carrega os módulos no contêiner `ubuntu:26.04` (job `settings`, teste `timehost`). Pacotes: `plasma-desktop` e `plasma-workspace` vêm com o `kde-plasma-desktop` da lista `desktop.list.chroot` e já estão no `Recommends` do app; **este PR não acrescenta pacote nem porta de rede**, então o tamanho da ISO (limite 3,5 GiB) e a lista de portas não mudam.

| Página (id) | Módulo (pacote) | Carrega no app? | Estado no app |
|---|---|---|---|
| Data e hora (`date-time`, grupo Pessoal) | `kcm_clock` (`plasma-desktop`, `systemsettings_qwidgets/`) | **não** (QtWidgets, `not-a-qml-kcm`) | indisponível, com a razão "Este módulo ainda usa uma interface antiga e não tem página neste app" |
| Idioma e região (`language-region`, grupo Pessoal) | `kcm_regionandlang` (`plasma-workspace`, `KQuickManagedConfigModule`, QML) | sim | pronta |
| Teclado (`keyboard`, grupo Conectividade, CF29) | `kcm_keyboard` (`plasma-desktop`, `KQuickManagedConfigModule`) | sim | pronta; ganha as opções de busca "Adicionar um layout de teclado" e "Atalho para trocar o layout" |

- **Data, hora e fuso: indisponível por enquanto.** O `kcm_clock` não hospeda (ADR 0006). A página própria sobre `org.freedesktop.timedate1` (`SetTime`, `SetTimezone`, `SetNTP`, `polkit`, sem terminal) depende do **contrato de página com backend C++** que o PR #192 (CF33, escala de texto) introduz e que ainda não está na `main`. Quando ele entrar, a página própria vira a issue sugerida abaixo e a entrada `date-time` do catálogo troca `source` de `kcm` para `qml`. Até lá o app não muda fuso nem hora automática (RF26-25 fica aberto).
- **Issue sugerida (a abrir pelo dono): "CF32b: página própria Data e hora sobre `timedated`".** Escopo: fuso (lista de fusos, `SetTimezone`), hora automática (`SetNTP(true)`, só chama o `timedated`; nenhum servidor é acessado pela página), hora manual (`SetTime`, só com a hora automática desligada), formato 12 ou 24 h, tudo com `polkit` e sem terminal (RF26-25). Testes no CI com um serviço `org.freedesktop.timedate1` simulado no barramento de sessão (o backend recebe o nome do barramento por injeção). Critérios: o fuso `America/Sao_Paulo` grava e é relido igual; ligar a hora automática chama `SetNTP(true)` e mostra o estado devolvido; busca pt-BR e en-US (as entradas já estão no catálogo). **Dependência: #192 na `main`.**
- **Idioma: o módulo grava em `plasma-localerc`, não no `localed`.** A issue prevê "própria sobre `localed` e `KConfig`" só se o módulo não carregasse. Como o `kcm_regionandlang` carrega, ele é hospedado e grava na configuração do usuário (`KConfig`) e, quando o locale não existe, usa o `localegenhelper` do Plasma (`plasma-workspace`) **[NV]**. Quais idiomas ele lista e como mostra um idioma sem locale ou sem pacote (RF desta issue: desabilitado com a razão) é comportamento do módulo do KDE **[a confirmar]**. O aviso de nova sessão é o `InlineMessage` do próprio módulo ("Changes will take effect the next time you log in."), mostrado quando ele emite `takeEffectNextTime` depois de aplicar; o botão dele é **"Reiniciar agora"** (`reboot()` chama `promptReboot` em `org.kde.LogoutPrompt` no barramento de sessão: pede o diálogo de reiniciar do Plasma, não encerra só a sessão). Fonte: `plasma-workspace` (`kcms/region_language`), ramo master, conferida na revisão do PR. Também **[a confirmar]** em sessão real: o comportamento com pacote de idioma ausente. O teste `timehost` do CI prova que o módulo abre sem mudança pendente, que Aplicar grava (unidade binária no `kdeglobals` de um HOME temporário) e que o aviso não quebra o app; não troca o idioma. Decisão do dono: manter o módulo do KDE (assumido) ou fazer uma página própria sobre o `localed`.
- **Teclado:** o `kcm_keyboard` já é hospedado desde o CF29. Adicionar e remover layouts e trocar o atalho é feito no módulo; o teste do CI só prova que ele carrega.

**Roteiro do dono (hardware e sessão reais, não executado).** Abrir `danos-settings --page language-region`: trocar o idioma para pt-BR ou en-US, aplicar, conferir o aviso de nova sessão, sair e entrar e ver o idioma mudar (RF26-26); abrir `--page keyboard`: adicionar o layout ABNT2, ver o layout na lista, removê-lo e ver sair (RF26-27); abrir `--page date-time` e conferir a mensagem de indisponível (RF26-25 fica para a issue sugerida).
### Acessibilidade (CF33)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Visão: tamanho do texto, tamanho do cursor, contraste, lupa, leitor de tela | Escala de fonte, cursor, lupa e zoom, tema de alto contraste, interruptor do Orca | KWin (zoom), `kcm_fonts`, `kcm_cursortheme`, Orca **[NV]** | própria |
| Efeitos visuais, animações | Reduzir animações | KWin (`kcm_animations` **[V]**) | KCM |
| Audição: áudio mono, avisos visuais | Áudio mono e aviso visual do sistema | PipeWire; `kcm_access` **[V]** | KCM ou própria |
| Interação: teclas de aderência e filtro, mouse por teclado | Teclas de aderência, lentas e filtro | `kcm_access` **[V]** | KCM |

**Estado após o CF33 (#160, R15-2).** Sonda nos pacotes `resolute` (Plasma 6.6; Contents-amd64 de 2026-12-19) e nas fontes do Plasma/6.6: os seis módulos abaixo existem e são KCM QML. O CI os carrega no contêiner `ubuntu:26.04` (job `settings`, teste `accesshost`). "Carrega" quer dizer que o `ModuleHost` cria a página sem erro em `offscreen`; **o funcionamento em Plasma real, com Orca, KWin e hardware, é [a confirmar]** (roteiro em `docs/roteiro-acessibilidade.md`). As seis são páginas do grupo **Pessoal**, depois da Aparência; a página inicial continua a Aparência.

| Página (id) | Módulo (pacote) | O que cobre | Serviço (`needs`) |
|---|---|---|---|
| Acessibilidade (`accessibility`) | `kcm_access` (`plasma-desktop`) | Zoom e lupa, aviso do sistema e alerta visual, teclas de aderência, lentas e filtro, mouse pelo teclado, leitor de tela (Orca), correção para daltonismo, inverter cores, achar o ponteiro | nenhum |
| Tamanho do texto (`text-size`) | **própria** (QML com backend C++ `text-scale`, ADR 0006 adendo CF33) | Escala do texto em % (100 a 225% em passos de 25%, decisão do dono), prévia, Aplicar e Manter/Reverter; grava o tamanho das fontes por papel no `kdeglobals` | nenhum |
| Tamanho do cursor (`cursor-size`) | `kcm_cursortheme` (`plasma-workspace`) | Tema e tamanho do cursor | nenhum |
| Contraste e cores (`contrast`) | `kcm_colors` (`plasma-workspace`) | Esquema de cores (claro, escuro e os do sistema) | nenhum |
| Animações (`reduce-motion`) | `kcm_animations` (`kwin-common`) | Velocidade das animações e desligá-las | `compositor` (KWin) |
| Teclado de tela (`on-screen-keyboard`) | `kcm_virtualkeyboard` (`kwin-common`) | Escolher o teclado mostrado na tela | `compositor` (KWin) |

- **Por que `accessibility` não declara o Orca em `needs`.** `needs` torna a página inteira indisponível. A página tem outras seções (zoom, teclado, mouse) que valem sem o Orca, e o próprio `kcm_access` mostra "O leitor de tela Orca não está instalado" na seção Leitor de tela e esconde o interruptor e o botão (`orcaInstalled()`, `orca --version`). O teste `accesshost` prova os dois lados: sem `orca` no `PATH` o módulo diz que não está instalado; com um `orca` e um `gsettings` falsos, `launchOrcaConfiguration()` liga `org.gnome.desktop.a11y.applications screen-reader-enabled` e chama `orca --setup`. O app nunca instala pacote: o Orca vem na ISO (`desktop.list.chroot`) e o `.deb` só o recomenda.
- **Ainda sem página:** áudio mono (não há no `kcm_access` nem no `kcm_pulseaudio` do Plasma 6.6 **[NV]**: precisa de motor PipeWire/WirePlumber, a decidir), esquema de alto contraste do DanOS (decisão de design do dono, fora de escopo da issue; a página usa os esquemas que existirem), legendas, controle ocular e reconhecimento de voz (fora de escopo).
- **Tamanho do texto em porcentagem (RF26-28) e Manter/Reverter: entregue no R18-1.** O `kcm_fonts` do Plasma 6.6 não tem escala em %, e `forceFontDPI` (arquivo `kcmfonts`, só X11) e `forceFontDPIWayland` (removida no 6.0) não valem no Wayland; a página própria escala o tamanho de cada fonte por papel no `kdeglobals` e avisa os aplicativos (`refreshFonts`). Evidência, decisões do dono e o reteste no Plasma Wayland real: `docs/roteiro-acessibilidade.md`. Família e tamanho por papel seguem no módulo Fontes do `systemsettings`.
- **Teclado e nomes acessíveis:** a barra lateral e os botões Aplicar, Restaurar e Padrões do app têm `Accessible.name` e entram na ordem do Tab. O teste `accesshost` leva o foco só pelo teclado da barra lateral até dentro da página do `kcm_access` e de volta (Esc). Os controles **dentro** dos módulos do KDE não são do app: o teste os audita e **lista no log** como **candidatos** os que o Tab alcança e a heurística não nomeou (relatório, não reprovação; não é defeito confirmado).

**Pacote `orca` na ISO: declarado, sem acréscimo.** Justificativa: RF26-29 pede o interruptor do leitor de tela e o `kcm_access` só o mostra com o Orca instalado; sem ele o usuário precisaria do terminal (RF26). **Medido** nos artefatos do `build-iso` do PR (run 50551065217) contra a `main` (05548dc): 2293 pacotes antes e depois, `Tamanho da ISO` 3,27 GiB nos dois (limite 3,5 GiB), porque a ISO base do Kubuntu já traz o `orca` (e o `speech-dispatcher`); a lista `desktop.list.chroot` só o declara, e a build o atualiza de 50.2 para 50.3. **Rede:** o Orca não escuta porta nenhuma. O `speech-dispatcher` fala por soquete Unix em `$XDG_RUNTIME_DIR` (`CommunicationMethod "unix_socket"`); o modo `inet_socket` abriria a porta TCP 6560. O hook `0150-speechd-so-local` confere o `speechd.conf` da base e derruba a build se ele passar a usar `inet_socket` (rodou na build do PR e passou; teste bats `tests/iso/speechd-local.bats`).
### Privacidade e segurança (CF18, CF34)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Diagnóstico e comentários (telemetria) | Estado real de cada coletor e "Desligar tudo" (RF18) | `kcm_feedback` **[V]**, `kcm_whoopsie` **[V]** (módulo Qt 5, não hospedável) e arquivo declarativo (CF18) | própria |
| Permissões: localização, câmera, microfone, arquivos, etc. | Permissões dos aplicativos Flatpak e acesso à câmera e ao microfone | `kcm_app-permissions` **[V]**, portais **[NV]** | KCM ou própria |
| Histórico de atividades e arquivos recentes | Ligar e apagar o histórico | `kcm_recentFiles` (QtWidgets **[V]**), `kcm_activities` **[V]** | própria |
| Segurança: firewall, criptografia de dispositivo, tela de bloqueio | Firewall liga e desliga; estado do LUKS somente leitura; bloqueio de tela | `plasma-firewall` (`kcm_firewall`) **[V]**; `cryptsetup` só leitura **[NV]** | KCM ou própria |

**Estado (CF18, #142, [R21-2] e [R23-1]):** o grupo **Privacidade e segurança** do app (`privacy`) tem duas páginas: **Privacidade** (própria, `ui/pages/PrivacyPage.qml`, com o backend C++ `PrivacyBackend` pelo contrato do PR #192) e **Feedback de uso** (`feedback`, o `kcm_feedback` do KUserFeedback hospedado pelo `ModuleHost`; decisão do dono: mostrar a coleta desligada, não esconder). A Privacidade lista os oito coletores de `settings/data/coletores.json` (lido por C++ do recurso do app, sem `QML_XHR_ALLOW_FILE_READ`), o padrão da imagem e o **estado real** de cada um (ligado, desligado, não instalado ou desconhecido; falha de leitura é sempre "Desconhecido", nunca "Desligado"). O **"Desligar tudo"** avisa antes, desliga com a conta do usuário o que não precisa de administrador e usa uma ação polkit separada (`org.danos.settings.privacy.disable-collectors`, `auth_admin_keep`, auxiliar `danos-privacy-disable` sem argumentos) para o resto, e mostra o resultado por coletor. Na ISO, o hook `0170-coletores-desligados` desliga cada coletor e reprova a build se algum ficar ligado. O `kcm_whoopsie` é Qt 5 e não carrega: sem página. Firewall, bloqueio de tela, permissões e criptografia (#161) entram neste mesmo grupo. Verificação, padrões, auxiliar, limites e roteiro: `docs/privacidade-coletores.md`.

## Sistema

### Sistema: Tela, Som, Notificações (CF25)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Tela: resolução, escala, orientação, taxa de atualização, vários monitores, brilho, luz noturna | Disposição e escala por monitor; luz noturna | KWin/KScreen (`kcm_kscreen`, `kcm_nightlight` **[V]**) | KCM |
| Som: saída e entrada, volume, volume por aplicativo, mono | Dispositivo padrão e volumes | PipeWire (`kcm_pulseaudio` **[V]**) | KCM |
| Notificações: ligar, por aplicativo, não incomodar | Por aplicativo e modo Não perturbe | `kcm_notifications` **[V]** | KCM |

**Estado (CF25, #152, [R14-1]):** as três linhas são três páginas do grupo Sistema do app (`display`, `sound`, `notifications`), todas KCM hospedado (ADR 0006): o spike provou que `kcm_kscreen` (pacote `kscreen`), `kcm_pulseaudio` (`plasma-pa`) e `kcm_notifications` (`plasma-workspace`) carregam pelo `ModuleHost`, e o CI repete a carga dos três plugins reais no contêiner. **A confirmar** (sem compositor, PipeWire nem monitor no CI): que cada página funciona com serviços reais, e o volume por aplicativo. Sem o serviço (PipeWire para o Som, KWin para a Tela) a página fica indisponível com o motivo; sem o pacote do módulo, indisponível com "módulo não instalado". Roteiro com hardware real: `docs/roteiro-sistema-tela-som-notificacoes.md`.

**Luz noturna e prazo do desfazer (#152, [R24-5]; defeitos D1 e D2 do teste na VM com 3D, Plasma 6.6.6 Wayland).** A VM mostrou que a luz noturna **não** está no `kcm_kscreen`. Ela é o `kcm_nightlight` (pacote `plasma-workspace`, módulo QML feito com `kcmutils_add_qml_kcm`, `X-KDE-System-Settings-Parent-Category` `display`: no `systemsettings` é filha de Tela). O ADR 0006 hospeda um módulo por página e o `ModuleHost` não junta dois módulos numa página, então a luz noturna virou uma **subpágina de Tela**: a página `night-light` do catálogo tem `"parent": "display"`, fica fora da barra lateral e abre por um atalho "Luz noturna" na faixa no alto da página Tela (na subpágina, a faixa traz o botão que volta a Tela, e a barra lateral continua marcando Tela). Tem `needs: compositor` (sem KWin, indisponível com o mesmo motivo da Tela). **Decisão do dono (2026-12-21):** a luz noturna fica dentro de Tela, como no Windows, e não como página própria da barra lateral; o ADR 0006 (um módulo por página) impede pôr os dois KCMs na mesma tela, por isso o acesso é pelo atalho e a subpágina abre o módulo `kcm_nightlight`. A busca e o `--page night-light` abrem a subpágina direto. O `kcm_nighttime` ("Ciclo dia-noite") é outro módulo (horários do dia e da noite, parente `regionalsettings`) e fica de fora. A busca leva `luz noturna`, `filtro de luz azul`, `night light` e `blue light` à página e `ligar a luz noturna`, `pôr do sol` e `temperatura de cor` (e os termos em inglês) às opções, todas **a confirmar** (sem âncora). O teste `systemhost` carrega o plugin real, liga a luz noturna pelo módulo e confere `[NightColor] Active=true` no `kwinrc` numa leitura nova. **Prazo do Manter/Reverter:** a Tela usa o diálogo do próprio `kcm_kscreen`, que espera **15 s** (prazo fixo do KDE, medido na VM: "Will revert to previous configuration in 14 seconds"). A Aparência usa o diálogo do DanOS, com **10 s** (`AppearanceBackend::kUndoTimeoutMs`). O app não altera o módulo do KDE, então a Tela fica com 15 s.
### Sistema: Armazenamento, Multitarefa, Recuperação (CF26)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Armazenamento: uso por disco e por categoria, limpeza de temporários | Uso por montagem, esvaziar lixeira e cache do usuário | `statvfs`/UDisks2 **[NV]**; lixeira do KIO | própria |
| Multitarefa: áreas de trabalho, encaixe de janelas, alternar janelas | Áreas de trabalho virtuais, bordas e alternador | `kcm_kwin_virtualdesktops`, `kcm_kwintabbox`, `kcm_kwinscreenedges` **[V]** | KCM |
| Recuperação: redefinir, inicialização avançada | Atalho para Snapshots (CF19) e instruções de recuperação do instalador | CF19, D8 | própria |
| Para desenvolvedores | Ambiente de desenvolvimento: instalar stacks sob demanda | `danos-dev` (RF23) | própria |
| Área de transferência (histórico) | Histórico do Klipper | **a confirmar** (não há KCM próprio **[NV]**) | a confirmar |

### Energia e bateria (CF27)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Modo de energia (desempenho, equilibrado, economia) | Perfil de energia | `power-profiles-daemon` ou equivalente **[NV]**, `powerdevil` **[V]** | KCM ou própria |
| Tela e suspensão: tempo ocioso | Desligar tela, suspender, na tomada e na bateria | `kcm_powerdevilprofilesconfig` **[V]** | KCM |
| Bateria: nível, saúde, uso, economia de bateria | Estado e histórico da bateria | UPower **[NV]**; `kcm_energyinfo` **[V]** | própria |
| Botões de energia e tampa | Ação ao fechar a tampa e ao apertar o botão | `kcm_powerdevilprofilesconfig` | KCM |

**Estado após o CF27 (#154, R15-1; parcial, `Parte de #154`).** Sonda no contêiner `ubuntu:26.04` com `powerdevil` 4:6.6.7 e `kinfocenter` 4:6.6.7 de `resolute-updates` (e `power-profiles-daemon` 0.30, `upower` 1.91.1):

| Página (id) | Módulo | Pacote | QML? | Serviço (`needs`) | Estado no app |
|---|---|---|---|---|---|
| Energia (`power`) | `kcm_powerdevilprofilesconfig` | `powerdevil` | sim (`plasma/kcms/systemsettings`) | `powerdevil` | pronta |
| Bateria (`battery`) | `kcm_energyinfo` | `kinfocenter` | sim (só `KCMUtilsQuick`; mora em `plasma/kcms`, não em `systemsettings`) | `upower` | pronta |
| (fora) | `kcm_mobile_power` | `powerdevil` | do Plasma Mobile | | não registrado |

O `kcm_powerdevilprofilesconfig` cobre três das quatro linhas da tabela acima em um só módulo: por estado (na tomada, na bateria, bateria fraca) ele mostra o modo de energia a aplicar naquele estado (campo "Mudar para o modo de energia", que o módulo grava por estado e não troca na hora; some sozinho sem o `power-profiles-daemon`), o tempo para apagar a tela e para suspender, a ação ao fechar a tampa e ao apertar o botão de energia (esses dois só se o aparelho tem tampa ou botão), e tem aviso próprio para o serviço do PowerDevil não registrado (propriedades `powerManagementServiceRegistered` e `powerManagementServiceErrorReason`). O `kcm_energyinfo` mostra a bateria (nível, estado, capacidade) e o histórico. Como o `kcm_energyinfo` fica fora das duas pastas do `systemsettings`, o `ModuleHost` passou a procurar também em `plasma/kcms` (por último). A issue pedia "uma página só"; o app tem duas porque cada página hospeda um módulo (ADR 0006), uma ao lado da outra no grupo Sistema. **Nomes "Energia" e "Bateria" e a separação em duas páginas: decisão de design pendente do dono.**

**O que ficou de fora e por quê.**
- **`power-profiles-daemon` não é `needs`.** O modo de energia não tem módulo próprio: é um campo dentro do `kcm_powerdevilprofilesconfig`, que o esconde sozinho sem o serviço, e o resto da página (suspensão, tampa, botão) continua útil. Declarar o serviço como `needs` da página inteira a esconderia por causa de um campo. O serviço vem na ISO (já na lista base) e o `powerdevil` o recomenda; se o dono preferir o aviso "indisponível" também para o modo, é um nome a mais em `knownServices` e uma sonda (o `power-profiles-daemon` é ativável por D-Bus, como o BlueZ).
- **Modo de energia ativo e nível e saúde da bateria "coincidem com o simulado" (critérios da issue).** O app não tem código próprio nessas páginas, só hospeda o módulo do KDE: não há leitura nossa para comparar com um UPower simulado, e o `powerdevil` não roda no contêiner. Ficam **a confirmar** no notebook (roteiro, passos 1, 6 e 7). Se o dono quiser a leitura e o seletor próprios (plano B da issue), é uma página QML própria com D-Bus do UPower e do `power-profiles-daemon`, em issue separada.
- **"Sem bateria"** (VM, desktop): o texto é o do `kcm_energyinfo` e o `kcm_powerdevilprofilesconfig` só esconde as abas de bateria. **A confirmar** o texto exato (roteiro, passo 8). No contêiner (sem bateria nem UPower) o teste `powerhost` mostra avisos do próprio QML do KDE no log ("Cannot read property 'temperature' of null", em `kcm_energyinfo`, `main.qml:432`) e do Solid (UPower sem barramento do sistema); não derrubam a página e não vêm do app, mas a issue pede "nenhum erro" em VM sem bateria: **a confirmar** que o usuário não vê erro algum (roteiro, passo 8).
- Sensores, ventoinhas, limite de carga por fabricante e hibernação: fora de escopo da issue; o módulo do KDE pode mostrar o limite de carga e a hibernação conforme o hardware, e a página não os esconde nem os ativa.

**Serviços e sondas (`needs`).** `powerdevil` é o nome `org.kde.Solid.PowerManagement` no barramento de **sessão** (serviço da sessão do Plasma, unidade `plasma-powerdevil.service`; sem ele o que a página grava não tem efeito até o serviço subir) e `upower` é `org.freedesktop.UPower` no barramento do **sistema**, já com dono ou ativável por D-Bus (como o BlueZ). Sondas só de leitura, com limite de 1 s no total.

**Pacotes da ISO, tamanho e rede (RNF02, RF34).** `powerdevil`, `upower`, `power-profiles-daemon` e `kinfocenter` **já estão na ISO**: o manifesto do artefato `danos-iso` da `main` (build-iso 50527290540, 2293 pacotes, 3,27 GiB) lista `powerdevil` 4:6.6.6, `upower` 1.91.1, `power-profiles-daemon` 0.30-2 e `kinfocenter` 4:6.6.6; a lista `desktop.list.chroot` só os declara. Nenhum pacote novo, e a medição do PR (build-iso do próprio PR) fica registrada no corpo dele. **Porta de rede:** nenhum dos quatro abre porta. As unidades `upower.service` e `power-profiles-daemon.service` são `Type=dbus` sem `Listen*`, `plasma-powerdevil.service` é unidade de usuário `Type=dbus`, e o `ss -ltnup` do contêiner depois de instalar os quatro não lista soquete algum (os daemons não sobem no contêiner, então o que vale é a ausência de `Listen*` nas unidades).

**Roteiro do dono (notebook real, não executado):** `docs/roteiro-energia-bateria.md`.

### Atualização (CF35)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Verificar e instalar atualizações, estado, reinício necessário | Verificar e instalar atualizações do sistema e dos Flatpak, sem reinício forçado (RF35) | PackageKit **[NV]**, Flatpak, Discover (`kcm_updates` **[V]**) | própria |
| Histórico de atualizações | Lista do que foi instalado e quando | PackageKit **[NV]**, `/var/log/apt/history.log` (somente leitura) | própria |
| Opções avançadas: reinício, outros produtos | Automático ou manual | `kcm_updates` **[V]** | KCM ou própria |
| Pausar atualizações | Adiar por um período **[NV]** | própria | a confirmar |

**Estado após o CF35 (#162, R19-3; parcial, `Parte de #162`).** Sondas no contêiner `ubuntu:26.04` (CI, `kde-config-updates` e `plasma-discover` 6.6.7 de `resolute-updates`, `packagekit` 1.3.4, `update-notifier-common` 3.207.2; `plasma-discover`, `kde-config-updates` e `plasma-discover-backend-flatpak` estão em `universe`, `packagekit` em `main`):

| Página (id) | Origem | Pacote | Serviço (`needs`) | Estado no app |
|---|---|---|---|---|
| Atualizações (`updates`) | QML própria (`ui/UpdatesPage.qml`) | `plasma-discover` | nenhum (a própria página fica indisponível sem o Discover) | pronta: abre o Discover e mostra o aviso de reinício |
| Opções de atualização (`update-options`) | `kcm_updates` (QML, `plasma/kcms/systemsettings`) | `kde-config-updates` | `packagekit` | pronta: hospedada pelo `ModuleHost` |

**O que a fonte provou e o que decidiu.**
- **`kcm_updates` é só configuração.** O plugin tem 84 kB instalados, é um `KQuickManagedConfigModule` (liga `libkf6kcmutilsquick6`, como exige o ADR 0006), descrição "Configure software update behavior", e traz as chaves `RequiredNotificationInterval`, `UseOfflineUpdates` e `mandatoryRebootAfterUpdate` (palavras-chave do plugin: updates, offline, automatic). Não lista atualizações nem instala. Por isso ele virou a página **Opções de atualização**, com `needs: ["packagekit"]`, e não substitui a verificação.
- **Verificar e instalar estão no Discover**, que aceita `--mode update` (`plasma-discover --listmodes` no contêiner lista `Browsing`, `Installed`, `Search`, `Update`, `Sources`, `About`; o modo é aceito sem diferença de maiúsculas). O Discover usa o PackageKit (`libpackagekitqt6`; o `packagekit` traz `org.freedesktop.PackageKit.service`, ativável por D-Bus, e as políticas do polkit), e o `.desktop` dele é `Exec=plasma-discover %F`. A página nova só abre esse programa: o app nunca roda como administrador e não fala com o PackageKit, nem com `apt`, nem com Flatpak (RF35, RNF06, issue: "a página usa o mesmo motor").
- **Reinício necessário.** O `update-notifier-common` cria `/var/run/reboot-required` (`/usr/share/update-notifier/notify-reboot-required`, com os pacotes em `/var/run/reboot-required.pkgs`; o `update-motd-reboot-required` testa a existência). A página lê só a existência, ao abrir a página e ao voltar para a janela. O `update-notifier-common` (`main`) não vem das dependências do `kubuntu-desktop`: na base só chega de carona (o `plasma-distro-release-notifier` o exige e o `kubuntu-desktop` o recomenda), então a lista da ISO o declara; sem ele o aviso nunca aparece. **Nunca** reinicia, nunca pede reinício e não mexe no arquivo (testes `updatesbackend` e `updates`).
- **Histórico.** O `/var/log/apt/history.log` existe no contêiner com blocos `Start-Date`, `Commandline`, `Install`/`Upgrade`/`Reinstall` e `End-Date`. O histórico dentro do app **não** entra neste PR (fica em issue seguinte, com Flatpak). Na ISO o arquivo existe **vazio** (a build apaga os registros da própria instalação, para a ISO ser reprodutível: `docs/reproducibilidade.md`): a página deve tratar arquivo vazio, e também ausente, como "sem histórico".

**O que ficou de fora e por quê.** A issue pede verificar e instalar dentro do app, com progresso e resultado, motor PackageKit e Flatpak com simulação, histórico, "Reiniciar agora" com confirmação, snapshot antes e opção de pausar. A fonte mostra que um módulo do KDE pronto cobre só as opções; o resto exigiria uma camada própria sobre o PackageKit (D-Bus de sistema com polkit) e sobre o Flatpak, que é decisão de arquitetura e passa pelo dono. Fica **a decidir pelo dono (pendência no PR):** (1) manter o Discover como motor e tela de instalação (esta entrega) ou fazer a página própria com `UpdateBackend` (D-Bus do PackageKit; custo: um PR de ~2000 linhas e testes com PackageKit simulado, e dois lugares para atualizar); (2) o texto do aviso de reinício, o nome das páginas e a disposição; (3) se a página substitui o Discover como atalho (pergunta 11 do épico); (4) o botão "Reiniciar agora" (hoje não existe: o usuário reinicia pelo menu do sistema).

**Pacotes da ISO, tamanho e rede (RNF02, RF34).** `plasma-discover` já estava em `desktop.list.chroot`; `packagekit` (dependência do Discover) e `kde-config-updates` (84 kB; o `kubuntu-desktop` o lista entre as dependências) entram só como declaração. A medição do `build-iso` do próprio PR (pacotes e `Tamanho da ISO`, limite 3,5 GiB) fica registrada no corpo do PR. **Porta de rede:** a unidade do sistema `packagekit.service` é `Type=dbus` com `BusName=org.freedesktop.PackageKit` e sem `Listen*`, e o `ss -ltnup` do contêiner depois de instalar `packagekit`, `kde-config-updates` e `plasma-discover` não lista soquete algum (os daemons não sobem no contêiner, então o que vale é a ausência de `Listen*`). O `packagekit` também traz a unidade de **usuário** `pk-debconf-helper.socket`, lida na fonte (PackageKit, `backends/apt/pk-debconf-helper.socket.in`, 1.3.1 do Debian; **a conferir no `.deb` 1.3.4 da ISO**): `ListenStream=%t/pk-debconf-socket`, ou seja, um soquete **Unix** na pasta de execução do usuário (`XDG_RUNTIME_DIR`), sem porta de rede, e o serviço dela tem `RefuseManualStart=true`. Não afeta a lista de portas nem o RNF06; o `ss` do contêiner não a mostra porque a unidade de usuário não sobe lá. O `kde-config-updates` é só um módulo. A página não faz requisição própria nem abre link sozinha.

**Ligação com o app.** A página `updates` usa o contrato oficial de página QML com backend C++ (ADR 0006, adendo CF33, #192): `"backend": "updates"` no catálogo, `Catalog::knownBackends()`, `PageBackends::create` e `Shell::backend`. Um caminho só; o `UpdatesBackend` é criado a cada abertura da página e destruído ao sair dela.

**Roteiro do dono (VM ou máquina real, não executado):** `docs/roteiro-atualizacao.md`.

### Snapshots e Sobre (CF19, CF20)
| O Windows mostra (funcional) | Como o DanOS cumpre sem terminal | Motor | Caminho |
|---|---|---|---|
| Recuperação e ponto de restauração | Listar, criar, restaurar e apagar snapshots Btrfs (RF33) | Snapper ou Timeshift (D8) | própria |
| Sobre: nome do dispositivo, processador, memória, versão do sistema, copiar | Versão do DanOS, base, Plasma, kernel e "Copiar informações" sem identificadores únicos (RF19), mais a página "Licenças e marcas" (CF20, ver abaixo) | `kcm_about-distro` (QML **[V]**, `kinfocenter`) lendo o `kcm-about-distrorc`; página QML própria só para licenças e marca | KCM (hospedado) e QML própria |

**Estado (CF20, #144, [R21-1]).** `kcm_about-distro` (pacote `kinfocenter`, já na ISO e no `Recommends` do app) é um módulo **QML** (`kcmutils_add_qml_kcm`, instalado em `plasma/kcms`, onde o `ModuleHost` o procura por último), então a página **Sobre** o hospeda (ADR 0006): não há backend nem código novo de módulo. O que ele mostra vem do `/etc/xdg/kcm-about-distrorc`, que o hook `0130-marca` da ISO grava: `Name=DanOS`, `Version=<versão do DanOS>`, `Variant=Base: Kubuntu <versão da base>` (a linha abaixo do nome, só a relação de origem) e `Website=<site do projeto>`, **sem `LogoPath`** (logo e arte são da #40). A versão do DanOS não é o `VERSION_ID` do `os-release`, que continua o da base (`26.04`, o `apt` e as ferramentas do Ubuntu o leem): o `scripts/build-iso.sh` grava a versão da ISO (`DANOS_VERSION`, padrão `dev`) em `/usr/share/danos/version`, e o hook a escreve em `DANOS_VERSION=` no `os-release` e no `Version=` do Sobre; sem arquivo ou com caractere fora de `[A-Za-z0-9._+-]` o Sobre não inventa versão (cai no `VERSION_ID` da base). A versão do Plasma e do KDE Frameworks, o Qt e o kernel são do próprio módulo (a do Plasma é a do `kinfocenter`, do mesmo lançamento do Plasma na base; o teste `abouthost` a compara com a do pacote `plasma-workspace`; o `plasmashell --version` cai no contêiner sem sessão gráfica, então esse `plasmashell --version` não é conferido no CI; o contêiner traz Plasma 6.6.7, a ISO traz a versão da base, 6.6.6 pelo ADR 0003).
- **"Copiar informações"** é o botão **Copiar detalhes** do módulo (em português: "No idioma atual" ou "Em inglês"). O texto copiado traz sistema, Plasma, Frameworks, Qt, kernel, plataforma gráfica, processador, memória e placa de vídeo; o número de série (do `dmidecode`, por um helper do KAuth) fica **oculto** no módulo e **não entra** na cópia. O teste `abouthost` confere por expressões regulares que a cópia não tem MAC, UUID, "serial" nem o nome do usuário; no contêiner não há `dmidecode` nem helper, então o número de série oculto **não é exercitado** (**a confirmar** na VM, roteiro `docs/roteiro-sobre.md`). As linhas de hardware (modelo, processador, memória, GPU) são do módulo e a issue as pôs fora de escopo; **decisão do dono**: manter (assumido) ou esconder.
- **Licenças e marcas** (página QML própria `legal`, `ui/LegalPage.qml`, sem backend): a nota "O DanOS é baseado em Ubuntu, mas não é afiliado à Canonical nem endossado por ela." (a mesma frase do `TRADEMARKS.md`; o teste `legalpage` confere que o arquivo, a página e a tradução dizem o mesmo) e três botões que abrem **por clique**, no visualizador de texto do usuário, `LICENSE`, `THIRD-PARTY.md` e `TRADEMARKS.md` instalados em `/usr/share/doc/danos`. O hook `0130-marca` copia os três de `/usr/share/danos/` (o `build-iso.sh` os instala lá a partir da raiz do repositório): o texto exibido é o do arquivo empacotado, não uma cópia feita à mão. Se o sistema não abrir o arquivo, a página mostra um aviso (sem terminal). Sem rede e sem link que abra sozinho.
- **Divergências da issue, assumidas neste PR (o dono confirma):** (1) os textos ficam em `/usr/share/doc/danos/` (a issue dizia `/usr/share/doc/<pacote do app>/`); (2) a página não mostra o texto dentro dela, só abre o arquivo (ler arquivo em QML puro exigiria `QML_XHR_ALLOW_FILE_READ`, que enfraquece o app inteiro, ou um backend C++ que o #192 ainda não definiu); (3) o `check-brand.sh` passa a permitir só a forma exata `Variant=Base: Kubuntu <versão>` no `kcm-about-distrorc`.
- **Pendências do dono (design e produto):** nome e posição das páginas ("Sobre" e "Licenças e marcas", provisórios; ícones `ktip`, o que o módulo declara, e `help-about`); logo ao lado do nome (sem `LogoPath`, o módulo usa o `LOGO` do `os-release` do sistema ou o ícone do KDE; a #40 define o logo); texto da linha "Base: Kubuntu ..." (a regra de marca da ISO proíbe "Ubuntu" em texto visível, exceto a relação de origem que o `TRADEMARKS.md` permite); links externos (só o site do projeto, do módulo); manter ou esconder as linhas de hardware; se o `kcm_about-distro` do `systemsettings` continua visível junto.

## Fora do mapa (decisão a confirmar com o dono)
| Item do Windows | Motivo |
|---|---|
| Jogos (modo jogo, captura) | Sem equivalente funcional no Plasma; fora do essencial. |
| Contas: família, trabalho ou escola, Windows Hello | Serviços da Microsoft. |
| Windows Insider, ativação, chave de produto | Específicos do Windows. |
| Projetar para este PC, Área de Trabalho Remota | O KRDP (`kcm_krdpserver`) existe **[V]**; fica como pergunta ao dono. |
| Anúncios, sugestões, "Obter ajuda" | Proibido pelo RNF06: nenhuma página mostra promoção. |

## Tarefas comuns do RF26
Lista fixa usada pelo critério do RF26 (`docs/02-requisitos.md`) e pelo teste do CF36. Cada tarefa deve ser concluída **só pelo app**, sem abrir terminal e sem a página mandar copiar um comando. Alterar a lista exige alterar o RF26.

| ID | Tarefa | Página | Issue |
|---|---|---|---|
| RF26-01 | Trocar entre tema claro e escuro | Aparência | CF24 |
| RF26-02 | Mudar a cor de destaque | Aparência | CF24 |
| RF26-03 | Ligar e desligar o vidro fosco e mudar a intensidade | Aparência | CF24 |
| RF26-04 | Trocar o papel de parede | Aparência | CF24 |
| RF26-05 | Mover o painel para outro lado (embaixo, topo, esquerda, direita) | Painel e Dock | CF16 |
| RF26-06 | Conectar a uma rede Wi-Fi com senha | Rede e Internet | CF28 |
| RF26-07 | Configurar IP fixo e DNS em uma conexão cabeada | Rede e Internet | CF28 |
| RF26-08 | Adicionar e ligar uma VPN | Rede e Internet | CF28 |
| RF26-09 | Configurar proxy | Rede e Internet | CF28 |
| RF26-10 | Ligar o modo avião | Rede e Internet | CF28 |
| RF26-11 | Parear um dispositivo Bluetooth | Bluetooth e dispositivos | CF29 |
| RF26-12 | Adicionar uma impressora | Bluetooth e dispositivos | CF29 |
| RF26-13 | Ajustar velocidade do mouse e rolagem do touchpad | Bluetooth e dispositivos | CF29 |
| RF26-14 | Mudar resolução, escala e orientação da tela | Sistema | CF25 |
| RF26-15 | Ligar a luz noturna | Sistema | CF25 |
| RF26-16 | Escolher a saída de som e ajustar o volume | Sistema | CF25 |
| RF26-17 | Silenciar as notificações de um aplicativo | Sistema | CF25 |
| RF26-18 | Ver o uso do disco e esvaziar a lixeira | Sistema | CF26 |
| RF26-19 | Escolher o perfil de energia e o tempo para suspender | Energia e bateria | CF27 |
| RF26-20 | Desinstalar um aplicativo | Aplicativos | CF30 |
| RF26-21 | Definir o navegador padrão | Aplicativos | CF30 |
| RF26-22 | Impedir um aplicativo de iniciar com a sessão | Aplicativos | CF30 |
| RF26-23 | Criar um usuário e trocar a senha | Contas | CF31 |
| RF26-24 | Ligar e desligar o login automático | Contas | CF31 |
| RF26-25 | Mudar o fuso horário e ligar a hora automática | Hora e idioma | CF32 |
| RF26-26 | Mudar o idioma do sistema | Hora e idioma | CF32 |
| RF26-27 | Adicionar um layout de teclado | Hora e idioma | CF32 |
| RF26-28 | Aumentar o tamanho do texto | Acessibilidade | CF33 |
| RF26-29 | Ligar o leitor de tela | Acessibilidade | CF33 |
| RF26-30 | Desligar todos os coletores de dados | Privacidade e segurança | CF18 |
| RF26-31 | Ligar o firewall | Privacidade e segurança | CF34 |
| RF26-32 | Revogar a permissão de um aplicativo Flatpak | Privacidade e segurança | CF34 |
| RF26-33 | Verificar e instalar atualizações | Atualização | CF35 |
| RF26-34 | Criar e restaurar um snapshot | Snapshots | CF19 |
| RF26-35 | Ver a versão do DanOS e copiar as informações | Sobre | CF20 |

### Tarefas propostas (fora da lista fixa; aguardam o dono alterar o RF26)
O RF26 fixa 35 tarefas, e alterar a lista exige alterar o RF26. As cinco abaixo vêm das issues CF37 a CF40 (R15-3) e **não entram nos 35 nem na meta de 35 de 35** até o dono aprovar a mudança do RF26. Cada issue as mede no seu roteiro. A RF26-13 (rolagem do touchpad) continua na lista fixa e passa a ser cumprida pelo CF37.

| ID | Tarefa (proposta) | Página | Issue |
|---|---|---|---|
| RF26-36 | Ligar o toque para clicar no touchpad | Touchpad | CF37 |
| RF26-37 | Escolher o que fazer ao conectar um pendrive, cartão de memória ou celular | Ações dos dispositivos | CF38 |
| RF26-38 | Ligar ou desligar a montagem automática de discos removíveis | Montagem automática | CF39 |
| RF26-39 | Ver se o scanner foi reconhecido e abrir o aplicativo de digitalização | Scanners e câmeras | CF40 |
| RF26-40 | Impedir um aplicativo de usar a câmera (permissão do portal) | Scanners e câmeras | CF40 |

Medição: 35 tarefas; meta de 35 de 35 (100%) no roteiro do CF36. Tarefa que depende de hardware que a VM não tem (Bluetooth, impressora, Wi-Fi) é marcada "não executada, hardware" e fica com roteiro para o dono; ela não conta como aprovada.

## Busca: ids reservados (CF23, #150)
A busca das Configurações (`settings/`) indexa as páginas e as **opções** declaradas no catálogo (`settings/data/catalog.json`, campo `options`). O id de uma entrada é `<página>` ou `<página>/<opção>`; é o que os recentes guardam, então **não renomeie** um id depois de publicado. Os ids abaixo são **reservados** para as 35 tarefas do RF26 (provisórios até a página existir): quem entregar a página registra a opção com o mesmo id, com `anchor` (o `objectName` do controle) e palavras-chave em pt-BR e en-US. O teste de aceite do CF36 confere que cada tarefa é achada pela busca.

Páginas: `appearance`, `panel-dock`, `network`, `devices`, `system`, `power`, `apps`, `accounts`, `time-language`, `accessibility`, `privacy`, `updates`, `snapshots`, `about`. Páginas das tarefas **propostas** (CF37 a CF40), fora das 35: `touchpad`, `device-actions`, `automount`, `scanners-cameras`.

| Tarefa | Entradas reservadas (`página/opção`) |
|---|---|
| RF26-01 | `appearance/light-theme`, `appearance/dark-theme` (registradas) |
| RF26-02 | `appearance/accent-color` (registrada) |
| RF26-03 | `appearance/frosted-glass`, `appearance/blur-intensity` (registradas) |
| RF26-04 | `appearance/wallpaper` |
| RF26-05 | `panel-dock/panel-side` |
| RF26-06 | `network/wifi-connect` |
| RF26-07 | `network/ethernet-static-ip` |
| RF26-08 | `network/vpn` |
| RF26-09 | `network/proxy` |
| RF26-10 | `network/airplane-mode` |
| RF26-11 | `devices/bluetooth-pair` |
| RF26-12 | `devices/printer-add` |
| RF26-13 | `devices/mouse-speed`, `touchpad/touchpad-scroll` (a página Touchpad é própria, CF37) |
| RF26-14 | `display/resolution`, `display/scale`, `display/orientation` (registradas, **a confirmar**: levam à página, sem âncora) |
| RF26-15 | `night-light` (subpágina de Tela, do `kcm_nightlight`); `night-light/night-light-on`, `night-light/schedule`, `night-light/temperature` (registradas, **a confirmar**: levam à página, sem âncora) |
| RF26-16 | `sound/output-device`, `sound/volume` (registradas, **a confirmar**) |
| RF26-17 | `notifications/notifications-per-app` (registrada, **a confirmar**) |
| RF26-18 | `system/storage-usage`, `system/empty-trash` |
| RF26-19 | `power/power-profile`, `power/suspend-timeout` |
| RF26-20 | `apps/uninstall` |
| RF26-21 | `apps/default-browser` |
| RF26-22 | `apps/autostart` |
| RF26-23 | `accounts/create-user`, `accounts/change-password` |
| RF26-24 | `accounts/auto-login` |
| RF26-25 | `time-language/timezone`, `time-language/automatic-time` |
| RF26-26 | `time-language/language` |
| RF26-27 | `time-language/keyboard-layout` |
| RF26-28 | `accessibility/text-size` |
| RF26-29 | `accessibility/screen-reader` |
| RF26-30 | `privacy/data-collectors` |
| RF26-31 | `privacy/firewall` |
| RF26-32 | `privacy/flatpak-permissions` |
| RF26-33 | `updates/check-updates` |
| RF26-34 | `snapshots/create`, `snapshots/restore` |
| RF26-35 | `about/version-copy` |
| RF26-36 (proposta) | `touchpad/tap-to-click` |
| RF26-37 (proposta) | `device-actions/action-on-connect` |
| RF26-38 (proposta) | `automount/automount-on-plug` |
| RF26-39 (proposta) | `scanners-cameras/scanner-list` |
| RF26-40 (proposta) | `scanners-cameras/camera-permissions` |

Para páginas hospedadas de KCM do KDE, as palavras-chave extras vêm dos metadados `X-KDE-Keywords` do plugin (e da chave do idioma ativo, `X-KDE-Keywords[pt_BR]`), lidos ao montar o índice; plugin ausente ou sem a chave não acrescenta nada. As **opções** de uma página KCM do KDE não saem dos metadados (o plugin não as declara): ficam no catálogo, com `"toConfirm": true` até alguém conferir o controle e a âncora na página real. Nenhuma opção de KCM do KDE foi registrada ainda: **a confirmar** em cada página (#151 em diante).