---
key: CF10
parent: ECF
title: danos-appearance como motor dos KCMs: status --json, accent e blur-strength
labels: type: feature | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF11, RF12, RF13
**Dependências:** {{C7}}

> **Ajuste R8-1 (ADR 0005):** o `danos-appearance` continua o motor da página Aparência, tanto no KCM quanto no app ({{CF24}}). Nenhuma mudança de escopo.

## Problema
A {{C9}} (agora um KCM) exige que **toda ação passe pelo `danos-appearance`**, sem duplicar lógica na interface. O comando não tem o que a fatia seguinte do KCM precisa: cor de destaque, intensidade do blur e uma saída estável para máquina. O Desfazer fica no KCM (decisão alinhada ao PR #128), então não é parte desta issue.

## Dados verificados
Fonte: `iso/config/includes.chroot/usr/bin/danos-appearance` (115 linhas) na `main`.
- Comandos atuais: `dark`, `light`, `blur on|off`, `status` (texto livre), `apply`, `-h|--help`.
- **Não existem:** cor de destaque, intensidade do blur e saída `--json`.
- **[V na `main`, #128]** O KCM lê `danos-appearance status` (linhas `Tema:` e `Vidro fosco:`) e guarda o estado anterior para o Desfazer de 10 s, chamando o CLI de novo para restaurar. O README do KCM propõe uma saída para máquina (`status --porcelain`) como decisão do dono; esta issue entrega `status --json` no lugar, mantendo `status` em texto **[formato a confirmar com o dono]**.
- O estado fica em `~/.config/danos/appearance.conf`, lido sem `source` ({{C7}}). Os testes `bats` ficam em `tests/appearance/` (T-APP-10 a T-APP-19; números a partir de T-APP-20 estão livres).
- `design/tokens.json` tem 5 variantes de destaque (`blue`, `violet`, `pink`, `green`, `orange`, cada uma com `dark` e `light`) e `glass.blur-strength` = 8. `docs/05-design-visual.md` indica a escala do KWin de 1 a 15 para `BlurStrength`.
- As cores de destaque claras alternativas são **provisórias** até a auditoria de contraste ({{C15}}) (`docs/05-design-visual.md`, linha 15).
- **Decisão do dono (2026-12-17, ADR 0004, adendo):** o KCM oferece 3 níveis de blur, Suave 4, Padrão 8 e Intenso 12, e 5 círculos de cor de destaque com o nome ao passar o mouse. O comando continua aceitando 1 a 15 (escala do KWin); os níveis são do KCM.
- **A confirmar:** como aplicar o destaque no Plasma 6.6 (chave `AccentColor` do esquema de cores via `plasma-apply-colorscheme --accent-color`, ou esquemas gerados por variante). Testar no Plasma real antes de fixar. O gerador `tools/gen-colorscheme.py` ({{C1}}) hoje produz só o destaque padrão.
- **A confirmar:** os nomes das chaves de blur no `kwinrc` do 6.6 (`kreadconfig6`), já pendentes na {{C2}}.

## Escopo
Três capacidades novas no `danos-appearance`, mantendo `dark`, `light`, `blur on|off`, `status` e `apply` compatíveis.

## Fora de escopo
O Desfazer (fica no KCM, como no #128). A interface gráfica ({{C9}}, {{CF12}}). Novas cores de destaque além das 5 do `design/tokens.json`. Os níveis de blur oferecidos ao usuário (são do KCM, {{CF12}}).

## Especificação
| Comando | Comportamento |
|---|---|
| `status --json` | Uma linha JSON no stdout com `version` (inteiro do formato), `theme` (`dark` ou `light`), `blur` (`on` ou `off`), `accent` (nome) e `blur_strength` (inteiro). Saída determinística, sem texto traduzido. `status` sem flag continua em texto, em pt-BR, com as mesmas linhas de hoje. |
| `accent <nome>` | Aceita só os nomes de `accent-variants` do `design/tokens.json`. Nome inválido: erro em pt-BR com a lista válida, código 2, nada gravado. |
| `blur-strength <n>` | Inteiro de 1 a 15 (escala do KWin `BlurStrength`). O KCM só oferece os níveis Suave 4, Padrão 8 e Intenso 12 (decisão do dono, ADR 0004); o comando mantém o intervalo completo, numa constante única. Fora do intervalo: erro, código 2. |
- **Sem lógica duplicada:** o KCM chama sempre este comando (processo filho). Nenhuma regra de tema fica em QML ou C++.
- **Idempotência e erros** seguem a {{C7}}. Mensagens ao usuário em pt-BR.
- Compatível com POSIX e GNU comuns (o 26.04 usa `sudo-rs` e `rust-coreutils`; ADR 0003). `shellcheck` limpo.
- A ajuda (`--help`) e `docs/09-guia-usuario.md` ganham os novos comandos.

## Tarefas
- [ ] Spike: aplicar o destaque no Plasma real e registrar o mecanismo escolhido
- [ ] `status --json` com campo `version` e testes de formato
- [ ] `accent <nome>` com validação contra os nomes do `design/tokens.json`
- [ ] `blur-strength <n>` com o intervalo 1 a 15 numa constante única
- [ ] Testes `bats` T-APP-20 em diante (JSON válido com `jq`, nome inválido, fora do intervalo, estado malicioso)
- [ ] `shellcheck` limpo e guia do usuário atualizado

## Critérios de aceite
- [ ] `danos-appearance status --json | jq -e .` sai com 0 e contém os 5 campos
- [ ] `accent` com nome fora das 5 variantes sai com código 2 e não altera `appearance.conf`
- [ ] `blur-strength 0` e `blur-strength 16` saem com código 2
- [ ] `accent` e `blur-strength` válidos aparecem no `status --json` seguinte
- [ ] Arquivo de estado adulterado não executa comandos (teste automatizado)
- [ ] T-APP-01 a T-APP-04 e T-APP-10 a T-APP-19 seguem verdes; `bats -r tests/` e `shellcheck` passam no CI

## Decisões de design pendentes do dono
- Se o destaque deve mudar também ícones e pastas, ou só o esquema de cores (hoje: só o esquema de cores).
- Formato da saída para máquina: `--json` (proposto aqui) ou `--porcelain` (sugerido no README do #128).

## Riscos
- O mecanismo de destaque do Plasma 6.6 pode exigir esquemas por variante, aumentando a saída do gerador da {{C1}}. Mitigação: o spike decide e a issue pode ser dividida (CLI primeiro, gerador depois) se passar de cerca de 2000 linhas de diff.
- Mudar o formato de `status` quebraria o KCM do #128. Mitigação: o texto atual não muda; o JSON é opção nova.
- A proposta previa `status --json` e `undo` como M; sem `undo`, e com destaque e intensidade acrescentados porque o RF13 os exige, o tamanho segue M.

## Decisões do dono (2026-12-17) e entrega
- Intensidade do blur: 3 níveis, `soft` = 4, `default` = 8 e `intense` = 12 (escala `BlurStrength` do KWin, 1 a 15). O CLI também aceita o número de 1 a 15, validado internamente.
- Destaque: 5 nomes lidos de `design/tokens.json` (`blue`, `violet`, `pink`, `green`, `orange`). Na ISO o arquivo é copiado para `/usr/share/danos/tokens.json` pelo `scripts/build-iso.sh`; nenhum hex fica no script.
- Formato para máquina: `status --json`. Aplicação do destaque (R10-3): `plasma-apply-colorscheme <esquema>`, depois `plasma-apply-colorscheme --accent-color <hex>` em chamadas separadas, porque o `--accent-color` ignora o nome do esquema; kdeglobals provado no CI com o Plasma 6.6.7 (`docs/testes/destaque-accent-color.md`). Falta confirmar em sessão real a chave `[Effect-blur] BlurStrength` do `kwinrc`.