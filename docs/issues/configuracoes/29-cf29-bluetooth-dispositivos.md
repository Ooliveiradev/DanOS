---
key: CF29
parent: ECF
title: Página Bluetooth e dispositivos (Bluetooth, impressoras, mouse, teclado e mais)
labels: type: feature | area: theme | priority: medium
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-11 a RF26-13), RF34, RNF07
**Dependências:** {{CF22}}. Usa a decisão do {{CF21}} sobre hospedar KCMs.

## Problema
Parear um fone, adicionar uma impressora e ajustar o mouse são tarefas comuns que o app do Windows reúne em uma página. No KDE ficam em vários módulos, alguns fora do alcance de quem só abre as Configurações.

## Dados verificados
- **[V]** `kcm_bluetooth` (`bluedevil` 4:6.6.4, `resolute-updates` 6.6.7), `kcm_printer_manager` (`print-manager`), `kcm_mouse`, `kcm_touchpad`, `kcm_keyboard`, `kcm_keys`, `kcm_tablet`, `kcm_touchscreen`, `kcm_gamecontroller`, `kcm_solid_actions`, `kcm_device_automounter` (`plasma-desktop`) existem. `kcm_mouse`, `kcm_touchpad` e `kcm_bluetooth` instalam em `systemsettings/` (QML provável **[NV]**).
- **[V]** `libkf6bluezqt-dev` 6.24.0-0ubuntu1 existe; BlueZ é o motor. CUPS é o motor das impressoras.
- RF34: o sistema deve permitir Bluetooth. **[V, na `main`]** `bluez` está em `iso/config/package-lists/desktop.list.chroot`; `cups` **[NV]**, conferir no manifesto.
- **[NV]** Quais módulos carregam no shell ({{CF21}}).

## Escopo
Seções: Bluetooth (ligar, buscar, parear, conectar, remover), Impressoras e scanners (adicionar, padrão, remover, fila), Mouse e touchpad, Teclado, Tablet e toque, Controles de jogo, Armazenamento removível (ação ao conectar).

## Fora de escopo
Câmeras (a confirmar), compartilhamento por KDE Connect (pergunta 11 do épico), drivers de impressora de fabricantes.

## Especificação
- **Caminho preferido:** hospedar os módulos do KDE que carregarem no shell; **plano B** por seção: página própria sobre BlueZ (`BluezQt`), CUPS e a configuração do KWin/libinput.
- **Parear:** PIN ou confirmação exibidos na própria página (agente do BlueZ), sem terminal.
- **Estados:** sem adaptador Bluetooth, "Nenhum adaptador"; sem impressora, orientação para adicionar; nunca erro silencioso.
- **Privilégios:** `polkit` para adicionar impressora quando o CUPS pedir.
- Textos em pt-BR e en-US; teclado completo.
- **Plano de PRs:** PR 1 Bluetooth, mouse, touchpad e teclado; PR 2 impressoras e demais.

## Tarefas
- [ ] Caminho por seção, com base no {{CF21}}
- [ ] Seção Bluetooth com parear e remover
- [ ] Mouse, touchpad e teclado
- [ ] Impressoras e scanners
- [ ] Tablet, toque, controles e armazenamento removível
- [ ] Entradas de busca, textos e teclado
- [ ] Roteiro com Bluetooth e impressora reais (dono)

## Critérios de aceite
- [ ] Com BlueZ simulado, parear um dispositivo de teste o coloca na lista "Pareados" e "Remover" o tira (RF26-11)
- [ ] Com CUPS simulado, adicionar uma impressora de teste a mostra na lista e define como padrão (RF26-12)
- [ ] Mudar a velocidade do mouse e a rolagem do touchpad grava e persiste ao reabrir, confirmado por leitura independente (RF26-13)
- [ ] Sem adaptador Bluetooth, a seção mostra a mensagem e nenhum erro
- [ ] Itens que exigem hardware real constam como "não executado" com o roteiro, não como aprovados
- [ ] Textos em pt-BR e en-US; teclado completo

## Decisões de design pendentes do dono
Ícones por tipo de dispositivo; disposição das seções.

## Riscos
- Hardware Bluetooth e impressoras não existem em VM de CI. Mitigação: simulação de BlueZ e CUPS e roteiro ao dono.
- Módulos que não carregam no shell. Mitigação: plano B por seção; PR 1 já entrega valor.
- Tamanho L. Mitigação: dois PRs.
