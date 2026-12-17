---
key: C11
size: XL
---
**Épico:** {{EC}}
**Requisitos:** RF15
**Dependências:** {{C1}}

## Problema
Ícones próprios dão identidade, mas um conjunto completo tem centenas de itens e é o trabalho mais longo do épico. Precisa ser incremental, com fallback para um tema existente.

## Escopo
Conjunto de ícones **de linha** (traço de 1,5 px, cantos arredondados) cobrindo primeiro o essencial, e herdando o restante do Breeze.

## Dados verificados
`breeze-icon-theme` existe nas duas bases (5.115 e 5.116). É o tema de partida para o fallback.

## Especificação
- **Tema:** `/usr/share/icons/DanOS/` com `index.theme` (`Inherits=breeze` ou `breeze-dark` conforme o modo), diretórios por tamanho e `scalable/`.
- **Fase 1 (obrigatória):** ícones do próprio DanOS (aplicativo de Aparência, boas-vindas, instalador, "Reiniciar no Windows") e as ações mais comuns do painel e do gerenciador de arquivos.
- **Fase 2:** ícones de aplicativos incluídos (Konsole, Dolphin, Kate, Discover, Firefox quando aplicável).
- **Fase 3:** categorias restantes, conforme demanda.
- **Cores:** monocromáticos que respondem ao esquema de cores (variáveis de estilo suportadas pelos ícones simbólicos do KDE). Confirmar o mecanismo no Breeze.
- **Grade e regras** em `artwork/icons/GUIDELINES.md`: grade de 16 px, traço de 1,5 px, cantos de 2 px.
- **Licença:** CC BY-SA 4.0. Qualquer ícone derivado do Breeze mantém a licença original (LGPL) e entra em `THIRD-PARTY.md`.
- **Cache:** gerar com `gtk-update-icon-cache` no pacote.

## Tarefas
- [ ] Guia de estilo e grade
- [ ] Fase 1: 40 ícones a definir em lista fechada
- [ ] `index.theme` e empacotamento
- [ ] Teste de fallback: ícone ausente cai no Breeze sem quebrar a interface
- [ ] Planejamento das fases 2 e 3 em issues separadas, quando a fase 1 terminar

## Critérios de aceite
- [ ] Fase 1 entregue, instalável e selecionável
- [ ] Nenhum ícone "quebrado" nos aplicativos incluídos
- [ ] Fontes SVG editáveis no repositório

## Observação
Esta issue é XL de propósito. Depois da fase 1, **dividir** em issues menores para não ficar aberta por meses.
