---
key: I3
size: S
---
**Épico:** {{EI}}
**Dependências:** nenhuma

## Problema
`docs/07-testes.md` e `docs/08-releases.md` dizem que os resultados de cada release ficam em `docs/testes/<versão>.md`. A pasta e o modelo não existem.

## Escopo
Um modelo reutilizável e o processo para preenchê-lo.

## Especificação
- **Modelo** `docs/testes/_modelo.md` com:
  - cabeçalho: versão do DanOS, hash da ISO, data, quem testou;
  - tabela de ambientes (VM e hardware), com modelo e firmware;
  - uma tabela por grupo de testes de `docs/07-testes.md` (T-BLD, T-INS, T-APP, T-DEV, T-SYS, T-BOOT), com colunas ID, resultado (passou, falhou, não executado), observações e link para issue em caso de falha;
  - medições de RAM, boot, fluidez e tamanho ({{EH}}), com a máquina de referência;
  - seção "problemas conhecidos".
- **Regra de release:** nenhum teste de prioridade M pode ficar `falhou` (`docs/08-releases.md`). O registro lista os `não executado` com motivo.
- **Resultados parciais** podem usar o mesmo modelo para builds noturnas importantes, marcados como "não é release".
- **Privacidade:** nunca incluir números de série ou MAC. Ver {{G1}}.

## Tarefas
- [ ] Criar `docs/testes/_modelo.md`
- [ ] Referenciar o modelo em `docs/07-testes.md` e `docs/08-releases.md`
- [ ] Preencher um registro de exemplo com a primeira ISO que iniciar ({{A1}})

## Critérios de aceite
- [ ] Modelo cobre todos os IDs de teste do documento de testes
- [ ] Documentos de testes e releases apontam para o modelo
