---
key: CF10
parent: ECF
title: danos-appearance como motor dos KCMs: status --json, undo, accent e blur-strength
labels: type: feature | area: theme | priority: medium
milestone: 1
size: L
---
**Épico:** {{ECF}}
**Requisitos:** RF11, RF12, RF13
**Dependências:** {{C7}}

## Problema
A {{C9}} (agora um KCM) exige que **toda ação passe pelo `danos-appearance`**, sem duplicar lógica na interface. Hoje o comando não tem o que o KCM precisa: ler o estado de forma estável, desfazer a última mudança, trocar a cor de destaque e ajustar a intensidade do blur.

## Dados verificados
Fonte: `iso/config/includes.chroot/usr/bin/danos-appearance` (115 linhas) na `main`.
- Comandos atuais: `dark`, `light`, `blur on|off`, `status` (texto livre), `apply`, `-h|--help`.
- **Não existem:** cor de destaque, intensidade do blur, saída `--json` e `undo`.
- O estado fica em `~/.config/danos/appearance.conf`, lido sem `source` ({{C7}}). Os testes `bats` ficam em `tests/appearance/` (T-APP-10 a T-APP-19; os números a partir de T-APP-20 estão livres).
- `design/tokens.json` tem 5 variantes de destaque (`blue`, `violet`, `pink`, `green`, `orange`, cada uma com valor `dark` e `light`) e `glass.blur-strength` = 8. `docs/05-design-visual.md` indica a escala do KWin de 1 a 15 para `BlurStrength`.
- As cores de destaque claras alternativas são **provisórias** até a auditoria de contraste ({{C15}}) (`docs/05-design-visual.md`, linha 15).
- **A confirmar:** como aplicar o destaque no Plasma 6.6 (chave `AccentColor` do esquema de cores via `plasma-apply-colorscheme --accent-color`, ou esquemas gerados por variante). Testar no Plasma real antes de fixar. O gerador `tools/gen-colorscheme.py` ({{C1}}) hoje produz só o destaque padrão.
- **A confirmar:** os nomes das chaves de blur no `kwinrc` do 6.6 (`kreadconfig6`), já marcados como pendentes na {{C2}}.

## Escopo
Estender o `danos-appearance` com quatro capacidades, mantendo `dark`, `light`, `blur on|off`, `status` e `apply` compatíveis.

## Fora de escopo
A interface gráfica ({{C9}}, {{CF12}}). Novas cores de destaque além das 5 do `design/tokens.json`. Decidir os limites de blur oferecidos ao usuário (pendência do dono).

## Especificação
| Comando | Comportamento |
|---|---|
| `status --json` | Uma linha JSON no stdout com `version` (inteiro do formato), `theme` (`dark`\|`light`), `blur` (`on`\|`off`), `accent` (nome), `blur_strength` (inteiro), `undo_seconds_left` (inteiro, 0 se não há desfazer). Saída determinística, sem texto traduzido. `status` sem flag continua em texto, em pt-BR. |
| `accent <nome>` | Aceita só os nomes de `accent-variants` do `design/tokens.json`. Nome inválido: erro em pt-BR com a lista válida, código 2, nada gravado. |
| `blur-strength <n>` | Inteiro de 1 a 15 (escala do KWin). **O intervalo oferecido ao usuário é provisório** e fica numa constante única, até o dono definir os limites do design. Fora do intervalo: erro, código 2. |
| `undo` | Restaura o estado anterior à última mudança, **se ela ocorreu há no máximo 10 s**. Depois disso: mensagem em pt-BR e código 3, nada alterado. Idempotente: segundo `undo` seguido não faz nada e informa. |
- **Snapshot para o `undo`:** gravado em `${XDG_STATE_HOME:-~/.local/state}/danos/appearance.undo` com o estado anterior e o instante (`date +%s`), com `umask 077`, lido com o mesmo parser sem `source`. O prazo de 10 s é uma constante única.
- **Concorrência:** duas chamadas simultâneas não corrompem o estado nem o snapshot (gravação em arquivo temporário seguida de `mv`, e `flock` se necessário).
- **Sem lógica duplicada:** o KCM chama sempre este comando (processo filho) ou lê o `status --json`. Nenhuma regra de tema fica em QML ou C++.
- **Idempotência e erros** seguem a {{C7}}. Mensagens ao usuário em pt-BR.
- Compatível com o POSIX e GNU comuns (o 26.04 usa `sudo-rs` e `rust-coreutils`; ADR 0003). `shellcheck` limpo.
- `docs/` e a ajuda (`--help`) atualizados; o guia do usuário ganha o novo comando.

## Tarefas
- [ ] Spike: aplicar o destaque no Plasma real e registrar o mecanismo escolhido (a confirmar acima)
- [ ] `status --json` com campo `version` e testes de formato
- [ ] `accent <nome>` com validação contra os nomes do `design/tokens.json`
- [ ] `blur-strength <n>` com constante de intervalo provisório
- [ ] `undo` com snapshot, prazo de 10 s e testes com relógio simulado
- [ ] Testes `bats` T-APP-20 em diante (JSON válido com `jq`, nome inválido, fora do intervalo, `undo` dentro e fora do prazo, estado malicioso, corrida)
- [ ] `shellcheck` limpo e `docs/09-guia-usuario.md` atualizado

## Critérios de aceite
- [ ] `danos-appearance status --json | jq -e .` sai com 0 e contém os 6 campos
- [ ] `accent` com nome fora das 5 variantes sai com código 2 e não altera `appearance.conf`
- [ ] `blur-strength 0` e `blur-strength 16` saem com código 2
- [ ] `undo` em até 10 s restaura tema, vidro, destaque e intensidade; após 10 s sai com código 3 (teste com relógio simulado)
- [ ] Arquivo de estado ou de `undo` adulterado não executa comandos (teste automatizado)
- [ ] T-APP-01 a T-APP-04 e T-APP-10 a T-APP-19 seguem verdes; `bats -r tests/` e `shellcheck` passam no CI

## Decisões de design pendentes do dono
- Intervalo de intensidade do blur oferecido ao usuário (hoje: 1 a 15, provisório).
- Se o destaque deve mudar também ícones e pastas, ou só o esquema de cores (hoje: só o esquema de cores).

## Riscos
- O mecanismo de destaque do Plasma 6.6 pode exigir esquemas por variante, aumentando a saída do gerador da {{C1}}. Mitigação: o spike decide e a issue pode ser dividida (CLI primeiro, gerador depois) se passar de cerca de 2000 linhas de diff.
- `undo` e `apply` no login competirem pelo estado. Mitigação: gravação atômica e teste de corrida.
- Tamanho: a proposta previa M; as duas capacidades extras (destaque e intensidade) elevam a L. A proposta não as listava, e sem elas a {{C9}} não cumpre o RF13.
