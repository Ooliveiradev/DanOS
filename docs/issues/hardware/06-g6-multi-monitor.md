---
key: G6
size: M
---
**Épico:** {{EG}}
**Dependências:** {{B1}}

## Problema
Dois ou mais monitores, com tamanhos e taxas diferentes, são o dia a dia de muita gente. O vidro fosco precisa funcionar em cada tela, e a configuração precisa ser lembrada.

## Dados verificados (24.04 e 26.04)
`kscreen` existe (5.27 e 6.6), assim como `xwayland` e `qt6-wayland`.

## Escopo
Layout persistente, escala por monitor, taxa de atualização alta e comportamento do blur em múltiplas telas.

## Especificação
- **Persistência:** o KScreen guarda o layout por combinação de monitores. Testar desconectar e reconectar monitores e docas.
- **Escala por monitor:** cada tela com a própria escala ({{G5}}).
- **Taxa de atualização:** 120 e 144 Hz selecionáveis. Sincronização adaptativa (VRR) onde o hardware oferecer. **Confirmar** o suporte na versão do Plasma da base.
- **Blur:** verificar custo e artefatos com blur em 2 monitores (principalmente com GPU integrada). O resultado alimenta {{C8}} e {{H3}}.
- **HDR:** fora de escopo, apenas registrar o estado do suporte.
- **Notebook com doca:** verificar suspensão, retomada e troca de monitores.

## Tarefas
- [ ] Testar 2 monitores de resoluções diferentes e um de 144 Hz (se disponível)
- [ ] Testar desconectar e reconectar, docas e HDMI/DisplayPort
- [ ] Medir fluidez com blur em múltiplos monitores
- [ ] Registrar problemas e ajustes em {{G1}}

## Critérios de aceite
- [ ] Layout lembrado após reiniciar e após reconectar
- [ ] Blur correto em todos os monitores, ou limitação documentada
