---
key: CF12
parent: ECF
title: KCM Aparência: vidro fosco, intensidade, prévia ao vivo e Desfazer
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF10, RF12, RF14
**Dependências:** {{C9}}, {{CF10}}

## Problema
O KCM da {{C9}} troca tema e destaque. Falta o controle do vidro fosco (RF10, RF12), a intensidade do blur, a prévia ao vivo e o **Desfazer por 10 segundos** que a especificação original da Aparência pedia. Sem Desfazer, uma combinação ilegível (por exemplo, blur alto sobre um papel de parede claro) deixa o usuário sem caminho fácil de volta.

## Dados verificados
- `danos-appearance` aceita `blur on|off` hoje; `blur-strength` e `undo` são entregues pela {{CF10}} (**a implementar**).
- `design/tokens.json`: `glass.blur-strength` = 8; escala do KWin de 1 a 15 (`docs/05-design-visual.md`, linha 34).
- RF14: o sistema inicia com o blur desligado em hardware sem aceleração 3D, decidido pelo `danos-detect-3d` (`docs/sem-3d.md`). A interface deve respeitar esse estado.
- **A confirmar:** como o KCM sabe que o blur está bloqueado por falta de 3D (variável `AUTO_BLUR_DISABLED` do `appearance.conf`, citada em `CHANGELOG.md` #35, ou o campo `status --json`). Verificar na implementação e, se faltar no JSON, abrir ajuste na {{CF10}}.
- **A confirmar:** a prévia ao vivo do blur numa janela do KCM sem aplicar no sistema. Hipótese: aplicar de verdade e usar o Desfazer como rede de segurança.

## Escopo
Controles de vidro fosco e intensidade, aplicação imediata e Desfazer de 10 s dentro do KCM "DanOS Aparência".

## Fora de escopo
Lógica de `undo` (é da {{CF10}}). Definir os limites de intensidade ou o visual do aviso (pendências do dono).

## Especificação
- **Interruptor de vidro fosco:** chama `danos-appearance blur on|off`.
- **Intensidade:** controle deslizante ligado a `danos-appearance blur-strength <n>`, ativo só com o vidro ligado. Intervalo vindo de uma constante única, **provisório** (1 a 15, o do KWin) até a decisão do dono.
- **Aplicar na hora:** cada mudança aplica imediatamente, sem botão "Aplicar".
- **Desfazer:** depois de qualquer mudança, aparece um aviso "Desfazer" por 10 s (contagem a partir de `undo_seconds_left` de `status --json`). Ao clicar, chama `danos-appearance undo`. Passados os 10 s o aviso some. Mudanças em sequência reiniciam a janela.
- **Sem 3D:** se o blur está bloqueado por RF14, o interruptor fica desabilitado com explicação em pt-BR ("sem aceleração 3D") e o botão de tentar ligar mesmo assim **não existe** nesta issue.
- **Acessibilidade mínima:** o aviso de Desfazer é anunciado ao leitor de tela e acionável por teclado (o restante da acessibilidade é da {{CF13}}).

## Tarefas
- [ ] Interruptor de vidro e controle de intensidade, ligados ao `danos-appearance`
- [ ] Estado desabilitado quando RF14 bloqueia o blur
- [ ] Aviso de Desfazer com contagem de 10 s e reinício a cada mudança
- [ ] Teste do KCM com `danos-appearance` simulado (sucesso, falha, `undo` expirado)
- [ ] Roteiro manual de blur ligado, desligado e sem 3D em `docs/testes` (execução na {{CF15}})

## Critérios de aceite
- [ ] Com o vidro ligado e intensidade alterada, `status --json` mostra o novo `blur_strength`
- [ ] "Desfazer" em até 10 s volta ao estado anterior (tema, vidro, destaque e intensidade); depois de 10 s o botão não está disponível
- [ ] Em VM sem 3D, o interruptor aparece desabilitado e o blur permanece desligado
- [ ] Nenhum valor de intensidade fora do intervalo configurado chega ao `danos-appearance`
- [ ] O KCM não grava nenhum arquivo de configuração por conta própria (só o `danos-appearance` grava)

## Decisões de design pendentes do dono
- Limites mínimo e máximo da intensidade oferecidos ao usuário.
- Aparência do aviso de Desfazer (posição, texto, contagem regressiva visível).
- Se a prévia deve mostrar uma miniatura em vez de aplicar na hora.

## Riscos
- Aplicar o blur ao vivo pode causar piscadas ou o bug dos cantos do blur descrito no épico {{EC}}. Mitigação: teste nos dois modos ({{CF15}}) e usar o Desfazer.
- Mudanças rápidas em sequência podem enfileirar chamadas ao comando. Mitigação: serializar as chamadas no KCM e descartar as intermediárias.
