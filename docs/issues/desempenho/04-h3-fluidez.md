---
key: H3
size: M
---
**Épico:** {{EH}}
**Requisitos:** RNF04
**Dependências:** {{C2}}

## Problema
O vidro fosco só é aceitável se a interface continuar fluida. A meta é manter 60 fps em GPU integrada Intel de 10ª geração. Antes de medir, precisamos **saber como medir**, porque o método citado em `docs/07-testes.md` não foi validado.

## O que não está verificado
`docs/07-testes.md` menciona o efeito "Mostrar FPS" do KWin. **Não confirmei** que esse efeito existe com esse nome e comportamento no Plasma 6.6. A primeira tarefa desta issue é validar o método. Se ele não existir, escolher outro e atualizar o documento.

## Cenários de medição (independentes da ferramenta)
| Cenário | O que mede |
|---|---|
| Arrastar uma janela sobre o painel translúcido, por 30 s | custo do blur durante movimento |
| Abrir e fechar o menu de aplicativos 20 vezes | animação com blur |
| Alternar entre áreas de trabalho com 3 janelas abertas | transição |
| Rolar um documento longo no Kate ou Firefox | rolagem sob composição |
| Dois monitores com blur ({{G6}}) | caso de maior carga |

## Métrica
Tempo de quadro: proporção de quadros acima de 16,7 ms (para 60 Hz) e valor de percentil 95. Meta: percentil 95 abaixo de 16,7 ms, e menos de 1% dos quadros acima do dobro disso.

## Escopo
1. Validar uma ferramenta de medição de tempo de quadro do compositor, no Plasma 6.6.
2. Medir os cenários em hardware real, com e sem vidro fosco.
3. Ajustar a intensidade do blur e as regiões com blur para cumprir a meta, ou documentar o desvio.

## Tarefas
- [ ] Pesquisar e validar a ferramenta de medição de quadros do KWin no 26.04
- [ ] Atualizar `docs/07-testes.md` com o método validado
- [ ] Medir os cenários em GPU integrada Intel de 10ª geração, e em AMD
- [ ] Ajustar parâmetros do blur ({{C2}}) e registrar o efeito de cada um
- [ ] Alimentar a decisão de {{C8}} (quando ligar o blur automaticamente)

## Critérios de aceite
- [ ] Método de medição validado e documentado
- [ ] Percentil 95 dentro da meta nos cenários, ou desvio documentado e interruptor claro para o usuário
