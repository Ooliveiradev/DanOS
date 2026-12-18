# ADR 0005: App próprio de Configurações do DanOS (Qt 6 e Kirigami, inspirado no app Configurações do Windows)

- **Status:** aceito
- **Data da decisão:** 2026-12-17
- **Decisão:** a meta principal das Configurações do DanOS passa a ser um **aplicativo próprio**, em **Qt 6 com Kirigami (C++/QML)**, com uma só base de código e páginas modulares. A referência de conteúdo é **única e principal**: o app Configurações do Windows e tudo o que ele contém (só o que é funcional; nenhuma arte, nome ou layout copiado). Os KCMs do Plasma continuam existindo como **tecnologia das páginas**, e não mais como destino final. Decisões do dono do projeto, repassadas pelo coordenador (itens a, b, c e d abaixo); a arquitetura (c) é decisão do DanOSeiro, registrada sem consulta.
- **Substitui em parte:** o [ADR 0004](0004-configuracoes-estilo-b-e-kcms.md) (formato híbrido, Fases 2 e 3 e "KCMs dentro do KDE como meta final"). O 0004 fica como histórico.
- **Requisito novo:** **RF26** "Nenhuma tarefa comum exige terminal" (`docs/02-requisitos.md`).
- **Issues:** épico ECF reescrito (`docs/issues/configuracoes/00-epico.md`); issues novas CF21 a CF36; mapa de páginas em `docs/configuracoes-paginas.md`.

## Contexto
O ADR 0004 (mesmo dia) escolheu o formato híbrido: KCMs próprios dentro do `systemsettings` do KDE (Fase 1), reorganização das categorias (Fase 2) e app próprio só se as duas bastassem (Fase 3). A Fase 2 depende de mexer em arquivos `.desktop` de outros pacotes e da busca do `systemsettings`, que o DanOS não controla. O dono mudou a meta: quer um app de Configurações **do DanOS**, com a abrangência do app do Windows, de forma que qualquer pessoa troque uma opção do sistema sem terminal. O PR #128 (KCM de Aparência, `kcm/appearance/`) já está na `main` e não deve ser perdido.

## Decisões do dono (2026-12-17)
1. **Meta principal:** app próprio de Configurações do DanOS, inspirado de forma principal e única no app Configurações do Windows e em tudo o que ele contém. Os KCMs dentro das Configurações do KDE deixam de ser o alvo final.
2. **RF26 aprovado:** "Nenhuma tarefa comum exige terminal".
3. **Painel e Dock:** a página oferece a escolha do lado (embaixo, topo, esquerda, direita). Registrado em CF16 e CF17.
4. **Layout (decidido depois, no mesmo dia):** o app **mantém a barra lateral agrupada (estilo B)**. A estrutura do Windows 11 com página inicial de cartões **não entra**; não há mais pendência entre as duas. O CF22 ainda separa o modelo de navegação da apresentação, por boa prática, sem issue de página inicial.

## Decisão de arquitetura (DanOSeiro)
| Item | Decisão |
|---|---|
| Tecnologia | Qt 6 com Kirigami, C++ e QML. Sem PyQt, sem Electron, sem QtWidgets em página nova. |
| Base de código | **Uma só**, em um diretório próprio do app (nome provisório `settings/`). O nome do diretório segue o nome do app, que é pendência do dono. |
| Estrutura | **Shell** (janela, barra lateral agrupada, busca, carregamento de páginas) e **páginas modulares**. Cada página é um módulo com QML e, se precisar, um motor C++ fino. Acrescentar uma página não altera o shell além de registrá-la. |
| Lógica | Cada página chama os **motores do sistema** e nunca duplica a lógica deles. Motor é o comando ou serviço que já faz a coisa: `danos-appearance`, NetworkManager, BlueZ, PipeWire, `systemd` (`timedated`, `localed`, `logind`), `powerdevil`, PackageKit, Flatpak, o gerenciador de snapshots. Regra herdada do PR #128. |
| Privilégios | O app nunca roda como administrador. Ação privilegiada passa por `polkit` no momento do uso. Nenhuma página pede ao usuário que abra um terminal (RF26). |
| Aparência | O KCM `kcm/appearance` (PR #128) é **reaproveitado como página**, sem reescrever o motor `AppearanceBackend`. O spike CF21 escolhe entre carregá-lo por KCMUtils e extrair o QML para um módulo comum. |
| Páginas dos KCMs do KDE | Quando um KCM do Plasma já é QML e carrega no shell, a página pode hospedá-lo. Quando não carrega (por exemplo, módulos QtWidgets), a página é própria ou fica fora do escopo. Decisão por página, depois do spike CF21. |
| Os KCMs do KDE | Continuam instalados e visíveis no `systemsettings` do KDE. O DanOS não faz fork nem reorganiza o `systemsettings`. |

## Dados verificados
Fonte: índices `Packages.gz` (`main` e `universe`) e `Contents-amd64` do arquivo oficial do Ubuntu `resolute` (26.04), consultados em 2026-12-17 em `archive.ubuntu.com`, nos pockets `resolute` e `resolute-updates`. Convenção: **[V]** verificado nessa fonte, **[NV]** não verificado.

| Item | Situação |
|---|---|
| `libkf6kcmutils-dev`, `libkirigami-dev`, `libkf6i18n-dev`, `libkf6config-dev`, `libkf6coreaddons-dev`, `extra-cmake-modules` | **[V]** 6.24.0-0ubuntu1 (`universe`). |
| `qt6-declarative-dev` (QML e Qt Quick), `qt6-base-dev` | **[V]** 6.10.2+dfsg-3 e 6.10.2+dfsg-7. Existe também `qt6-declarative-dev-tools` (`qmllint`, `qmlcachegen`). |
| Em execução: `qml6-module-org-kde-kirigami`, `qml6-module-org-kde-kcmutils`, `qml6-module-org-kde-config`, `qml6-module-org-kde-kitemmodels`, `libkf6kcmutils6`, `libkf6kcmutilsquick6` | **[V]** 6.24.0-0ubuntu1. |
| Kirigami Addons (`kirigami-addons-dev`, módulos `formcard`, `settings`, `delegates`) | **[V]** 1.11.0-2ubuntu2. Útil para o formato "rótulo à esquerda, controle à direita". Uso **[NV]**: o spike confere. |
| Bibliotecas dos motores: `libkf6networkmanagerqt-dev`, `libkf6bluezqt-dev`, `libkf6solid-dev`, `libkf6runner-dev` | **[V]** 6.24.0-0ubuntu1. |
| `systemsettings` | **[V]** 4:6.6.4-0ubuntu1 em `resolute` e 4:6.6.7-0ubuntu0.1 em `resolute-updates`. O ADR 0003 cita 6.6.6 para o Plasma da ISO: a versão exata do `systemsettings` na ISO é **a confirmar**. |
| Módulos `kcm_*` no `Contents-amd64` | **[V]** Existem, entre outros: `kcm_networkmanagement`, `kcm_bluetooth`, `kcm_pulseaudio`, `kcm_kscreen`, `kcm_powerdevilprofilesconfig`, `kcm_users`, `kcm_regionandlang`, `kcm_keyboard`, `kcm_mouse`, `kcm_touchpad`, `kcm_access`, `kcm_notifications`, `kcm_nighttime`, `kcm_autostart`, `kcm_componentchooser`, `kcm_app-permissions`, `kcm_updates`, `kcm_firewall`, `kcm_screenlocker`, `kcm_kaccounts`, `kcm_feedback`, `kcm_whoopsie` (plugin Qt 5), `kcm_about-distro`. **Não há** módulo de painel nem de dock. |
| Onde o plugin está instalado | **[V]** `kcm_clock`, `kcm_networkmanagement`, `kcm_filetypes`, `kcm_kup`, `kcm_proxy` e `kcm_recentFiles` ficam em `plugins/plasma/kcms/systemsettings_qwidgets/`; a maioria dos demais (inclusive `kcm_bluetooth`, `kcm_pulseaudio`, `kcm_kscreen`, `kcm_users`, `kcm_access`) em `.../systemsettings/`. O diretório é um **indício** de QtWidgets ou QML, não prova: **[NV]**, o spike confere carregando cada um. |
| Hospedar um KCM QML fora do `systemsettings` | **[NV]**. Existe a biblioteca `libkf6kcmutilsquick6`, mas a API usada para carregar um módulo em outro aplicativo não foi conferida. Primeira tarefa do CF21: resolvida no [ADR 0006](0006-shell-configuracoes-hospedagem-de-paginas.md) (`KQuickConfigModuleLoader::loadModule`, **[V]** no CI do spike). |
| Conteúdo do app do Windows 11 usado como referência | **[NV]** contra a versão atual. O mapa em `docs/configuracoes-paginas.md` foi escrito de memória do autor, só com conteúdo funcional, e o dono confere. |
| Tamanho, memória e tempo de abertura do app | **[NV]**. Metas no CF21 e no CF22, medidas no spike. |

## Alternativas

### Formato da meta
| ID | Alternativa | Avaliação | Resultado |
|---|---|---|---|
| **P** | **App próprio em Qt 6 e Kirigami, páginas modulares** | Controla navegação, busca e texto. Reaproveita KCMs QML e o trabalho do #128. Custo: escrever o shell, a busca e várias páginas. | **Escolhida** |
| H | Manter o híbrido do ADR 0004: KCMs no `systemsettings`, reorganizar depois | Sem controle da busca e da barra lateral, que são do KDE; reorganizar depende de arquivos de outros pacotes e pode ser desfeito por atualização. | Descartada pelo dono |
| K | Só reorganizar o `systemsettings` (fork ou patches) | Fork tem custo contínuo a cada versão do Plasma. | Descartada (também no 0004) |

### Tecnologia do app
| ID | Alternativa | Avaliação | Resultado |
|---|---|---|---|
| **Q** | **Qt 6, Kirigami, C++/QML** | Mesma pilha do Plasma e do #128. Pacotes existem no 26.04 **[V]**. Aproveita o motor `AppearanceBackend`. | **Escolhida** |
| QW | Qt 6 com QtWidgets | O KDE não recomenda para módulos novos; visual mais difícil de acompanhar o tema. | Descartada |
| PY | PyQt6 ou PySide6 com QML | Rápido de começar, mas diverge do #128 e traz o interpretador e as ligações Python para a ISO; build do KCM continua em C++. | Descartada (já descartada no 0004 para a Aparência) |
| EL | Electron ou web | Consumo de RAM contra o RNF01 (700 MiB em repouso) e fora da pilha do Plasma. | Descartada |
| GT | GTK 4 ou libadwaita | Pilha diferente do Plasma; as páginas dos KCMs não são reaproveitáveis. | Descartada |

### Como a Aparência entra no app
Decisão adiada para o spike CF21, que mede e decide. Os critérios estão no CF21; a recomendação inicial é a extração, pelo motivo abaixo.

> **Adendo (2026-12-18, spike CF21, #148):** o spike mediu e o DanOSeiro aceitou **L** no ADR 0006 (carregar por `KQuickConfigModuleLoader`, API pública do KCMUtils). A Aparência carrega no app próprio, o Desfazer funciona, Aplicar, Restaurar e Padrões funcionam pelo host, e 8 dos 10 módulos do KDE testados carregam (os 2 QtWidgets não). Números, tabela por página e o que falta confirmar em Plasma real: [ADR 0006](0006-shell-configuracoes-hospedagem-de-paginas.md).
| ID | Alternativa | Observação |
|---|---|---|
| L | Carregar o KCM `kcm_danos_appearance` por KCMUtils dentro do shell | Zero duplicação e o KCM segue funcionando no `systemsettings`. Depende de a API de hospedagem existir e de o módulo não exigir o host do `systemsettings` **[NV]**. |
| X | Extrair o QML e o motor para um módulo comum, usado pelo KCM e pelo app | Duas portas para a mesma página sem depender de API de hospedagem. Custo: reorganizar `kcm/appearance/`. **Recomendação inicial** se L falhar em qualquer critério. |
| C | Copiar o QML para o app | Duplica lógica de interface e diverge. **Descartada** de antemão. |

## Consequências
- **Fase 1** vira "app shell e páginas". O caminho crítico passa a ser CF21 (spike), CF22 (shell), CF23 (busca) e as páginas.
- **Fase 2** do ADR 0004 ("reorganizar as Configurações do KDE") **sai do caminho crítico** e fica **cancelada**. Pode voltar como opcional se o dono quiser, com spike próprio, sem prazo.
- **Fase 3** do ADR 0004 ("app unificado") **é absorvida**: é este app.
- **CF02, CF03, CF04 e CF14 mudam de alcance:** esqueleto, CI, teste em Plasma real e pacote passam a cobrir o app, além de cada KCM.
- **RF26 vira critério transversal.** Cada página declara como cumpre o requisito sem terminal; a issue CF36 testa a lista de tarefas comuns de ponta a ponta.
- **O `danos-appearance` e os demais motores** permanecem a única fonte de lógica. As páginas são só interface.
- **Marco:** o `docs/04-roadmap.md` (v0.2: app de Aparência; v0.3: snapshots) não muda agora. O marco das páginas novas é **provisório** nas issues, e o dono encaixa no roadmap.
- **Custo:** o app cobre muito mais do que os mais de 60 módulos que o KDE já tem **[V]**, só que escritos por nós. Mitigação: hospedar KCMs QML do KDE quando carregarem; páginas próprias só para o que não existir ou não carregar.
- **Marca:** inspiração só de estrutura funcional. Nenhum texto, ícone, nome de página, cor ou arte do Windows. Conferir `TRADEMARKS.md`. Os nomes de página em `docs/configuracoes-paginas.md` são **descritivos e provisórios**.

## O que muda no ADR 0004
| Trecho do 0004 | Situação |
|---|---|
| Estilo B (barra lateral agrupada com busca) | **Mantido e decidido** como layout do app (decisão do dono, item 4 acima). |
| Formato híbrido H em fases | **Substituído** pelo app próprio (alternativa P acima). |
| "A Aparência é um KCM" | **Mantido como tecnologia**: o KCM do #128 continua e é reaproveitado como página. |
| Fase 2 (reorganizar `systemsettings`) | **Cancelada.** |
| Fase 3 (app unificado, condicional) | **Absorvida** por este ADR. |
| Autorização "só Fases 0 e 1" | **Superada**: autorizada a Fase 1 reescrita ("app shell e páginas"), com as issues CF21 a CF36. |
| Perguntas em aberto 2 a 13 | Reavaliadas no épico: várias perdem o sentido (6, 8, 13); as demais seguem em aberto. |
| Adendo (RF17 a RF19; design da Aparência) | **Mantido.** |

O ADR 0004 recebe a nota "substituído em parte pelo 0005" e permanece como histórico.

## Pendências do dono (não decididas aqui)
1. **Nome do app** (e do diretório, do pacote e do `.desktop`). Provisório: "Configurações do DanOS" / "DanOS Settings".
2. **Ícone** do app e das páginas. Provisório: ícones do Breeze.
3. **Cores, tipografia, raios, espaçamentos, densidade.** Valem `docs/05-design-visual.md` e `design/tokens.json`; o resto é provisório.
4. **Textos**: tom, nomes finais de grupos e páginas, em pt-BR e en-US.
5. **Marcos** das páginas no roadmap.
6. **Prioridade do RF26**: assumida **S** (como RF17 a RF19); o dono pode mudar.
7. **Layouts predefinidos do Painel e do Dock** e seus nomes (CF17). O lado (embaixo, topo, esquerda, direita) já está decidido.

## Riscos
| Risco | Mitigação |
|---|---|
| Escopo grande (equivalente ao app do Windows) | Páginas independentes e pequenas (cada issue cabe em PR de ~2000 linhas); ordem por valor; hospedar KCMs QML do KDE quando carregarem. |
| API de hospedagem de KCM fora do `systemsettings` instável entre versões do KF6 | Spike CF21; faixa de versão no `Depends`; teste em `resolute-updates` (CF03). |
| RAM do app contra o RNF01 | Meta e medição no CF21 e no CF36; o app só roda quando aberto (sem daemon). |
| Dois lugares para a mesma opção (app do DanOS e `systemsettings` do KDE) | O app é o caminho documentado; o `systemsettings` segue instalado e não é escondido. Decisão de esconder fica com o dono. |
| Páginas dependem de motores que ainda não existem (instalador D8, privacidade F1) | Dependências explícitas nas issues; página mostra estado "indisponível" com explicação, nunca erro silencioso. |
| Cópia de nomes ou arte do Windows | Só estrutura funcional; nomes descritivos; revisão de `TRADEMARKS.md`. |

## Adendo de 2026-12-17: decisões do dono (R9-2)
Decisões tomadas depois da primeira versão deste ADR. Na seção "Pendências do dono" acima: a 6 (prioridade do RF26) está resolvida; a 5 (marcos) está resolvida para RF17, RF18, RF19 e RF26; a 2 (ícone) tem valor provisório; a 7 (layouts) tem o número e o padrão decididos; a 1 (nome) segue aberta, com nome provisório. As pendências 3 e 4 seguem em aberto.

| Tema | Decisão |
|---|---|
| Referência e navegação | Referência única: o app Configurações do Windows (só conteúdo funcional, sem arte, nome ou layout copiado). Barra lateral **agrupada**, como já decidido. |
| RF26 | Sem terminal em nenhuma tarefa comum. Prioridade **M** (substitui a "S" assumida). Cobertura total da lista de tarefas na **v1.0**. |
| Marcos | RF17 (Painel e Dock) na **v0.3**; RF18 (Privacidade) e RF19 (Sobre) na **v0.2**; RF26 na **v1.0** (cumulativo, página a página). Registrados em `docs/04-roadmap.md`. |
| Desfazer | Diálogo **Manter/Reverter**. Ao fim de **10 s sem escolha, o sistema reverte**. Vale para todas as páginas que usam o componente (CF12, CF16, CF17 e as páginas de Tela e Acessibilidade). |
| Blur | **Barra deslizante com 3 marcas**: Suave 4, Padrão 8 e Intenso 12 (substitui o controle de escolha única provisório da CF12). |
| Cor de destaque | 5 círculos de cor, com o nome ao passar o mouse. |
| Tema | 2 cartões (claro e escuro) com prévia. |
| Layout padrão do Painel e do Dock | Barra **flutuante e translúcida**, ícones **centralizados**, bandeja de sistema **à direita**. Há **3 layouts** predefinidos; o usuário escolhe o lado (embaixo, topo, esquerda ou direita) e pode trocá-lo depois de aplicar um layout. Nomes, miniaturas e os dois layouts além do padrão seguem pendentes (CF17); nenhum valor novo de cor, raio ou tamanho foi decidido. |
| Ícone do app | **Controles deslizantes (sliders)**, provisório até a issue #40. |
| Marca na ISO | Por ora, o nome **DanOS** em texto simples, na fonte do tema. Logo própria depois, na issue #40. |
| Nome do app | **Ainda não decidido.** Usa-se **"Configurações do DanOS"** como nome provisório, definido em **um só lugar** (constante única do app, CF22) para trocar sem caçar ocorrências; o diretório `settings/`, o pacote e o `.desktop` também derivam dele. |

Escopo deste adendo: só documentação. Nenhum código, cor, ícone ou texto de marca foi criado.