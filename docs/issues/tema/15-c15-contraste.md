---
key: C15
size: M
---
**Épico:** {{EC}}
**Requisitos:** RF10, RF11
**Dependências:** {{C1}}

## Problema
Vidro fosco é bonito até o texto ficar ilegível. O design exige contraste mínimo de 4,5:1 (WCAG AA) inclusive com o efeito ligado sobre o **pior fundo**. Isso só vale se for medido.

## Escopo
Uma ferramenta que calcula o contraste de todos os pares do design e roda no CI.

## Especificação
- `tools/contrast.py` (Python 3, sem dependências) com a fórmula de contraste do WCAG 2.x: luminância relativa de cada cor (RGB linearizado) e razão `(L1 + 0,05) / (L2 + 0,05)`.
- **Pares de texto:** `text-primary` e `text-secondary` sobre `surface-base`, `surface-raised` e `accent`.
- **Vidro:** compor `surface-glass` (cor e opacidade) sobre cada fundo de teste e medir o texto sobre o **resultado**. Fundos de teste: preto, branco, os papéis de parede de {{C10}} (amostras da região do painel) e um fundo de máxima variação (xadrez preto e branco) como pior caso.
- **Blur:** o desfoque aproxima o fundo da média local de cor. Para o pior caso, usar a média do pior fundo (um valor intermediário), pois o blur real reduz variações.
- Saída: tabela com par, razão e resultado (aprova ou reprova), e código de saída diferente de zero em reprovação.
- Executada no CI e no pré-commit opcional.
- Os limiares são de `docs/05-design-visual.md`: 4,5:1 para texto, 3:1 para elementos de interface grandes.

## Tarefas
- [ ] Implementar a fórmula com testes contra valores conhecidos (preto sobre branco = 21:1)
- [ ] Ler os pares de `design/tokens.json`
- [ ] Simular vidro (composição alfa) com fundos de teste
- [ ] Job no CI
- [ ] Relatório anexo ao PR e documentado em `docs/05`

## Critérios de aceite
- [ ] Preto sobre branco dá 21:1 no teste unitário
- [ ] Reprovação de um par propositalmente ruim falha o CI
- [ ] Todos os pares do tema padrão aprovados, ou ajustes feitos em {{C1}}/{{C2}}
