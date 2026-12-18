---
key: ECF
title: [Épico] Configurações do DanOS
labels: type: epic | area: theme | priority: medium
milestone: 1
---
Dar ao DanOS Configurações próprias, completas e fáceis de achar, **dentro das Configurações do Sistema do KDE** (`systemsettings`), com o estilo B (barra lateral agrupada com busca inteligente, referência macOS e Zorin). Decisão do dono registrada no ADR 0004 (`docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md`). A pesquisa que originou o épico está na proposta de 2026-12-17 (resumida abaixo, com as fontes).

## Decisão do dono (ADR 0004)
1. **Estilo de layout: B.** Barra lateral dividida em grupos, busca com sugestões e recentes, páginas em linhas "rótulo à esquerda, controle à direita".
2. **Formato híbrido em fases.** KCMs próprios dentro das Configurações do KDE (Fase 1), reorganização das categorias e da busca (Fase 2), app próprio só se as duas primeiras não bastarem (Fase 3).
3. **A Aparência é um KCM** ("DanOS Aparência"), e não um app PyQt6. O `danos-appearance` continua sendo só o motor (linha de comando). A {{C9}} já foi ajustada para isso pelo PR #128; este épico acrescenta os links.
4. **Autorização: só as Fases 0 e 1.** As Fases 2 e 3 **não** têm issues agora.

## Base existente: PR #128 [R5-1]
Este épico parte do **PR #128** (primeira fatia da {{C9}}, mesclado na `main`). Ele cria `kcm/appearance/` (motor em Qt Core, plugin QML/Kirigami, tradução KI18n, `.deb` por CPack), `scripts/build-kcm.sh` e o workflow `kcm`, e guarda o Desfazer de 10 s no motor do próprio KCM. As issues {{CF02}} e {{CF03}} generalizam isso para vários KCMs, e o `danos-appearance` não ganha `undo` ({{CF10}}). O que as issues citam do #128 foi conferido na `main` depois do merge.

## Escopo deste épico (agora)
| Fase | Conteúdo | Situação |
|---|---|---|
| 0 | Decisão e fundação: ADR, generalização do esqueleto de KCM, CI de build, CI em Plasma real | Especificada ({{CF01}} a {{CF04}}) |
| 1 | KCMs próprios: Aparência primeiro, depois Painel e Dock, Privacidade, Snapshots e Sobre | Especificada ({{CF10}}, {{C9}}, {{CF12}} a {{CF20}}) |
| 2 | Reorganizar categorias e busca do `systemsettings` | **Fora de escopo agora.** Sem issues. Depende do spike de viabilidade (E-30 da proposta) |
| 3 | App unificado próprio | **Fora de escopo agora.** Só se as Fases 1 e 2 não bastarem |

## Fora de escopo
- Fases 2 e 3 (ver acima). Nenhuma issue delas é aberta até nova autorização do dono.
- Qualquer escolha de design: paleta, tipografia, ícones, raios, espaçamentos, densidade, nomes finais das categorias. As issues usam só o que já está em `docs/05-design-visual.md` e `design/tokens.json`; o resto fica **provisório** e listado como pendência do dono.
- Fork do `systemsettings`.
- Cópia de nomes, layouts ou arte do Windows, macOS ou Zorin: só a ideia de estrutura. Conferir `TRADEMARKS.md`.

## Requisitos
Existentes: **RF10, RF11, RF12, RF13, RF14, RF33, RNF01, RNF02, RNF05, RNF06, RNF07, RNF08** (`docs/02-requisitos.md`). Cada issue cita os que atende.

**Requisitos novos a aprovar (pendente do dono).** Nenhum foi criado e **nenhum tem número definitivo**: `docs/02-requisitos.md` não muda neste épico. Onde falta requisito existente, a issue diz "requisito novo a aprovar" com o rótulo provisório abaixo e usa o requisito existente mais próximo.
| Rótulo provisório (sem número) | Assunto | Issue | Requisito existente usado até a aprovação |
|---|---|---|---|
| Novo A (a aprovar) | Painel e Dock com layouts predefinidos | {{CF16}}, {{CF17}} | RF10 (parcial: painel translúcido) |
| Novo B (a aprovar) | Página de Privacidade das Configurações | {{CF18}} | RNF06 |
| Novo C (a aprovar) | Página Sobre o DanOS | {{CF20}} | RNF08 e RNF07 |
| Novos D a F (a aprovar) | Fase 2 (mapa de categorias, busca, Início) | nenhuma | fora de escopo agora |

Nota de numeração: a proposta sugeriu RF17 a RF22, mas `RF20` a `RF22` **já existem** em `docs/02-requisitos.md` (ambiente de desenvolvimento: ferramentas, Podman e Distrobox, Konsole). Por isso esses números não são usados aqui. O número de cada requisito novo é escolhido pelo dono ao aprová-lo. **Decisão do dono, em aberto.**

## Chaves e mapa de issues
As chaves `CFnn` mantêm o número do identificador da proposta (E-nn) para facilitar a rastreabilidade. Os `#N` das issues novas só existem depois da sincronização.
| Chave | Proposta | Título | Tam. | Marco | Depende de |
|---|---|---|---|---|---|
| {{CF01}} | E-01 | ADR 0004: Configurações, estilo B e KCMs | S | v0.2 | nenhuma (concluída pelo PR que cria o ADR) |
| {{CF02}} | E-02 | Generalizar o esqueleto do KCM (`kcm/<nome>/`) para os demais módulos | S | v0.2 | {{CF01}}, PR #128 |
| {{CF03}} | E-03 | CI de build dos KCMs: matriz por módulo e teste em `resolute-updates` | S | v0.2 | {{CF02}}, PR #128 |
| {{CF04}} | E-04 | CI de teste em Plasma 6 real (VM Wayland, `kcmshell6`, captura de tela) | L | v0.2 | {{CF03}} |
| {{CF10}} | E-10 | `danos-appearance`: `status --json`, `accent` e `blur-strength` | M | v0.2 | {{C7}} |
| {{C9}} | E-11 | **KCM DanOS Aparência** (#37, em fatias): a fatia 1 (tema, vidro, Desfazer) é o PR #128 | L | v0.2 | {{CF10}} (fatia 2) |
| {{CF12}} | E-12 | KCM Aparência: intensidade do blur, estado sem 3D e Desfazer estendido | M | v0.2 | {{C9}}, {{CF10}} |
| {{CF13}} | E-13 | KCM Aparência: pt-BR e en-US, teclado e leitor de tela | S | v0.2 | {{C9}} |
| {{CF14}} | E-14 | Pacote do KCM (`danos-appearance-kcm`) na ISO, ícone e retirada do lançador antigo | S | v0.2 | {{C9}}, {{A9}}, {{C11}} |
| {{CF15}} | E-15 | Testes do KCM de Aparência em Plasma real | M | v0.2 | {{CF04}}, {{CF12}} |
| {{CF16}} | E-16 | KCM Painel e Dock, parte 1: ler e gravar posição, tamanho e flutuação | L | v0.3 | {{CF02}} |
| {{CF17}} | E-17 | KCM Painel e Dock, parte 2: layouts predefinidos, prévia e reverter | L | v0.3 | {{CF16}} |
| {{CF18}} | E-18 | Página Privacidade do DanOS | M | v0.2 | {{CF02}}, {{F1}} |
| {{CF19}} | E-19 | Página Snapshots (Btrfs com Timeshift ou Snapper) | L | v0.3 | {{CF02}}, {{D8}} |
| {{CF20}} | E-20 | Página Sobre o DanOS | S | v0.2 | {{CF02}} |

Marcos conforme `docs/04-roadmap.md`: v0.2 reúne o app de Aparência (RF13); v0.3 reúne os snapshots (RF33). Painel e Dock não tem requisito no roadmap, então o marco v0.3 é **provisório** e depende da pergunta 4 abaixo. Privacidade ({{CF18}}) e Sobre ({{CF20}}) também não constam do roadmap (RNF06, RNF07 e RNF08 não aparecem em nenhum marco); o marco v0.2 delas é **provisório**, para acompanhar o épico, até o dono aprovar os requisitos novos (pergunta 10).

Total: 15 issues (14 novas e a {{C9}} reescrita): 6 S, 4 M e 5 L. Nenhuma é XL.

## Ordem sugerida e caminho crítico
- Fundação: {{CF01}}, {{CF02}}, {{CF03}}, {{CF04}}, em paralelo com {{CF10}}.
- Aparência (fecha a {{C9}}): {{C9}}, {{CF12}}, {{CF13}}, {{CF14}}, {{CF15}}.
- Em paralelo, depois da {{CF02}}: {{CF16}} e {{CF17}}, {{CF18}}, {{CF19}}, {{CF20}}.
- Caminho crítico da Aparência: {{CF10}}, fatia 2 da {{C9}}, {{CF12}}, {{CF15}} (que também precisa de {{CF02}}, {{CF03}} e {{CF04}}).

## Definição de pronto do épico (Fases 0 e 1)
- [ ] Cada KCM do DanOS (`kcm/<nome>/`) compila no CI em contêiner `ubuntu:26.04` e instala na ISO, sem pacotes `-dev` na imagem (RNF02, RNF05).
- [ ] O KCM "DanOS Aparência" aparece em Configurações do Sistema e faz tudo o que o `danos-appearance` faz, sem duplicar lógica (RF11 a RF14).
- [ ] Teste em Plasma 6 real (VM Wayland) abre cada KCM do DanOS com `kcmshell6` e guarda captura de tela.
- [ ] Textos em pt-BR e en-US (RNF07). Navegação por teclado completa nos KCMs do DanOS.
- [ ] Nenhuma página do DanOS coleta ou envia dados (RNF06).
- [ ] RAM em repouso continua abaixo de 700 MiB (RNF01), medida antes e depois.
- [ ] Todas as decisões de design pendentes foram respondidas pelo dono ou estão marcadas como provisórias na interface entregue.

## Dados verificados
Fonte principal: proposta de 2026-12-17 (pesquisa feita sobre o arquivo oficial do Ubuntu `resolute` e a documentação do KDE). Os dados brutos (índices de pacotes e lista de `kcm_*`) ficam fora do repositório. Convenção da proposta: **[V]** verificado em fonte pública citada, **[NV]** não verificado. Os itens **[V]** sem marca "na `main`" vêm da proposta, que fica fora do repositório, e não foram reconferidos na revisão do PR #129.
- **[V]** Pacotes de desenvolvimento de KCM no 26.04 (índice `Packages.gz` de `universe` do `resolute`): `libkf6kcmutils-dev` 6.24.0-0ubuntu1, `libkirigami-dev` 6.24.0-0ubuntu1, `qml6-module-org-kde-kcmutils` 6.24.0-0ubuntu1, `qt6-declarative-dev` 6.10.2+dfsg-3, `libkf6i18n-dev`, `extra-cmake-modules` e `libkf6config-dev` 6.24.0-0ubuntu1.
- **[V]** Como um KCM é feito no Plasma 6: KPackage com a interface QML e biblioteca C++ com a lógica; QtWidgets não é recomendado; carregável por `systemsettings`, `plasma-settings` ou `kcmshell6`. Fonte: `develop.kde.org/docs/features/configuration/kcm/` (lida na pesquisa de 2026-12-17).
- **[V]** O arquivo `resolute` traz mais de 60 módulos `kcm_*` (lista extraída do `Contents-amd64`). A proposta cita `systemsettings` 6.6.4 (`release`) e 6.6.7 (`-updates`) e `kde-config-flatpak` 6.6.4, **sem reconferência nesta revisão**; o ADR 0003 dá 6.6.6 para `plasma-desktop` na ISO (**a confirmar** a versão do `systemsettings`).
- **[V]** A KDE já reorganizou a barra lateral do `systemsettings` no Plasma 6 (MR !259, 2023).
- **[V, na `main`]** `danos-appearance` hoje aceita `dark`, `light`, `blur on\|off`, `status` e `apply` (`iso/config/includes.chroot/usr/bin/danos-appearance`, linhas 8 a 15 e 100 a 114). Não tem cor de destaque, intensidade do blur, saída `--json` nem `undo`.
- **[V, na `main`]** `design/tokens.json` define 5 cores de destaque (`accent-variants`: blue, violet, pink, green, orange) e `glass.blur-strength` = 8 na escala 1 a 15 de `docs/05-design-visual.md`.
- **[A confirmar]** Quais pacotes `kde-config-*` e `kcm_*` já estão no manifesto da ISO Kubuntu 26.04.1 (pergunta 7).
- **[A confirmar]** Aparência, texto e visibilidade em desktop de cada KCM no Plasma 6 real. Vários são de Plasma Mobile.
- **[A confirmar]** Se o `systemsettings` 6.6 oferece sugestões e recentes na busca (só importa na Fase 2).

## Categorias do estilo B (provisórias)
Nomes e agrupamento vêm da proposta e **não são decisão de design**: o dono define os nomes finais (pergunta 2). Os grupos abaixo são a sugestão da proposta para o estilo B.
| Grupo | Categorias provisórias |
|---|---|
| Conectividade | Rede e Internet, Bluetooth e Dispositivos |
| Pessoal | Aparência, Painel e Dock, Janelas (Área de Trabalho e Janelas), Aplicativos, Entrada, Idioma e Hora, Acessibilidade |
| Sistema | Telas e Som, Energia e Bateria, Contas e Segurança (inclui Privacidade), Sistema e Sobre (inclui Snapshots) |
A categoria "Início" (página de entrada) é da Fase 2 e não é entregue agora. Na Fase 1, cada KCM novo do DanOS deve aparecer em uma categoria já existente do `systemsettings` (**a confirmar** no spike da {{C9}}); o reagrupamento é da Fase 2.

## Decisões de design pendentes do dono
Nenhuma é decidida aqui. Cada issue lista as suas.
1. Nomes finais das categorias e dos grupos da barra lateral (pt-BR e en-US).
2. Ícones das categorias e das páginas (coloridos ou monocromáticos) e o ícone dos módulos do DanOS ({{C11}}).
3. Densidade, espaçamentos, raio de cantos, tipografia e cores das páginas dos KCMs. Até a decisão, valem `docs/05-design-visual.md` e `design/tokens.json`.
4. Limites da intensidade do blur oferecidos ao usuário (a escala do KWin é 1 a 15, padrão 8).
5. Quais layouts predefinidos de Painel e Dock existem e como se chamam (risco de marca nas comparações).
6. Comportamento visual de Desfazer (aviso, contagem regressiva, posição).

## Perguntas em aberto
A pergunta 1 da proposta (estilo) está **decidida** (estilo B). As perguntas 2 a 13 continuam **em aberto** e aguardam o dono.
| # | Pergunta | Situação | Onde afeta |
|---|---|---|---|
| 2 | Aceitar os nomes de categoria da proposta ou o dono define? | Em aberto | Todas as issues (textos provisórios) |
| 3 | 13 categorias é demais? Fundir "Idioma e Hora" e "Acessibilidade" em "Sistema"? | Em aberto | Fase 2 |
| 4 | Painel e Dock entra agora (E-16, E-17) ou depois da Aparência? Quais layouts e quais nomes? | Em aberto. {{CF16}} e {{CF17}} estão especificadas por constarem da Fase 1 da proposta, mas podem ser adiadas | {{CF16}}, {{CF17}} |
| 5 | Renomear a #37 para "KCM DanOS Aparência" e reescrever o texto | Em aberto para confirmação: o texto da {{C9}} já foi ajustado a pedido do dono | {{C9}} |
| 6 | Decidir "fork ou não" do `systemsettings` só depois do spike da Fase 2? | Em aberto | Fase 2 |
| 7 | Quais pacotes `kde-config-*` e `kcm_*` já estão no manifesto da ISO 26.04.1? Os que faltam entram na ISO (RNF02)? | Em aberto (a confirmar no manifesto) | {{CF14}}, {{CF18}}, {{CF19}} |
| 8 | O `systemsettings` 6.6 permite sugestões e recentes na busca? Contribuir upstream ou manter camada do DanOS? | Em aberto | Fase 2 |
| 9 | Privacidade: desligar `kcm_feedback` e `kcm_whoopsie` por padrão e esconder as páginas, ou mostrá-las com o estado "desligado"? | Em aberto | {{CF18}} |
| 10 | Aprovar os requisitos novos (Novo A a F, sem número definitivo) ou reaproveitar os existentes? Os números RF20 a RF22 sugeridos pela proposta já existem com outro assunto e não serão usados | Em aberto | {{CF16}}, {{CF17}}, {{CF18}}, {{CF20}} |
| 11 | Apps de terceiros (KDE Connect, Kup, Discover) ficam nas categorias do DanOS ou como links? | Em aberto | Fase 2; {{CF19}} (Kup e Timeshift) |
| 12 | Critério "100% navegável por teclado e leitor de tela" já na Fase 1? | Em aberto. Está como critério de aceite **provisório** em {{CF13}} | {{CF13}} |
| 13 | Que dados o dono aceita como gatilho para "ir" na Fase 3? | Em aberto | Fase 3 |

## Riscos
| Risco | Mitigação |
|---|---|
| KCM em C++ exige `libkf6kcmutils-dev`, `libkirigami-dev` e `qt6-declarative-dev` no build | Build em contêiner `ubuntu:26.04` com versões fixadas (RNF05); pacotes `-dev` fora da ISO (RNF02) ({{CF03}}) |
| Nada do `systemsettings` roda em CI sem sessão gráfica | {{CF04}}: VM com Wayland, `kcmshell6` e captura de tela. Testes manuais registrados em `docs/testes` |
| ABI/API do KCM muda entre versões do KF6 (ISO em KF 6.24; `-updates` do Plasma em 6.6.7) | Faixa de versão no `Depends` do `.deb` e teste em `resolute-updates` ({{CF03}}) |
| Páginas coletoras (`kcm_feedback`, `kcm_whoopsie`) podem enviar dados | Auditoria em {{CF18}} e em {{F1}} |
| Painel e Dock depende do formato interno do Plasma, que não é API estável **[a confirmar]** | Preferir a API de scripting do Plasma a editar arquivo; spike dentro de {{CF16}} |
| Escopo grande (o KDE já cobre mais de 60 módulos) | Começar pela Aparência, medir, só então liberar o resto. Fases 2 e 3 não entram |
| Marca: copiar nomes e layouts de Windows, macOS ou Zorin | Usar só a ideia; nomes e arte próprios; conferir `TRADEMARKS.md` |
| Promoção ou anúncio dentro de Configurações (lição do Zorin Appearance) | Proibido pelo RNF06 e pela boa prática: nenhuma página mostra promoção |
| O script `sync-spec-issues.ps1` só trata como épico as chaves do `backlog.json` e a `EJ` | A lista de issues filhas está escrita à mão em "Chaves e mapa de issues". Ajustar o script ou aceitar a lista manual ao sincronizar |
| Uso de RAM pela Fase 2 (daemon de busca) | Fora de escopo agora. Medir RNF01 antes e depois de cada KCM |

## Referências
- Proposta de 2026-12-17 (documento de pesquisa mantido fora do repositório pelo coordenador do projeto).
- `develop.kde.org/docs/features/configuration/kcm/` e `invent.kde.org/plasma/systemsettings/-/merge_requests/259`.
- `docs/decisoes/0003-base-ubuntu-e-plasma.md` (base e somente Wayland) e `docs/decisoes/0004-configuracoes-estilo-b-e-kcms.md`.
