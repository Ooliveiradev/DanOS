---
key: CF25
parent: ECF
title: Página Sistema: Tela, Som e Notificações
labels: type: feature | area: theme | priority: medium
milestone: 2
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF26 (tarefas RF26-14 a RF26-17), RF34, RNF07
**Dependências:** {{CF22}}. Usa a decisão do {{CF21}} sobre hospedar KCMs.

## Problema
Resolução, escala, saída de som e notificações são as primeiras coisas que o usuário muda depois de instalar. No Windows ficam em Sistema; no KDE ficam em módulos separados. O app precisa de uma página só, sem terminal.

## Dados verificados
Fonte: arquivo `resolute`, 2026-12-17 (`Contents-amd64`, `Packages.gz`).
- **[V]** Módulos existentes em `systemsettings/` (QML provável **[NV]**): `kcm_kscreen` (pacote `kscreen` 4:6.6.4), `kcm_nighttime` e `kcm_nightlight` (`plasma-workspace`), `kcm_pulseaudio` (`plasma-pa` 4:6.6.4), `kcm_notifications` (`plasma-workspace`).
- **[V]** `libkf6solid-dev` existe. A biblioteca `libkscreen` e o serviço de áudio do usuário (PipeWire) são os motores; a presença na ISO é **a confirmar** (pergunta 7 do épico).
- O mapa da página (o que o Windows mostra e como o DanOS cumpre) está em `docs/configuracoes-paginas.md`, seção "Sistema: Tela, Som, Notificações".
- **[NV]** Se os módulos carregam no shell ({{CF21}}).

## Escopo
Três seções na página Sistema: Tela (resolução, escala, orientação, taxa de atualização, vários monitores, luz noturna), Som (saída e entrada padrão, volume, volume por aplicativo) e Notificações (ligar, por aplicativo, Não perturbe).

## Fora de escopo
Brilho por hardware além do que o KScreen expõe, HDR e calibração de cor, efeitos sonoros do tema, centro de notificações.

## Especificação
- **Caminho preferido:** hospedar `kcm_kscreen`, `kcm_pulseaudio` e `kcm_notifications` se o {{CF21}} mostrar que carregam. **Plano B:** página própria falando com `libkscreen`, PipeWire e o arquivo de configuração de notificações pela API do KDE (`KConfig`, não `sed`).
- **Mudança de tela é arriscada:** aplicar resolução, escala ou orientação abre o diálogo **Manter/Reverter** de 10 s (mesmo comportamento da Aparência, {{CF12}}); sem resposta, reverte.
- Sem terminal: nenhuma ação manda copiar comando. Textos por `i18n()` em pt-BR e en-US.
- **Plano de PRs:** PR 1 Tela (com Manter/Reverter); PR 2 Som; PR 3 Notificações.

## Tarefas
- [ ] Decidir por seção o caminho (KCM hospedado ou própria) com base no {{CF21}}
- [ ] Seção Tela com Manter/Reverter e luz noturna
- [ ] Seção Som com dispositivo padrão, volume e por aplicativo
- [ ] Seção Notificações com por aplicativo e Não perturbe
- [ ] Entradas de busca e textos pt-BR e en-US
- [ ] Roteiro manual com monitor real e fone Bluetooth (dono)

## Critérios de aceite
- [ ] Em VM Wayland, mudar a escala de 100% para 125% e reverter por Manter/Reverter volta ao valor original, confirmado por leitura independente do KScreen (RF26-14)
- [ ] Escolher outra saída de som muda o dispositivo padrão do PipeWire, confirmado por leitura independente (RF26-16); com uma só saída, a lista mostra uma só
- [ ] Silenciar um aplicativo grava a opção no arquivo de notificações do KDE e a notificação de teste não aparece (RF26-17)
- [ ] Ligar a luz noturna muda o estado lido em seguida (RF26-15)
- [ ] Sem resposta ao Manter/Reverter em 10 s, a tela volta ao estado anterior (teste com relógio simulado)
- [ ] Nenhuma tarefa exige terminal (revisão e busca por `konsole|xterm|x-terminal-emulator` retorna zero)
- [ ] Textos em pt-BR e en-US; teclado completo nos controles

## Decisões de design pendentes do dono
Forma do seletor de escala e do diálogo Manter/Reverter para a tela; layout das três seções (abas ou rolagem única).

## Riscos
- Tela preta por configuração inválida. Mitigação: Manter/Reverter com reversão automática.
- Módulos QML do KDE não carregarem no shell. Mitigação: plano B por seção, e PR 1 já entrega valor.
- Tamanho L passar de 2000 linhas. Mitigação: três PRs.
- Hardware (monitor externo, taxa de atualização) não testável em VM: roteiro ao dono.
