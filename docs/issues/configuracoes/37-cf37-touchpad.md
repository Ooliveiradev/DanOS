---
key: CF37
parent: ECF
title: Página Touchpad (toque para clicar, rolagem, velocidade) com a API do KWin
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (RF26-13, metade do touchpad, e a tarefa proposta RF26-36), RNF01, RNF06, RNF07
**Dependências:** {{CF22}} (shell e catálogo), {{CF29}} (que deixou a página `touchpad` indisponível, PR #179). **Marco:** v0.3 (Configurações, `docs/04-roadmap.md`).

## Problema
O `kcm_touchpad` do Plasma 6.6 é um `KCModule` que embrulha o QML e não é um `KQuickConfigModule`: o `ModuleHost` o recusa com o motivo `not-a-qml-kcm` e a página Touchpad do app aparece como indisponível (PR #179, `notQml()`). Por isso a metade "rolagem do touchpad" do RF26-13 não é cumprida pelo app: a pessoa teria de abrir o `systemsettings` do KDE. Num notebook, tocar para clicar e escolher a rolagem são das primeiras configurações que se procura.

## Dados verificados
- **[V]** `kcm_touchpad.so` está em `usr/lib/x86_64-linux-gnu/qt6/plugins/plasma/kcms/systemsettings/` (não em `systemsettings_qwidgets/`) no pacote `plasma-desktop`, junto com `kcm_touchpad_init.so` (`plasma/kcminit/`). Fonte: `Contents-amd64` do `resolute`, consultado em 2026-12-19. `plasma-desktop` 4:6.6.4-0ubuntu1 (`resolute`) e 4:6.6.7-0ubuntu0.1 (`resolute-updates`); `kwin-wayland` nas mesmas versões.
- **[V]** O app não o hospeda: a sonda do job `settings` (teste `devicehost`) do PR #179 mostra `not-a-qml-kcm` para `kcm_touchpad` (`docs/configuracoes-paginas.md`, "Estado após o CF29").
- **[V]** O backend do próprio `kcm_touchpad` em Wayland fala com o KWin por D-Bus de sessão: serviço `org.kde.KWin`, objeto `/org/kde/KWin/InputDevice`, interface `org.kde.KWin.InputDeviceManager` (propriedade `devicesSysNames`, sinais `deviceAdded` e `deviceRemoved`); cada dispositivo em `/org/kde/KWin/InputDevice/<sysName>`, interface `org.kde.KWin.InputDevice`, propriedade `touchpad` (booleana) para filtrar touchpads. Fonte: `kcms/touchpad/backends/kwin_wayland/kwinwaylandbackend.cpp`, ramo `Plasma/6.6` do `plasma-desktop` (invent.kde.org), lido em 2026-12-19.
- **[V]** Propriedades da interface `org.kde.KWin.InputDevice` (ramo `Plasma/6.6` do KWin, `src/backends/libinput/device.h`): `name`, `sysName`, `enabled`, `supportsDisableEvents`, `tapToClick`, `naturalScroll` (com `supportsNaturalScroll`), `scrollTwoFinger` (com `supportsScrollTwoFinger`), `scrollEdge`, `scrollOnButtonDown`, `scrollFactor`, `pointerAcceleration` (com `supportsPointerAcceleration`), `pointerAccelerationProfileFlat` e `...Adaptive`, `disableWhileTyping` (com `supportsDisableWhileTyping`), `disableEventsOnExternalMouse` (com `supportsDisableEventsOnExternalMouse`), `leftHanded`, `middleEmulation`, `tapAndDrag`, `tapDragLock`, `clickMethodAreas`, `clickMethodClickfinger`. Cada uma tem `...EnabledByDefault` ou `default...` para o botão "padrões".
- **[V]** O KWin persiste sozinho: cada setter chama `Device::writeEntry`, que faz `m_config.writeEntry(...)` e `m_config.sync()` (`src/backends/libinput/device.cpp`, ramo `Plasma/6.6` do KWin, lido em 2026-12-19). Quem grava, portanto, é o KWin e não a página. O mesmo `writeEntry` retorna sem gravar se `m_config` não for válido (ou durante o carregamento): por isso a página relê a propriedade depois de escrever.
- **[V]** O grupo de gravação de cada dispositivo é `Libinput` / `<vendor>` / `<product>` / `<name>` (`device.cpp` e `connection.cpp`, mesmo ramo; chaves como `TapToClick` e `NaturalScroll`).
- **[V]** O DanOS é só Wayland (`docs/decisoes/0003-base-ubuntu-e-plasma.md`); o backend X11 do `kcm_touchpad` não se aplica.
- **[NV]** Nome do **arquivo** em que o KWin grava (a suposição é `kcminputrc`; o `KSharedConfig` é entregue ao `Connection` por quem o cria e não foi lido): conferir no spike da Tarefa 1, porque o critério de aceite lê o valor de forma independente.
- **[NV]** Versão do Plasma na ISO: o ADR 0003 cita 6.6.6, o arquivo `resolute` tem 6.6.4 e o `resolute-updates` 6.6.7 (`plasma-desktop` e `kwin-wayland`, `Packages.gz`, 2026-12-19). A API foi lida no ramo `Plasma/6.6`, não numa versão empacotada: o spike confere na versão da ISO.
- **[NV]** Faixa e passo de `pointerAcceleration` (libinput usa -1 a 1; conferir o que o KWin aceita e o padrão por dispositivo).
- **[NV]** Que o contrato D-Bus `org.kde.KWin.InputDevice` se mantém entre 6.6.4 e 6.6.7 e no 6.7: não é API publicada como estável.
- **[NV]** Comportamento com touchpad real (gestos, rolagem de dois dedos). Sem touchpad em VM de CI.

## Escopo
Página própria `touchpad` (`source: {"type": "qml"}`, QML nosso) que substitui a entrada `kcm_touchpad` do catálogo. Controles por touchpad:
- Ligar e desligar o touchpad.
- Toque para clicar (e arrastar com toque, se a opção couber sem sobrecarregar a página: **a confirmar**).
- Rolagem natural (invertida) e rolagem com dois dedos.
- Velocidade do ponteiro.
- Desligar o touchpad ao digitar (`disableWhileTyping`).
- Desligar o touchpad quando houver mouse externo (`disableEventsOnExternalMouse`).
- "Restaurar padrões" usando os valores `...EnabledByDefault` do KWin.
- Mais de um touchpad: seletor do dispositivo.

## Fora de escopo
- Mouse (já hospedado, `kcm_mouse`), teclado e demais páginas do CF29.
- Gestos de três e quatro dedos, calibração, botão de rolagem, método de clique, mão esquerda e emulação do botão do meio: ficam como opções futuras (**a confirmar** com o dono se entram).
- Backend X11 (fora de plataforma).
- Gravar `kcminputrc` pelo app: quem grava é o KWin.

## Especificação
- **Motor:** uma classe C++ (`TouchpadBackend`, nome provisório) em `settings/src`, só com Qt DBus, que lista os dispositivos com `touchpad == true` em `org.kde.KWin.InputDeviceManager`, lê e escreve as propriedades acima e assina `deviceAdded` e `deviceRemoved`. A página QML só chama o motor e nunca fala D-Bus nem grava arquivo (regra do épico).
- **Aplicar na hora:** cada controle chama o setter do KWin, que aplica e persiste. Se a escrita falhar (D-Bus recusa), o controle volta ao valor lido e a página mostra o motivo; nunca erro silencioso.
- **Estados:** sem touchpad, "Nenhum touchpad encontrado"; sem `org.kde.KWin` no barramento de sessão (sessão sem KWin), a página mostra o motivo (o campo `needs` do catálogo hoje só vale para `source` `kcm`, **[V]** em `settings/README.md`; a página sonda o nome `org.kde.KWin` ela mesma, ou o PR estende o `needs`, o que é mudança no shell e fica explícita no PR); propriedade `supports...` falsa, controle desabilitado com a razão.
- **Busca:** registrar as opções do RF26 na página (`touchpad/touchpad-scroll` e `touchpad/tap-to-click`, com `anchor` e palavras-chave em pt-BR e en-US). O id reservado `devices/touchpad-scroll` do mapa passa para `touchpad/touchpad-scroll` (ids são provisórios até a página existir).
- **Catálogo:** a entrada `touchpad` troca `source` de `kcm` para `qml`; o ícone continua o do catálogo (Breeze, `preferences-desktop-touchpad`). Textos em en-US com tradução pt-BR (o teste `catalog` exige).
- **Pacotes:** nenhum novo. `kwin-wayland` já vem com o Plasma.
- Teclado completo; leitor de tela com rótulo por controle.
- **Plano de PRs:** um PR (cabe em cerca de 1500 linhas: motor, QML, testes, docs).

## Tarefas
- [ ] Spike curto: ler e escrever as propriedades num KWin real (VM Wayland do CF04) e anotar onde o KWin grava (nome do arquivo e do grupo), o intervalo da velocidade e as propriedades `supports...` de um touchpad virtual
- [ ] Motor `TouchpadBackend` (Qt DBus) com lista, leitura, escrita, padrões e sinais
- [ ] Serviço D-Bus de teste que imita `org.kde.KWin.InputDevice` no barramento de sessão privado
- [ ] Página QML `touchpad` e troca da entrada no catálogo
- [ ] Opções de busca, textos pt-BR e en-US, teclado e leitor de tela
- [ ] Atualizar o mapa `docs/configuracoes-paginas.md` com a página entregue (RF26-36 é **proposta**: só vira tarefa do RF26 se o dono alterar o requisito; a RF26-13 já está na lista fixa)
- [ ] Roteiro com touchpad real (dono)

## Critérios de aceite
- [ ] Com o serviço D-Bus de teste, ligar "Toque para clicar" na página faz `tapToClick` ler `true` no serviço, e desligar lê `false` (RF26-36)
- [ ] Idem para rolagem natural, rolagem com dois dedos, velocidade, desligar ao digitar e desligar com mouse externo, um teste por controle
- [ ] Fechar e reabrir a página relê os valores do KWin e mostra os mesmos, confirmado por leitura independente do serviço (não pela página); onde o KWin grava fica registrado no PR (RF26-13, rolagem do touchpad)
- [ ] Sem touchpad, a página mostra "Nenhum touchpad encontrado" e nenhum erro; sem `org.kde.KWin`, a página mostra o motivo
- [ ] Com `supports...` falso, o controle fica desabilitado com a razão
- [ ] Escrita recusada pelo serviço de teste devolve o controle ao valor anterior e mostra a mensagem
- [ ] A busca acha `touchpad/touchpad-scroll` e `touchpad/tap-to-click` por consultas em pt-BR e en-US
- [ ] A página não grava arquivo de configuração (revisão do diff e teste que monta `$HOME` temporário somente leitura)
- [ ] Textos em pt-BR e en-US; teclado completo; RNF01: nenhum processo residente novo
- [ ] Nenhum dado coletado nem enviado e nenhuma conexão de rede pela página (RNF06): só D-Bus de sessão local
- [ ] Itens que exigem touchpad real constam "não executado" com o roteiro, nunca como aprovados

## Decisões de design pendentes do dono
Ícone (hoje o Breeze `preferences-desktop-touchpad` do catálogo, provisório); disposição e ordem dos controles; textos finais; slider contínuo ou passos para a velocidade; aplicar cada controle na hora (como na especificação, provisório) ou com botão Aplicar; se opções avançadas (gestos, método de clique, mão esquerda) entram nesta página.

## Riscos
- A interface D-Bus do KWin não é API estável. Mitigação: faixa de versão no `Depends`, teste de contrato em `resolute` e `resolute-updates` (CF03) e página indisponível com motivo se faltar uma propriedade.
- Sem touchpad nem compositor no CI. Mitigação: serviço D-Bus de teste, VM do CF04 para o spike e roteiro ao dono.
- Duplicar lógica do KCM do KDE. Mitigação: o motor é só o cliente da API do KWin; nenhuma regra de negócio própria.
- O KWin pode não aplicar uma propriedade que ele anuncia. Mitigação: reler a propriedade depois de escrever e mostrar o valor efetivo.
