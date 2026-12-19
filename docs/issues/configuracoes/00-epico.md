---
key: ECF
title: [Épico] Configurações do DanOS
labels: type: epic | area: theme | priority: medium
milestone: 1
---
Dar ao DanOS um **aplicativo próprio de Configurações**, em Qt 6 com Kirigami (C++/QML), inspirado de forma principal e única no app Configurações do Windows e em tudo o que ele contém (só o conteúdo funcional), para que **nenhuma tarefa comum exija terminal** (RF26). Os KCMs do Plasma continuam como a tecnologia de várias páginas, e não mais como destino final. Decisão do dono em 2026-12-17, registrada no ADR 0005 (`docs/decisoes/0005-app-proprio-de-configuracoes.md`), que substitui em parte o ADR 0004 (`docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md`, histórico). O mapa do que o Windows mostra e de como o DanOS cumpre sem terminal está em `docs/configuracoes-paginas.md`.

## Decisões (ADR 0005, 2026-12-17)
1. **Meta principal:** app próprio de Configurações do DanOS. Referência única e principal: o app Configurações do Windows. Nenhum texto, ícone, cor, nome ou arte copiado; só a estrutura funcional (`TRADEMARKS.md`).
2. **RF26 aprovado:** "Nenhuma tarefa comum exige terminal", com lista fixa de 35 tarefas e critério medido (`docs/02-requisitos.md`).
3. **Arquitetura (decisão do DanOSeiro):** Qt 6 com Kirigami (C++/QML), uma só base de código, shell mais páginas modulares. Cada página chama os motores do sistema (`danos-appearance` e os demais) e nunca duplica lógica. O KCM de Aparência já na `main` (`kcm/appearance`, PR #128) é reaproveitado como página, carregado por `KQuickConfigModuleLoader` (KCMUtils), sem extrair o QML (spike CF21, [ADR 0006](../../decisoes/0006-shell-configuracoes-hospedagem-de-paginas.md), aceito pelo DanOSeiro em 2026-12-18, com teste em Plasma real pendente do dono), sem perder o trabalho do #128.
4. **Painel e Dock:** a página oferece a escolha do lado (embaixo, topo, esquerda, direita), registrada em CF16 e CF17 (RF17).
5. **Layout decidido: barra lateral agrupada (estilo B).** A estrutura do Windows 11 com página inicial de cartões não entra (decisão do dono, ADR 0005). Nome do app, ícone, cores e textos seguem pendentes.
6. **Autorização:** Fase 1 reescrita ("app shell e páginas"). A Fase 2 antiga (reorganizar o `systemsettings`) está **cancelada** e sai do caminho crítico; a Fase 3 antiga (app unificado) foi absorvida.

## Base existente: PR #128 [R5-1]
O **PR #128** (mesclado) criou `kcm/appearance/` (motor `AppearanceBackend` em Qt Core, plugin QML/Kirigami, tradução KI18n, `.deb` por CPack), `scripts/build-kcm.sh` e o workflow `kcm`, e guarda o Desfazer de 10 s no motor. Ele vira a **página Aparência** do app (CF24). As issues CF02 e CF03 generalizam o esqueleto e o CI, o `danos-appearance` não ganha `undo` (CF10), e o KCM segue instalável no `systemsettings` do KDE.

## Fases e escopo
| Fase | Conteúdo | Situação |
|---|---|---|
| 0 | Decisão e fundação: ADR, esqueleto de módulo, CI de build, CI em Plasma real | Especificada (CF01 a CF04). CF02 a CF04 são ajustadas ao app |
| 1 | **App shell e páginas:** spike, shell Kirigami com barra lateral agrupada, busca e carregamento de páginas; página Aparência reaproveitando o KCM; páginas mínimas por categoria para o essencial do Windows; teste do RF26 | **Especificada** (CF10, C9, CF12 a CF40) |
| 2 (antiga) | Reorganizar as categorias e a busca do `systemsettings` | **Cancelada.** Opcional no futuro, sem prazo; sem issues |
| 3 (antiga) | App unificado próprio | **Absorvida** pela Fase 1 |

## Fora de escopo
- Reorganizar, aplicar patch ou fazer fork do `systemsettings` do KDE (cancelado).
- Qualquer escolha de design além das já decididas (layout, tema, blur, cores de destaque): nome do app, ícone, cores, tipografia, raios, espaçamentos, textos finais. As issues usam só `docs/05-design-visual.md` e `design/tokens.json`; o resto fica **provisório** e listado como pendência do dono.
- Página inicial de cartões e barra de busca no alto (estrutura do Windows 11): **não entra**; o dono manteve a barra lateral agrupada.
- Cópia de nomes, textos, layouts ou arte do Windows, macOS ou Zorin (`TRADEMARKS.md`).
- Serviços da Microsoft e recursos sem equivalente (lista em `docs/configuracoes-paginas.md`, "Fora do mapa").

## Requisitos
Existentes: **RF10, RF11, RF12, RF13, RF14, RF30, RF33, RF34, RF35, RNF01, RNF02, RNF05, RNF06, RNF07, RNF08**. Aprovados nas rodadas anteriores: **RF17, RF18, RF19**. Novo, aprovado em 2026-12-17: **RF26**. Cada issue cita os que atende.
| Requisito | Assunto | Issues |
|---|---|---|
| RF17 | Painel e Dock: lado, posição, tamanho, flutuação e layouts | CF16, CF17 |
| RF18 | Página de Privacidade | CF18 |
| RF19 | Página Sobre o DanOS | CF20 |
| **RF26** | Nenhuma tarefa comum exige terminal | CF21 a CF40 (transversal); teste em CF36 |

## Chaves e mapa de issues
As chaves `CFnn` de CF01 a CF20 mantêm o número do identificador da proposta de 2026-12-17 (E-nn). CF21 em diante são do ADR 0005. Os `#N` só existem depois da sincronização. **Títulos das issues existentes não mudam** neste PR, para a sincronização reaproveitar as issues já abertas; o dono decide se renomeia depois.

**Fundação e motores (Fase 0 e CF10)**
| Chave | Título | Tam. | Marco | Depende de |
|---|---|---|---|---|
| {{CF01}} | ADR 0004: Configurações, estilo B e KCMs (histórico; ver ADR 0005) | S | v0.2 | nenhuma (concluída) |
| {{CF02}} | Generalizar o esqueleto de módulo (`kcm/<nome>/`) e a convenção de páginas | S | v0.2 | {{CF01}}, PR #128 |
| {{CF03}} | CI de build dos KCMs e do app: matriz por módulo e teste em `resolute-updates` | S | v0.2 | {{CF02}}, {{CF22}} |
| {{CF04}} | CI de teste em Plasma 6 real (VM Wayland, captura de tela): KCMs e app | L | v0.2 | {{CF03}} |
| {{CF10}} | `danos-appearance`: `status --json`, `accent` e `blur-strength` | M | v0.2 | {{C7}} |

**App shell (caminho crítico)**
| Chave | Título | Tam. | Marco | Depende de |
|---|---|---|---|---|
| {{CF21}} | Spike do shell: carregar KCMs por KCMUtils ou extrair o QML | M | v0.2 | {{CF01}}, PR #128 |
| {{CF22}} | Shell do app: janela, barra lateral agrupada, registro e carregamento de páginas | L | v0.2 | {{CF21}} |
| {{CF23}} | Motor de busca das Configurações | M | v0.2 | {{CF22}} |

**Páginas**
| Chave | Página | Tam. | Marco | Depende de |
|---|---|---|---|---|
| {{C9}} | KCM DanOS Aparência (#37, em fatias): a fatia 1 é o PR #128 | L | v0.2 | {{CF10}} (fatia 2) |
| {{CF12}} | Aparência: cartões de tema, intensidade do blur, estado sem 3D e Manter/Reverter | M | v0.2 | {{C9}}, {{CF10}} |
| {{CF13}} | Aparência: pt-BR e en-US, teclado e leitor de tela | S | v0.2 | {{C9}} |
| {{CF14}} | Pacote na ISO: app e KCM de Aparência, ícone, retirada do lançador antigo | S | v0.2 | {{C9}}, {{CF22}}, {{A9}}, {{C11}} |
| {{CF15}} | Testes da página Aparência em Plasma real | M | v0.2 | {{CF04}}, {{CF12}}, {{CF24}} |
| {{CF24}} | Página Aparência dentro do app (reaproveita o KCM do #128) | M | v0.2 | {{CF21}}, {{CF22}}, {{C9}} |
| {{CF16}} | Painel e Dock, parte 1: lado, posição, tamanho e flutuação | L | v0.3 | {{CF22}}, {{CF02}} |
| {{CF17}} | Painel e Dock, parte 2: layouts predefinidos, prévia e reverter | L | v0.3 | {{CF16}} |
| {{CF18}} | Privacidade: estado dos coletores e desligar tudo | M | v0.2 | {{CF22}}, {{CF02}}, {{F1}} |
| {{CF19}} | Snapshots (Btrfs com Timeshift ou Snapper) | L | v0.3 | {{CF22}}, {{CF02}}, {{D8}} |
| {{CF20}} | Sobre o DanOS | S | v0.2 | {{CF22}}, {{CF02}} |
| {{CF25}} | Sistema: Tela, Som e Notificações | L | v0.3 | {{CF22}} |
| {{CF26}} | Sistema: Armazenamento, Multitarefa, Recuperação e Desenvolvedores | M | v0.3 | {{CF22}} |
| {{CF27}} | Energia e bateria | M | v0.3 | {{CF22}} |
| {{CF28}} | Rede e Internet | L | v0.3 | {{CF22}} |
| {{CF29}} | Bluetooth e dispositivos | L | v0.3 | {{CF22}} |
| {{CF30}} | Aplicativos | L | v0.3 | {{CF22}} |
| {{CF31}} | Contas | M | v0.3 | {{CF22}} |
| {{CF32}} | Hora e idioma | M | v0.3 | {{CF22}} |
| {{CF33}} | Acessibilidade | M | v0.3 | {{CF22}} |
| {{CF34}} | Privacidade e segurança, parte 2: firewall, bloqueio, permissões e criptografia | M | v0.3 | {{CF22}}, {{CF18}}, {{F2}} |
| {{CF35}} | Atualização | M | v0.3 | {{CF22}}, {{D8}} (snapshot antes de atualizar) |
| {{CF37}} | Touchpad: página própria com a API do KWin (o kcm_touchpad não carrega no app) | M | v0.3 | {{CF22}}, {{CF29}} (PR #179) |
| {{CF38}} | Ações dos dispositivos: o que fazer ao conectar pendrive, celular e cartão (kcm_solid_actions é QtWidgets) | M | v0.3 | {{CF22}}, {{CF29}} (PR #179) |
| {{CF39}} | Montagem automática de discos (kcm_device_automounter): catálogo se for QML, senão página própria | M | v0.3 | {{CF22}}, {{CF29}}, {{CF38}} |
| {{CF40}} | Scanners e câmeras: página de dispositivos e privacidade da câmera | M | v0.3 | {{CF22}}, {{CF29}}, {{CF34}} |
| {{CF36}} | Teste de aceite do RF26: 35 tarefas sem terminal | M | v1.0 | {{CF22}} e as páginas CF24 a CF35, CF16, CF18, CF19, CF20 |

Marcos decididos pelo dono (2026-12-17, ADR 0005, adendo, registrados em `docs/04-roadmap.md`): RF17 (CF16, CF17) na v0.3; RF18 (CF18) e RF19 (CF20) na v0.2; RF26 com cobertura total na v1.0 (CF36 fecha o critério). Os marcos das páginas CF25 a CF35 e CF37 a CF40 seguem **provisórios** até o dono encaixá-los.

Total: **35 issues** (CF01 concluída; C9 reescrita): 6 S, 19 M e 10 L, nenhuma XL. Novas deste ADR: 20 (CF21 a CF40), com 15 M e 5 L; CF37 a CF40 foram acrescentadas em 2026-12-19 (R15-3), por causa dos módulos QtWidgets que o app não hospeda (PR #179). **Cada issue cabe em um PR de cerca de 2000 linhas de diff**; as L trazem o plano de divisão em PRs sequenciais na própria spec.

## Ordem sugerida e caminho crítico
- **Fundação, em paralelo:** CF02, CF10, CF21 (spike).
- **Shell:** CF22, depois CF23 (busca) e CF24 (Aparência no app). CF03 e CF04 acompanham o CF22.
- **Aparência:** C9, CF12, CF13, CF14, CF15 (já especificadas; as páginas rodam também como KCM).
- **Páginas, em paralelo depois do CF22:** CF16 e CF17, CF18, CF19, CF20, CF25 a CF35, CF37 a CF40 (CF37 a CF40 dependem também do CF29).
- **Fecho:** CF36 (RF26).
- **Caminho crítico:** CF21, CF22, CF23, páginas, CF36. O primeiro marco útil é CF21, CF22 e CF24: o app abre com a página Aparência funcionando.

## Definição de pronto do épico
- [ ] O app abre pelo menu (ícone provisório) e mostra todos os grupos e páginas do mapa `docs/configuracoes-paginas.md`, com a Aparência funcionando (CF22, CF24).
- [ ] A busca encontra cada página e cada opção indexada em até 200 ms por consulta, no índice completo (meta **provisória**, confirmada no spike; CF23).
- [ ] **RF26:** as 35 tarefas do mapa são concluídas só pelo app, em VM sem emulador de terminal; as que dependem de hardware ficam "não executadas" com roteiro (CF36).
- [ ] Cada página só chama motores do sistema; revisão e teste mostram que não há lógica duplicada (por exemplo, o app nunca grava `appearance.conf`).
- [ ] O app e cada KCM do DanOS compilam no CI em contêiner `ubuntu:26.04` e instalam na ISO sem pacotes `-dev` (RNF02, RNF05).
- [ ] Teste em Plasma 6 real (VM Wayland) abre o app e cada página com captura de tela (CF04).
- [ ] Textos em pt-BR e en-US (RNF07). Navegação por teclado completa nas páginas (CF13 e demais).
- [ ] Nenhuma página coleta ou envia dados nem mostra promoção (RNF06).
- [ ] RAM em repouso continua abaixo de 700 MiB (RNF01), medida antes e depois, sem processo residente do app.
- [ ] As decisões de design pendentes do dono foram respondidas ou estão marcadas como provisórias na interface entregue.

## Dados verificados
Fonte principal: índices `Packages.gz` (`main` e `universe`) e `Contents-amd64` do arquivo oficial do Ubuntu `resolute` (26.04), consultados em 2026-12-17 nos pockets `resolute` e `resolute-updates` (**[V]**); onde não houve consulta, **[NV]**. Os dados brutos ficam fora do repositório.
- **[V]** Pacotes de desenvolvimento: `libkf6kcmutils-dev`, `libkirigami-dev`, `libkf6i18n-dev`, `libkf6config-dev`, `libkf6coreaddons-dev` e `extra-cmake-modules` em 6.24.0-0ubuntu1; `qt6-declarative-dev` 6.10.2+dfsg-3; `qt6-base-dev` 6.10.2+dfsg-7; `kirigami-addons-dev` 1.11.0-2ubuntu2.
- **[V]** Em execução: `qml6-module-org-kde-kirigami`, `qml6-module-org-kde-kcmutils`, `qml6-module-org-kde-config`, `qml6-module-org-kde-kitemmodels` 6.24.0-0ubuntu1; módulos `kirigamiaddons` (`formcard`, `settings`, `delegates`) 1.11.0.
- **[V]** Bibliotecas dos motores: `libkf6networkmanagerqt-dev`, `libkf6bluezqt-dev`, `libkf6solid-dev`, `libkf6runner-dev` 6.24.0-0ubuntu1.
- **[V]** `systemsettings` 4:6.6.4-0ubuntu1 (`resolute`) e 4:6.6.7-0ubuntu0.1 (`resolute-updates`); a versão na ISO (ADR 0003 cita 6.6.6 para o Plasma) é **a confirmar**.
- **[V]** O arquivo traz mais de 60 módulos `kcm_*` utilizáveis. Entre eles os usados no mapa: `kcm_networkmanagement`, `kcm_bluetooth`, `kcm_pulseaudio`, `kcm_kscreen`, `kcm_powerdevilprofilesconfig`, `kcm_users`, `kcm_regionandlang`, `kcm_keyboard`, `kcm_mouse`, `kcm_touchpad`, `kcm_access`, `kcm_notifications`, `kcm_autostart`, `kcm_app-permissions`, `kcm_updates`, `kcm_firewall`. **Não existe** módulo de painel nem de dock.
- **[V]** Seis módulos do mapa instalam o plugin em `systemsettings_qwidgets/` (`kcm_clock`, `kcm_networkmanagement`, `kcm_filetypes`, `kcm_kup`, `kcm_proxy`, `kcm_recentFiles`): são provavelmente QtWidgets e **não** hospedáveis em QML. **[NV]** até o spike carregar cada um.
- **[NV]** API para carregar um KCM QML fora do `systemsettings` (`libkf6kcmutilsquick6` existe **[V]**, mas o uso não foi conferido). Primeira tarefa do CF21: resolvida no [ADR 0006](../../decisoes/0006-shell-configuracoes-hospedagem-de-paginas.md) (`KQuickConfigModuleLoader::loadModule`, **[V]** no CI do PR do spike; funcionamento com serviços reais **[A confirmar]**).
- **[V, na `main`]** `danos-appearance` aceita `dark`, `light`, `blur on|off`, `status` e `apply` (`iso/config/includes.chroot/usr/bin/danos-appearance`). Sem destaque, intensidade, `--json` nem `undo`. `design/tokens.json` tem 5 cores de destaque, `glass.blur-strength` = 8, `panel.height` = 44 e `panel.margin` = 8.
- **[V, na `main`]** `kcm/appearance/` tem `src/appearancebackend.*`, `src/danosappearancekcm.cpp`, `ui/main.qml`, `kcm_danos_appearance.json`, `po/pt_BR/` e `tests/`; `kcmutils_add_qml_kcm` e `ki18n_install(po)`.
- **[NV]** Conteúdo atual do app Configurações do Windows 11 (mapa escrito de memória, só o funcional): o dono confere.
- **[NV]** Se `kcm_*` do KDE aparecem sem ajuste no shell, e quais carregam. Entrega do CF21.

## Layout (decidido)
O layout é a **barra lateral agrupada (estilo B)**, com páginas em linhas "rótulo à esquerda, controle à direita" (decisão do dono, ADR 0005). Não há página inicial de cartões. O shell (CF22) ainda separa o **modelo de navegação** (grupos, páginas, ordem, ícone, palavras de busca) da apresentação. Grupos provisórios (nomes descritivos, não decisão de design):
| Grupo | Páginas |
|---|---|
| Conectividade | Rede e Internet, Bluetooth e dispositivos |
| Pessoal | Aparência, Painel e Dock, Aplicativos, Contas, Hora e idioma, Acessibilidade, Privacidade e segurança |
| Sistema | Sistema (Tela, Som, Notificações, Armazenamento, Multitarefa, Recuperação), Energia e bateria, Atualização, Snapshots, Sobre |

## Decisões de design e produto pendentes do dono
Nenhuma é decidida aqui. Cada issue lista as suas.
1. **Nome do app** (e do pacote, do diretório e do `.desktop`): **ainda não decidido**. Provisório: "Configurações do DanOS", definido em um só lugar (CF22).
2. **Ícone** do app e das páginas. O do app é provisório: controles deslizantes (sliders), até a #40; os das páginas, Breeze. Inclui os ícones do CF14 e da #39. Marca na ISO por ora: texto simples "DanOS" na fonte do tema; logo própria depois (#40).
3. **Cores, tipografia, raios, espaçamentos, densidade.** Vale `docs/05-design-visual.md` e `design/tokens.json`.
4. **Textos:** tom, nomes finais de grupos e páginas, pt-BR e en-US.
5. Nomes, miniaturas e comportamento dos 2 layouts do Painel e do Dock além do padrão (CF17). Decidido: são 3 layouts e o padrão é a barra flutuante translúcida, ícones centralizados e bandeja à direita.
6. Marcos das páginas CF25 a CF35 e CF37 a CF40 em `docs/04-roadmap.md` (RF17, RF18, RF19 e RF26 já decididos).
7. ~~Prioridade do RF26~~: decidida, **M**, com cobertura total na v1.0.
8. Se o `systemsettings` do KDE continua visível ao lado do app (hoje: sim, sem esconder).

## Perguntas em aberto (revisão do ADR 0005)
| # | Pergunta | Situação |
|---|---|---|
| 2 | Nomes de categoria: aceitar os provisórios ou o dono define? | Em aberto (item 4 acima) |
| 3 | Quantidade de categorias | Em aberto |
| 4 | Painel e Dock agora ou depois? Quais layouts? | Painel e Dock entra na Fase 1 (marco v0.3, decidido). **Lado: embaixo, topo, esquerda, direita, decidido.** 3 layouts, com o padrão decidido; nomes e comportamento dos outros 2 em aberto |
| 5 | Renomear a #37 para "KCM DanOS Aparência" | Em aberto para confirmação |
| 6 | Fork ou não do `systemsettings` | **Decidida:** sem fork, e a Fase 2 está cancelada |
| 7 | Quais pacotes `kde-config-*` e `kcm_*` já estão no manifesto da ISO 26.04.1? | Em aberto (a confirmar no manifesto). Agora também define quais páginas hospedam KCMs |
| 8 | Busca com sugestões e recentes no `systemsettings` | **Perdeu o sentido:** a busca é do app (CF23) |
| 9 | Privacidade: esconder ou mostrar páginas de coleta do KDE | Em aberto; afeta CF18 |
| 10 | Requisitos novos | **Decidida:** RF17 a RF19 e RF26 aprovados |
| 11 | Apps de terceiros (KDE Connect, Kup, Discover): nas categorias ou como links? | Em aberto; afeta CF19 e CF35 |
| 12 | Critério "100% navegável por teclado e leitor de tela" já na Fase 1? | Em aberto; **provisório** como critério em CF13 |
| 13 | Gatilho para a antiga Fase 3 | **Perdeu o sentido:** absorvida |

## Riscos
| Risco | Mitigação |
|---|---|
| Escopo grande: cobrir o essencial do app do Windows com 16 issues novas | Páginas independentes; ordem por valor (Aparência, depois Rede, Som, Tela); hospedar KCMs QML do KDE quando carregarem; páginas L divididas em PRs |
| Hospedar KCM fora do `systemsettings` depende de API que pode mudar entre versões do KF6 | Spike CF21 mediu e o ADR 0006 decidiu (L, por KCMUtils); faixa de versão no `Depends`; teste em `resolute-updates` (CF03); teste em Plasma real pelo dono |
| Módulos QtWidgets (`kcm_networkmanagement`, `kcm_clock`) não hospedáveis em QML | Páginas próprias para eles, usando os motores (NetworkManager, `timedated`); previsto em CF28 e CF32 |
| Páginas que dependem de motores ainda inexistentes (instalador D8, auditoria F1, `plasmashell` scripting) | Dependências explícitas; página mostra estado "indisponível" com explicação |
| Duplicar lógica na interface (regra do projeto desde o #128) | Critério de aceite em cada página; revisão busca escrita direta de configuração |
| Ação privilegiada sem terminal | `polkit` com ação nomeada; app nunca roda como administrador; testes por UID |
| RAM e tempo de abertura do app (RNF01) | Meta e medição no CF21 e no CF22; sem processo residente |
| Marca: copiar nomes, textos ou arte do Windows | Só estrutura funcional; nomes descritivos; revisão de `TRADEMARKS.md` |
| Promoção ou anúncio dentro das Configurações | Proibido pelo RNF06: nenhuma página mostra promoção |
| O script `sync-spec-issues.ps1` só trata como épico as chaves do `backlog.json` e a `EJ` | A lista de issues filhas está escrita à mão em "Chaves e mapa de issues". Ajustar o script ou aceitar a lista manual ao sincronizar |

## Referências
- `docs/decisoes/0005-app-proprio-de-configuracoes.md` e `docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md` (histórico).
- `docs/configuracoes-paginas.md`: mapa do que o Windows mostra e como o DanOS cumpre sem terminal; lista das 35 tarefas do RF26.
- `develop.kde.org/docs/features/configuration/kcm/`.
- `docs/decisoes/0003-base-ubuntu-e-plasma.md` (base e somente Wayland).
- Proposta de 2026-12-17 (pesquisa mantida fora do repositório pelo coordenador do projeto).
