---
key: CF12
parent: ECF
title: KCM Aparência: intensidade do blur, estado sem 3D e Desfazer estendido
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF10, RF12, RF14
**Dependências:** {{C9}} (fatia 1, PR #128), {{CF10}}

## Problema
A primeira fatia do KCM (PR #128) já tem alternador claro/escuro, interruptor de vidro fosco e Desfazer de 10 s para essas duas ações. Faltam a **intensidade do blur** (RF10), o comportamento em hardware **sem aceleração 3D** (RF14) e a extensão do Desfazer para as ações novas, inclusive a cor de destaque da fatia 2 da {{C9}}. Sem isso, uma combinação ilegível (por exemplo, blur alto sobre um papel de parede claro) deixa o usuário sem caminho fácil de volta.

## Dados verificados
- **[V no PR #128, ainda não mesclado]** O Desfazer vive no motor C++ do KCM (`AppearanceBackend`, só Qt Core): guarda o estado de antes da primeira mudança, expira em 10 s e restaura chamando o CLI de novo. O interruptor de vidro chama `danos-appearance blur on|off`.
- `danos-appearance` não tem `blur-strength` hoje; a {{CF10}} o entrega (**a implementar**), junto com `status --json` e `accent`.
- `design/tokens.json`: `glass.blur-strength` = 8; escala do KWin de 1 a 15 (`docs/05-design-visual.md`, linha 34).
- RF14: o sistema inicia com o blur desligado em hardware sem aceleração 3D, decidido pelo `danos-detect-3d` (`docs/sem-3d.md`). A interface deve respeitar esse estado.
- **A confirmar:** como o KCM sabe que o blur está bloqueado por falta de 3D (variável `AUTO_BLUR_DISABLED` do `appearance.conf`, citada no `CHANGELOG.md` #35, ou um campo do `status --json`). Se faltar no JSON, ajustar a {{CF10}}.
- **A confirmar:** prévia ao vivo do blur sem aplicar no sistema. Hipótese: aplicar de verdade e usar o Desfazer como rede de segurança.

## Escopo
Controle de intensidade do blur, estado desabilitado sem 3D e Desfazer que cobre intensidade e destaque, dentro do KCM "DanOS Aparência".

## Fora de escopo
Mudar o mecanismo de Desfazer do #128 (só se estende). Definir os limites de intensidade ou o visual do aviso (pendências do dono).

## Especificação
- **Intensidade:** controle deslizante ligado a `danos-appearance blur-strength <n>`, ativo só com o vidro ligado. Intervalo vindo de uma constante única, **provisório** (1 a 15, o do KWin) até a decisão do dono.
- **Aplicar na hora:** cada mudança aplica imediatamente, sem botão "Aplicar".
- **Desfazer estendido:** o estado guardado passa a incluir intensidade e destaque, lidos de `status --json`. A janela de 10 s e o aviso são os do #128. Mudanças em sequência reiniciam a janela.
- **Sem 3D:** se o blur está bloqueado por RF14, o interruptor fica desabilitado com explicação em pt-BR ("sem aceleração 3D"). Não existe botão de ligar mesmo assim nesta issue.
- **Serialização:** mudanças rápidas em sequência são serializadas no motor, descartando as intermediárias.
- **Acessibilidade mínima:** o aviso de Desfazer é anunciado ao leitor de tela e acionável por teclado (o restante é da {{CF13}}).

## Tarefas
- [ ] Rebase sobre o #128 depois do merge e conferir o motor real
- [ ] Controle de intensidade ligado ao `danos-appearance blur-strength`
- [ ] Estado desabilitado quando RF14 bloqueia o blur
- [ ] Desfazer cobrindo intensidade e destaque, com testes Qt Test contra o dublê do CLI
- [ ] Roteiro manual de blur ligado, desligado e sem 3D em `docs/testes` (execução na {{CF15}})

## Critérios de aceite
- [ ] Com o vidro ligado e a intensidade alterada, `status --json` mostra o novo `blur_strength`
- [ ] "Desfazer" em até 10 s volta ao estado anterior (tema, vidro, destaque e intensidade); depois de 10 s não está disponível (teste Qt Test com relógio simulado)
- [ ] Em VM sem 3D, o interruptor aparece desabilitado e o blur permanece desligado
- [ ] Nenhum valor de intensidade fora do intervalo configurado chega ao `danos-appearance`
- [ ] O KCM não grava arquivo de configuração por conta própria (só o `danos-appearance` grava)

## Decisões de design pendentes do dono
- Limites mínimo e máximo da intensidade oferecidos ao usuário.
- Aparência do aviso de Desfazer (posição, texto, contagem visível); o #128 usa uma faixa padrão do Kirigami como provisório.
- Se a prévia deve mostrar uma miniatura em vez de aplicar na hora.

## Riscos
- Aplicar o blur ao vivo pode causar piscadas ou o bug dos cantos do blur descrito no épico {{EC}}. Mitigação: teste nos dois modos ({{CF15}}) e o Desfazer.
- Chamadas enfileiradas ao comando. Mitigação: serializar no motor.
