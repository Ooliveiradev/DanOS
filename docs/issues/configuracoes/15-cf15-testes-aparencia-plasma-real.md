---
key: CF15
parent: ECF
title: Testes do KCM de Aparência em Plasma 6 real (claro, escuro, blur ligado e desligado)
labels: type: chore | area: theme | priority: medium
milestone: 1
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF10, RF11, RF12, RF13, RF14
**Dependências:** {{CF04}}, {{CF12}}, {{CF24}}

> **Ajuste R8-1 (ADR 0005):** os casos `T-KCM-APP-nn` rodam **também pelo app** (`settings --page <id>`) e pelo KCM (`kcmshell6`), com o mesmo estado esperado (`danos-appearance status --json`).

## Problema
O KCM da Aparência precisa ser exercitado num Plasma 6 de verdade nos quatro estados (claro ou escuro, com blur ligado ou desligado), mais o caso sem 3D, e os resultados precisam ficar registrados de forma reproduzível.

## Dados verificados
- Casos T-APP-01 a T-APP-06 em `docs/07-testes.md` já cobrem o CLI (tema, blur, persistência, VM sem 3D, contraste).
- O modelo de registro está em `docs/testes/_modelo.md`, com ambientes VM-UEFI, VM-BIOS, VM-SB, VM-NOGPU, HW-INTEL e HW-AMD.
- A infraestrutura de Plasma real é a da {{CF04}} (**a implementar**).
- Hardware real não é necessário para esta issue. O que exigir hardware (GPU, leitor de tela, monitor real) fica como roteiro documentado para o dono.

## Escopo
Casos de teste automáticos (no CI da {{CF04}}) e manuais (roteiro) para o KCM, e o registro dos resultados.

## Fora de escopo
Auditoria de contraste (é da {{C15}}). Testes dos outros KCMs.

## Especificação
- **Automático (CI):** para cada combinação de tema (`dark`, `light`) e vidro (`on`, `off`): aplicar via KCM ou `danos-appearance`, ler `status --json`, abrir o KCM, capturar a tela e verificar que o estado mostrado coincide com o JSON (comparação do estado exposto pelo KCM, não de pixels).
- **Casos novos** em `docs/07-testes.md`, prefixo `T-KCM-APP-nn`: abrir módulo; trocar tema; trocar destaque (5 opções); blur ligado e desligado; intensidade nas 3 marcas da barra deslizante (Suave 4, Padrão 8, Intenso 12); Desfazer em até 10 s (diálogo Manter/Reverter); diálogo expirado sem escolha (resultado esperado: reverte, decisão do dono de 2026-12-17); sem 3D; mudança pelo terminal refletida; idiomas pt-BR e en-US.
- **Manual (roteiro para o dono):** teclado só, leitor de tela, GPU real com blur ligado, capturas para anexar.
- **RAM:** medir uso em repouso com o KCM instalado e fechado, comparando com a linha de base, para provar que o RNF01 não regride.
- Resultados em `docs/testes/<versão>.md` seguindo o modelo.

## Tarefas
- [ ] Definir e documentar os casos `T-KCM-APP-nn` em `docs/07-testes.md`
- [ ] Implementar a matriz de 4 estados no job de Plasma real
- [ ] Roteiro manual (teclado, leitor de tela, GPU real) com campo para o dono preencher
- [ ] Medir RAM antes e depois e registrar
- [ ] Primeira execução registrada em `docs/testes/`

## Critérios de aceite
- [ ] Os 4 estados (claro/escuro com vidro ligado/desligado) passam no CI, com captura de tela de cada um como artefato
- [ ] O caso VM sem 3D (VM-NOGPU) passa: blur desligado, interruptor e barra deslizante desabilitados
- [ ] Desfazer dentro e fora da janela de 10 s testado automaticamente; o diálogo sem escolha ao fim dos 10 s reverte o estado (decisão do dono)
- [ ] RAM em repouso após login abaixo de 700 MiB com o KCM instalado (RNF01), medida registrada. **Meta herdada do requisito, medida no ambiente do CI e no do dono**
- [ ] Itens que exigem hardware real constam como "não executado" com o roteiro, e não como aprovados

## Decisões de design pendentes do dono
Nenhuma.

## Riscos
- Teste por captura de tela é frágil. Mitigação: comparar o estado exposto (JSON e propriedades), e usar a captura só como evidência.
- A matriz depende de a {{CF04}} estar estável. Mitigação: não promover este job a obrigatório antes das três execuções verdes da {{CF04}}.
