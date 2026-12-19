---
key: CF36
parent: ECF
title: Teste de aceite do RF26: 35 tarefas sem terminal
labels: type: chore | area: theme | priority: medium
milestone: 3
size: M
---
**Épico:** {{ECF}}
**Requisitos:** RF26, RNF01
**Dependências:** {{CF22}}, {{CF23}} e as páginas {{CF24}} a {{CF35}}, {{CF16}}, {{CF18}}, {{CF19}} e {{CF20}}. Pode começar com as páginas prontas e crescer. As páginas {{CF37}} a {{CF40}} trazem tarefas **propostas** (RF26-36 a RF26-40) fora da lista fixa de 35; só entram no teste se o dono alterar o RF26.

## Problema
O RF26 diz que nenhuma tarefa comum exige terminal. A promessa só vale se alguém mede. A lista fixa de 35 tarefas está em `docs/configuracoes-paginas.md` ("Tarefas comuns do RF26"). Falta um teste que a execute e que impeça uma página nova de reintroduzir o terminal.

## Dados verificados
- `docs/configuracoes-paginas.md` lista as tarefas RF26-01 a RF26-35, cada uma com a página e a issue.
- O DanOS inclui o Konsole (RF22) por ser ambiente de desenvolvimento. Para o teste, ele é retirado da VM de aceite.
- Infraestrutura de Plasma real: {{CF04}} (**a implementar**). O modelo de registro de teste está em `docs/testes/_modelo.md`.
- **[NV]** Quais tarefas dependem de hardware que a VM não tem: Wi-Fi, Bluetooth, impressora, bateria (RF26-06, 11, 12 e parte de 19). Ficam "não executadas, hardware" com roteiro ao dono.

## Escopo
Um roteiro, um teste automático de regressão e um registro de resultados para o RF26.

## Fora de escopo
Testar cada página a fundo (cada issue de página tem seus critérios), testes de hardware real, auditoria de contraste.

## Especificação
1. **Teste estático** (`tests/settings/sem-terminal.bats`, `shellcheck` limpo): falha se qualquer arquivo em `settings/` ou nas páginas contiver chamada a emulador de terminal (`konsole`, `xterm`, `x-terminal-emulator`, `gnome-terminal`), `Terminal=true` em `.desktop` do app, ou texto de interface instruindo "execute no terminal" ou `sudo ` em `i18n()`. Lista de exceções vazia por padrão.
2. **Teste de cobertura:** cada ID do RF26 (01 a 35) tem uma entrada de busca ({{CF23}}) que abre a página e o controle certos; o teste falha se faltar alguma.
3. **Roteiro em VM de aceite** sem emulador de terminal (Konsole e outros removidos da imagem): executar as 35 tarefas pela interface, registrar em `docs/testes/<versão>.md` com resultado `passou`, `falhou` ou `não executada (hardware)`. Cada falha abre issue.
4. **Medição:** o roteiro registra a RAM em repouso com o app aberto e fechado (RNF01) e confirma que nenhum processo do app permanece depois de fechar.
5. **Casos em `docs/07-testes.md`**, prefixo `T-RF26-nn`.
6. A promoção do job a obrigatório só acontece depois de três execuções verdes seguidas (mesma regra do {{CF15}}).

## Tarefas
- [ ] Casos `T-RF26-nn` em `docs/07-testes.md`
- [ ] `tests/settings/sem-terminal.bats` e o teste de cobertura de busca
- [ ] Roteiro da VM de aceite e modelo de registro
- [ ] Primeira execução registrada em `docs/testes/`
- [ ] Medição de RAM e de processos residuais

## Critérios de aceite
- [ ] O teste estático passa e falha em um PR de prova que acrescenta `konsole` em uma página (teste negativo automatizado)
- [ ] As 35 tarefas têm entrada de busca; o teste de cobertura falha se for removida uma
- [ ] No roteiro em VM, 35 de 35 tarefas ficam `passou` ou `não executada (hardware)`; nenhuma `falhou`, e as de hardware têm roteiro para o dono (meta herdada do RF26)
- [ ] Nenhuma tarefa aprovada mostra comando para copiar ou abre terminal (registrado por tarefa)
- [ ] RAM em repouso abaixo de 700 MiB (RNF01) com o app instalado, medida e registrada, e sem processo residual depois de fechar
- [ ] O PR fica abaixo de cerca de 2000 linhas

## Decisões de design pendentes do dono
Nenhuma. A lista de tarefas é do RF26; mudar a lista exige mudar o requisito.

## Riscos
- Tarefa de hardware sem cobertura. Mitigação: "não executada" com roteiro, nunca "passou".
- Falsos positivos do teste estático (palavra "terminal" em texto legítimo). Mitigação: o teste procura chamadas e instruções, e a lista de exceções exige justificativa.
- Depende de várias páginas. Mitigação: o teste cresce junto; as tarefas das páginas ainda não entregues ficam "pendente" e não contam como passou.
