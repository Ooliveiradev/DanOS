---
key: CF39
parent: ECF
title: Montagem automática de discos (kcm_device_automounter): catálogo ou página própria
labels: type: feature | area: theme | priority: low
milestone: 2
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefa proposta RF26-38), RNF06, RNF07
**Dependências:** {{CF22}}, {{CF29}} (PR #179 deixou `kcm_device_automounter` fora da entrega). {{CF38}} (mesma área, ordem sugerida). **Marco:** v0.3 (`docs/04-roadmap.md`).

## Problema
No Plasma, a montagem automática de pendrives, cartões e discos externos tem um módulo próprio, `kcm_device_automounter`. O PR #179 o deixou de fora: o mapa o chama de QtWidgets. Sem a página, quem quer que o disco externo só monte quando a pessoa pedir (ou que monte ao entrar na sessão) precisa abrir o `systemsettings` do KDE.

## Dados verificados
- **[V]** `kcm_device_automounter.so` está em `.../plasma/kcms/systemsettings_qwidgets/` do pacote `plasma-desktop` (4:6.6.4-0ubuntu1 em `resolute`; 4:6.6.7-0ubuntu0.1 em `resolute-updates`). O plugin kded `device_automounter.so` está no mesmo pacote (`.../plugins/kf6/kded/`). Fonte: `Contents-amd64` do `resolute`, 2026-12-19. Dois outros módulos do mesmo diretório `systemsettings_qwidgets/` foram recusados pelo `ModuleHost` como não QML: `kcm_solid_actions` (sonda do PR #179) e `kcm_networkmanagement` (ADR 0006). Isso indica, mas não prova, que o `kcm_device_automounter` também é.
- **[NV]** Se o `kcm_device_automounter` é QML: **a conclusão provável é "não"**, por estar em `systemsettings_qwidgets/`, mas só vale depois da sonda do `ModuleHost` (a mesma do teste `devicehost` do #179) com o `plasma-desktop` de `resolute`. A Tarefa 1 decide o caminho:
  - se carregar (`ok`): só registrar a página no catálogo (`source: kcm`), e a issue fecha como S;
  - se `not-a-qml-kcm` (esperado): página própria, como especificado abaixo.
- **[NV]** Arquivo e chaves de configuração do kded (a suposição, de memória do autor, é `kded_device_automounterrc` com `AutomountEnabled`, `AutomountOnLogin`, `AutomountOnPlugin` e `AutomountUnknownDevices`, mais um grupo por dispositivo conhecido): conferir no código do ramo `Plasma/6.6` do `plasma-desktop` antes de usar qualquer nome.
- **[NV]** Se o `udisks2` (4:2.10.91 em `resolute`) é quem monta e se a montagem no login, no Plasma 6.6, passa só pelo kded. O `Packages.gz` de `resolute` lista `udisks2` 2.10.91-1ubuntu2 **[V]**, mas o fluxo de montagem **[NV]**.
- **[V]** `libkf6solid6` 6.24.0-0ubuntu1 existe, para listar dispositivos.

## Escopo
Se a página for própria:
- Interruptor geral "Montar discos removíveis automaticamente".
- "Montar ao entrar na sessão" e "Montar ao conectar" (os dois controles que o módulo do KDE oferece, nomes finais **a confirmar**).
- Opção de dispositivos desconhecidos.
- Lista de dispositivos já vistos, com a escolha por dispositivo (automático, só ao pedir) e um botão para esquecer o dispositivo.

## Fora de escopo
- A ação ao conectar (abrir no gerenciador, importar fotos): {{CF38}}.
- Montar, desmontar ou formatar um disco manualmente: é o gerenciador de arquivos e o futuro "Armazenamento" ({{CF26}}).
- Discos internos e partições de outros sistemas (dual boot, RF90): nada do que a página faz muda a montagem deles.
- Criptografia (LUKS, BitLocker): sem mudança.

## Especificação
- **Motor:** a página fala com o arquivo de configuração do kded por `KConfig` (as chaves da Tarefa 1) e só o kded age. Nenhuma montagem é feita pelo app, nenhuma chamada a `udisksctl` ou `mount`. A página QML só chama o motor (`AutomounterBackend`, nome provisório).
- **Sem terminal e sem privilégio:** configuração do usuário; sem `polkit`.
- **Aplicar:** mudar um interruptor grava na hora; o kded relê a configuração, ou o motor chama o D-Bus do kded se isso for necessário (**[NV]**, definido no spike).
- **Estados:** sem o kded `device_automounter` no `kded6` (pacote ausente), página indisponível com o motivo; configuração ausente mostra os padrões do KDE.
- **Pacotes:** `plasma-desktop` já está na ISO; nenhum novo.
- **Busca:** `device-actions` já responde por "autoplay"; a página nova registra `automount/automount-on-plug` (id reservado no mapa) com palavras-chave pt-BR e en-US ("montar", "pendrive", "disco externo", "automount").
- **Disposição:** uma página própria `automount`, ou a mesma página que {{CF38}} em duas seções (**decisão de design do dono**).
- **Plano de PRs:** um PR; S se a sonda mostrar QML.

## Tarefas
- [ ] Sonda do `ModuleHost` com `kcm_device_automounter` (resultado `ok` ou `not-a-qml-kcm`) e ler o código do módulo para fixar o arquivo, o grupo e as chaves
- [ ] Se `ok`: registrar a entrada no catálogo e fechar; senão, seguir
- [ ] Motor `AutomounterBackend` com leitura e escrita da configuração do kded
- [ ] Página QML, entrada no catálogo e opções de busca
- [ ] Textos pt-BR e en-US, teclado e leitor de tela
- [ ] Atualizar o mapa `docs/configuracoes-paginas.md` com a página entregue (RF26-38 é **proposta**: só vira tarefa do RF26 se o dono alterar o requisito)
- [ ] Roteiro com pendrive e disco externo reais (dono)

## Critérios de aceite
- [ ] A sonda registra no PR o resultado do `kcm_device_automounter` no `resolute` (`ok` ou `not-a-qml-kcm`) e a decisão segue dele
- [ ] Desligar "Montar ao conectar" na página grava a chave correspondente e a leitura independente do arquivo mostra o novo valor; ligar volta ao anterior (RF26-38)
- [ ] Reabrir o app mostra os mesmos valores
- [ ] Sem o kded do automounter, a página fica indisponível com o motivo, sem erro
- [ ] O app nunca chama `mount`, `udisksctl` nem abre terminal (teste e revisão do diff)
- [ ] A busca acha a página por "montar disco" e "automount"
- [ ] Textos em pt-BR e en-US; teclado completo
- [ ] "Disco conecta e monta (ou não) sozinho" consta "não executado" com o roteiro, nunca como aprovado

## Decisões de design pendentes do dono
Ícone (Breeze, provisório); se é página própria ou seção da página de {{CF38}}; textos e nomes finais dos interruptores; padrão do DanOS (montar ao conectar ligado ou desligado: **hoje fica o padrão do KDE**, sem decisão).

## Riscos
- Chaves de configuração diferentes das supostas. Mitigação: a Tarefa 1 as confirma no código antes de qualquer gravação; a página lê os padrões do kded se a chave não existir.
- A montagem automática é conveniência com superfície de ataque (pendrive malicioso). Mitigação: a página não muda o padrão do KDE; qualquer mudança de padrão do DanOS é decisão do dono (o RNF06 só exige não coletar dados; a decisão de padrão é do dono).
- Hardware real: dispositivo removível não existe em VM de CI. Mitigação: motor testado com arquivo e roteiro ao dono.
