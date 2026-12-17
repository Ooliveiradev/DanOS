---
key: C12
size: M
---
**Épico:** {{EC}}
**Requisitos:** RNF06
**Dependências:** nenhuma (começa já)

## Problema
O repositório já é público com o nome "DanOS". Antes de investir em logo, instalador e site, precisamos saber se o nome conflita com outra marca ou projeto, porque trocar depois custa caro. O `TRADEMARKS.md` já registra essa pendência.

## Escopo
1. Busca de anterioridade do nome.
2. Decisão: manter, ajustar ou trocar o nome.
3. Criar o logo e suas variantes, só depois da decisão.

## Especificação

### Busca de anterioridade
| Fonte | O que buscar |
|---|---|
| INPI (Brasil), base de marcas | "DanOS" e variações, nas classes de software (9 e 42) |
| WIPO Global Brand Database | idem, internacional |
| EUIPO TMview e USPTO | idem |
| GitHub, GitLab, DistroWatch, buscadores | projetos e distros com nome igual ou muito parecido |
| Nomes de domínio e perfis | `danos.*`, redes sociais |

Registrar cada consulta com data e resultado em `docs/marca/busca.md`. A busca **não substitui** aconselhamento jurídico. Se houver conflito provável, consultar um profissional antes de seguir.

### Decisão
Resultado possível: manter "DanOS"; adotar variação (por exemplo, com sufixo); trocar. Registrar em um ADR.

### Logo
- Versões: colorida, monocromática, claro e escuro, ícone quadrado e horizontal.
- Formatos: SVG de origem; PNG em tamanhos padrão; favicon.
- Licença: o arquivo do logo é CC BY-SA 4.0, mas o **uso como marca** segue `TRADEMARKS.md`.
- Não usar o logotipo ou o nome do Ubuntu na identidade (ver `TRADEMARKS.md`).

## Tarefas
- [ ] Executar e registrar a busca de anterioridade
- [ ] ADR de nome (manter, ajustar ou trocar)
- [ ] Moodboard e criação do logo e variantes
- [ ] Aplicar em instalador ({{D1}}), GRUB ({{N2}}), SDDM ({{C13}}) e Plymouth ({{C14}})
- [ ] Atualizar `TRADEMARKS.md`

## Critérios de aceite
- [ ] Busca documentada, com data
- [ ] Decisão de nome registrada em ADR
- [ ] Logo e variantes em `artwork/`
