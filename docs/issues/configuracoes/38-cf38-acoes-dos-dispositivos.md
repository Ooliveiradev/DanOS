---
key: CF38
parent: ECF
title: Página Ações dos dispositivos (o que fazer ao conectar pendrive, celular e cartão)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefa proposta RF26-37), RNF06, RNF07
**Dependências:** {{CF22}}, {{CF29}} (que deixou a página `device-actions` indisponível, PR #179). **Marco:** v0.3 (`docs/04-roadmap.md`).

## Problema
No Windows, "Reprodução automática" deixa escolher o que acontece ao conectar um pendrive, um cartão de memória ou um celular. No Plasma isso é o módulo `kcm_solid_actions`, que é QtWidgets: o `ModuleHost` não o carrega e a página `device-actions` do app aparece como indisponível (PR #179). Sem a página própria, mudar a ação ao conectar exige o `systemsettings` do KDE.

## Dados verificados
- **[V]** `kcm_solid_actions.so` está em `.../plasma/kcms/systemsettings_qwidgets/` no pacote `plasma-desktop` (4:6.6.4-0ubuntu1 em `resolute`; 4:6.6.7-0ubuntu0.1 em `resolute-updates`); o modelo `usr/share/kcmsolidactions/solid-action-template.desktop` vem em `plasma-desktop-data`. Fonte: `Contents-amd64` do `resolute`, 2026-12-19.
- **[V]** A sonda do PR #179 (teste `devicehost`) confirma que o `ModuleHost` o recusa como QtWidgets (`not-a-qml-kcm`); `docs/configuracoes-paginas.md`, "Estado após o CF29".
- **[V]** Existem o applet `org.kde.plasma.devicenotifier` e os plugins kded `devicenotifications` e `soliduiserver`, todos em `plasma-workspace` (mesma fonte). **[NV]** Que sejam eles que mostram e executam as ações ao conectar no Plasma 6.6: é o que o spike da primeira tarefa confirma.
- **[V]** `libkf6solid6` 6.24.0-0ubuntu1 (`resolute`) existe; é a biblioteca de hardware (Solid) usada pelo KDE.
- **[NV]** Formato e pasta dos arquivos de ação. A suposição é um `.desktop` por ação, com a chave `X-KDE-Solid-Predicate` e a lista de comandos, em `~/.local/share/solid/actions/` (usuário) e `/usr/share/solid/actions/` (sistema); o `Contents-amd64` do `resolute` não listou arquivos de ação do sistema, então quais ações vêm de fábrica **não foi confirmado**. Primeira tarefa: ler o código do `kcm_solid_actions` (ramo `Plasma/6.6`) e conferir numa VM.
- **[NV]** Se o applet do dispositivo no Plasma 6.6 ainda lê esses arquivos da mesma forma, ou se a ação ao conectar passou a ser guardada em outro lugar (por exemplo, no próprio `kded_devicenotifications`). Decide o desenho do motor.
- **[NV]** Se o `kcm_device_automounter` (montagem automática) se relaciona com estas ações: é o tema da issue {{CF39}}.

## Escopo
Página própria `device-actions` (`source: {"type": "qml"}`) com, por tipo de dispositivo (pendrive e disco externo, cartão de memória, celular, câmera por MTP ou PTP, CD ou DVD: a lista final sai do Solid e é **a confirmar**):
- Escolher a ação ao conectar: abrir no gerenciador de arquivos, importar fotos, perguntar sempre ou não fazer nada (lista de opções **a confirmar** pelo que o Solid oferece).
- Listar as ações existentes (do sistema e do usuário), mostrando de onde vêm.
- Adicionar uma ação nova do usuário a partir do modelo e remover as do usuário.
- Restaurar o padrão do usuário.

## Fora de escopo
- Montagem automática de discos: {{CF39}}.
- Editor livre de predicados Solid e de linhas de comando (é a parte "avançada" do módulo do KDE): só as ações predefinidas por tipo entram, sem escrever comando. Se o dono quiser o editor completo, vira issue própria.
- Scanner e câmera: {{CF40}}.

## Especificação
- **Motor:** classe C++ (`SolidActionsBackend`, nome provisório) em `settings/src` que lê as ações do sistema, grava e remove só as do usuário e nunca toca em `/usr`. Escrita atômica (arquivo temporário e `rename`). A página QML só chama o motor.
- **Sem terminal e sem privilégio:** só arquivos do usuário; nenhuma ação privilegiada, logo sem `polkit`.
- **Estados:** sem ações de sistema encontradas, lista só as do usuário e mostra o fato; arquivo do usuário inválido aparece marcado como "inválido" e não derruba a página; nunca erro silencioso.
- **Pacotes:** `plasma-desktop` e `plasma-workspace` já estão na ISO: `kde-plasma-desktop` (em `desktop.list.chroot`) depende deles (`Depends` de `kde-plasma-desktop` 5:166ubuntu2, `Packages.gz` do `resolute`, 2026-12-19); nenhum pacote novo.
- **Busca:** opção `device-actions/action-on-connect` (id reservado no mapa) com `anchor` e palavras-chave em pt-BR e en-US ("pendrive", "cartão de memória", "reprodução automática", "autoplay"; os dois últimos já cobrem a página no catálogo).
- **Catálogo:** `source` passa de `kcm` para `qml`; ícone Breeze do catálogo, provisório.
- **Plano de PRs:** um PR.

## Tarefas
- [ ] Spike: ler o `kcm_solid_actions` do ramo `Plasma/6.6`, anotar formato e pastas dos arquivos de ação e como o Plasma decide qual ação roda ao conectar; conferir numa VM
- [ ] Motor `SolidActionsBackend` com leitura, gravação atômica e remoção das ações do usuário
- [ ] Página QML `device-actions` e troca da entrada no catálogo
- [ ] Opções de busca, textos pt-BR e en-US, teclado e leitor de tela
- [ ] Atualizar o mapa `docs/configuracoes-paginas.md` com a página entregue (RF26-37 é **proposta**: só vira tarefa do RF26 se o dono alterar o requisito)
- [ ] Roteiro com pendrive, cartão e celular reais (dono)

## Critérios de aceite
- [ ] Em `$HOME` temporário, escolher "abrir no gerenciador de arquivos" para pendrives grava o arquivo de ação do usuário e a releitura pelo motor devolve a mesma escolha, confirmada por leitura independente do arquivo (RF26-37)
- [ ] Remover uma ação do usuário apaga só o arquivo dela; arquivos do sistema ficam intactos (teste com diretório do sistema somente leitura)
- [ ] Arquivo do usuário inválido aparece marcado e não impede a página de abrir
- [ ] Reabrir o app mostra as mesmas escolhas
- [ ] A página não executa nenhum comando de ação nem abre terminal (teste: nenhuma chamada a `QProcess` no motor)
- [ ] A busca acha a página por "pendrive" e "autoplay" (testes `search` já existentes continuam verdes) e a nova opção por pt-BR e en-US
- [ ] Textos em pt-BR e en-US; teclado completo
- [ ] Nenhum dado coletado nem enviado e nenhuma conexão de rede pela página (RNF06)
- [ ] Com dispositivo real, "ao conectar, a ação escolhida roda" consta "não executado" com o roteiro, nunca como aprovado

## Decisões de design pendentes do dono
Ícones por tipo de dispositivo (Breeze, provisórios); nomes e ordem das ações; textos finais; se o editor completo de ações avançadas entra.

## Riscos
- O formato ou o local das ações mudou no Plasma 6.6 e a suposição acima está errada. Mitigação: o spike é a primeira tarefa; se mudou, a spec é reescrita antes do código.
- Comportamento só visível com dispositivo real. Mitigação: motor testado com arquivos; roteiro ao dono.
- Sobreposição com {{CF39}} (as duas mexem em "o que acontece ao conectar"). Mitigação: ordem de PRs (CF38 antes) e uma única sub-seção "Armazenamento removível" na barra lateral, **decisão de disposição do dono**.
