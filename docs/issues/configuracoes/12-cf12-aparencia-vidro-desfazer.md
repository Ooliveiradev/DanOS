---
key: CF12
issue: 136
parent: ECF
title: KCM Aparência: cartões de tema, intensidade do blur, estado sem 3D e Manter/Reverter
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF10, RF12, RF14
**Dependências:** {{C9}} (fatia 1, PR #128, mesclado), {{CF10}}. A página roda no KCM e no app ({{CF24}}).

> **Ajuste R8-1 (ADR 0005):** o diálogo **Manter/Reverter** é construído como **componente reutilizável** (QML e motor), para ser usado também pelas páginas de Tela ({{CF25}}), Painel e Dock ({{CF16}}) e Acessibilidade ({{CF33}}). A localização do componente (KCM, módulo comum) segue a decisão do {{CF21}}. Sem outras mudanças de escopo.

## Problema
A primeira fatia do KCM (PR #128) já tem alternador claro/escuro, interruptor de vidro fosco e Desfazer de 10 s para essas duas ações. Faltam o controle de tema em cartões com prévia, a **intensidade do blur** (RF10), o comportamento em hardware **sem aceleração 3D** (RF14) e a extensão do Desfazer para as ações novas, inclusive a cor de destaque da fatia 2 da {{C9}}. Sem isso, uma combinação ilegível (por exemplo, blur alto sobre um papel de parede claro) deixa o usuário sem caminho fácil de volta.

## Dados verificados
- **[V na `main`, #128]** O Desfazer vive no motor C++ do KCM (`AppearanceBackend`, só Qt Core): guarda o estado de antes da primeira mudança, expira em 10 s e restaura chamando o CLI de novo. O interruptor de vidro chama `danos-appearance blur on|off`.
- `danos-appearance` não tem `blur-strength` hoje; a {{CF10}} o entrega (**a implementar**), junto com `status --json` e `accent`.
- `design/tokens.json`: `glass.blur-strength` = 8 (o nível Padrão); escala do KWin de 1 a 15 (`docs/05-design-visual.md`, linha 34).
- RF14: o sistema inicia com o blur desligado em hardware sem aceleração 3D, decidido pelo `danos-detect-3d` (`docs/sem-3d.md`). A interface deve respeitar esse estado.
- **A confirmar:** como o KCM sabe que o blur está bloqueado por falta de 3D (variável `AUTO_BLUR_DISABLED` do `appearance.conf`, citada no `CHANGELOG.md` #35, ou um campo do `status --json`). Se faltar no JSON, ajustar a {{CF10}}.
- **Decisões do dono (2026-12-17, ADR 0004, adendo):** o tema é escolhido em dois cartões com prévia (claro e escuro); o aviso do Desfazer de 10 s é um diálogo Manter/Reverter (estilo Windows e macOS); a intensidade do blur tem 3 níveis. Isso substitui o alternador e a faixa do Kirigami do #128 (provisórios).
- **Decidido pelo dono (2026-12-17, ADR 0005, adendo):** ao fim dos 10 s sem escolha, o diálogo **reverte**. Protege contra tela ilegível.
- **A confirmar:** prévia ao vivo do blur sem aplicar no sistema. Hipótese: aplicar de verdade e usar o diálogo Manter/Reverter como rede de segurança.

## Escopo
Cartões de tema, controle de intensidade do blur, estado desabilitado sem 3D e diálogo Manter/Reverter que cobre tema, vidro, intensidade e destaque, dentro do KCM "DanOS Aparência" (nome provisório).

## Fora de escopo
Mudar o mecanismo de Desfazer do #128 (só se estende). O visual final do diálogo (cores, raios e espaçamentos seguem `design/tokens.json` e o que estiver provisório fica marcado).

## Especificação
- **Tema:** dois cartões com prévia, claro e escuro, no lugar do alternador. O cartão do tema ativo fica marcado. Cada clique chama `danos-appearance dark|light`.
- **Intensidade:** **barra deslizante com 3 marcas** (decisão do dono, 2026-12-17): **Suave (4)**, **Padrão (8)** e **Intenso (12)**. O controle só assume essas 3 posições (encaixa nas marcas, sem valores intermediários), ligado a `danos-appearance blur-strength <n>`, ativo só com o vidro ligado. Os valores vêm de uma constante única na escala do KWin `BlurStrength` (1 a 15); Padrão é o `glass.blur-strength` de `design/tokens.json`.
- **Destaque (fatia 2 da {{C9}}):** 5 círculos de cor (azul, violeta, rosa, verde e laranja, de `design/tokens.json`), com o nome ao passar o mouse e em `Accessible.name`. Cada clique chama `danos-appearance accent <nome>` ({{CF10}}) e entra no Manter/Reverter.
- **Aplicar na hora:** cada mudança aplica imediatamente, sem botão "Aplicar".
- **Manter/Reverter:** depois de cada mudança, um diálogo com contagem de 10 s oferece **Manter** e **Reverter**. O estado guardado inclui tema, vidro, intensidade e destaque, lidos de `status --json`. Reverter restaura o estado de antes da primeira mudança da sequência. **Se os 10 s terminarem sem escolha, o estado é revertido** (decisão do dono). Mudanças em sequência reiniciam a janela.
- **Sem 3D:** se o blur está bloqueado por RF14, o interruptor e a barra deslizante ficam desabilitados com explicação em pt-BR ("sem aceleração 3D"). Não existe botão de ligar mesmo assim nesta issue.
- **Serialização:** mudanças rápidas em sequência são serializadas no motor, descartando as intermediárias.
- **Acessibilidade mínima:** o diálogo é anunciado ao leitor de tela e acionável por teclado (o restante é da {{CF13}}).

## Tarefas
- [ ] Conferir o motor `AppearanceBackend` na `main` antes de começar
- [ ] Cartões de tema com prévia (claro e escuro)
- [ ] Barra deslizante de blur com 3 marcas (Suave 4, Padrão 8 e Intenso 12) ligada ao `danos-appearance blur-strength`
- [ ] Estado desabilitado quando RF14 bloqueia o blur
- [ ] Diálogo Manter/Reverter cobrindo tema, vidro, intensidade e destaque, com testes Qt Test contra o dublê do CLI
- [ ] Roteiro manual de blur ligado, desligado e sem 3D em `docs/testes` (execução na {{CF15}})

## Critérios de aceite
- [ ] Com o vidro ligado e um nível escolhido, `status --json` mostra `blur_strength` igual a 4, 8 ou 12
- [ ] O diálogo mostra Manter e Reverter por 10 s; "Reverter" volta ao estado anterior (tema, vidro, destaque e intensidade); "Manter" confirma; ao expirar os 10 s sem escolha, o estado é revertido (teste Qt Test com relógio simulado)
- [ ] Em VM sem 3D, o interruptor e a barra deslizante aparecem desabilitados e o blur permanece desligado
- [ ] Nenhum valor de intensidade fora de 4, 8 e 12 chega ao `danos-appearance` a partir do KCM
- [ ] O KCM não grava arquivo de configuração por conta própria (só o `danos-appearance` grava)

## Decisões de design pendentes do dono
- Aparência do diálogo (posição, texto, contagem visível), da barra deslizante e a prévia dos cartões: provisórios até o design. O tipo de controle (barra com 3 marcas) e o revert ao expirar já estão decididos.
- Se a prévia do blur deve mostrar uma miniatura em vez de aplicar na hora.

## Riscos
- Aplicar o blur ao vivo pode causar piscadas ou o bug dos cantos do blur descrito no épico {{EC}}. Mitigação: teste nos dois modos ({{CF15}}) e o Desfazer.
- Chamadas enfileiradas ao comando. Mitigação: serializar no motor.
