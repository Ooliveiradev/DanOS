---
key: A6
size: M
---
**Épico:** {{EA}}
**Requisitos:** RF11, RF12
**Dependências:** nenhuma (pode começar já)

## Problema
`danos-appearance` altera tema e blur chamando `kwriteconfig`, `plasma-apply-*` e `dbus-send`. Hoje não há teste nenhum, e {{C7}} vai reescrever o script. Testes primeiro garantem que a reescrita não quebre o comportamento.

## Dados verificados
`bats` existe no arquivo do 24.04 (1.10.0) e do 26.04 (1.13.0). `shellcheck` também (0.9.0 no 24.04).

## Escopo
Suíte `bats` que roda sem KDE instalado, com **comandos simulados** (stubs) no `PATH`.

## Especificação
- Pasta `tests/appearance/` com `*.bats` e `stubs/` (scripts que registram os argumentos em um arquivo).
- Stubs: `kwriteconfig6`, `kwriteconfig5`, `plasma-apply-colorscheme`, `plasma-apply-desktoptheme`, `dbus-send`.
- `HOME` e `XDG_CONFIG_HOME` apontados para uma pasta temporária por teste.
- Casos:
  | ID | Caso | Esperado |
  |---|---|---|
  | T-APP-10 | `dark` | chama `plasma-apply-colorscheme` com o esquema escuro e grava `THEME=dark` |
  | T-APP-11 | `light` | idem para claro |
  | T-APP-12 | `blur off` | grava `blurEnabled false` e chama `reconfigure` por D-Bus |
  | T-APP-13 | `blur on` | grava `blurEnabled true` |
  | T-APP-14 | `status` | imprime tema e vidro fosco |
  | T-APP-15 | argumento inválido | código de saída 2 e mensagem de uso |
  | T-APP-16 | estado persistido | segunda execução lê `appearance.conf` |
  | T-APP-17 | `kwriteconfig6` ausente, `kwriteconfig5` presente | usa o 5 |
  | T-APP-18 | nenhum dos dois | mensagem de erro clara em pt-BR, sem gravar nada |
  | T-APP-19 | `apply` repetido | idempotente: mesmos efeitos, sem erro |
- Teste que o script não grava fora de `$XDG_CONFIG_HOME` e do `kwinrc` indicado.

## Tarefas
- [ ] Estrutura `tests/appearance/` e stubs
- [ ] Implementar os casos T-APP-10 a T-APP-19 (os que falharem hoje viram requisitos para {{C7}})
- [ ] Job `tests` no CI instalando `bats` do repositório do Ubuntu
- [ ] Documentar `bats tests/` em `CONTRIBUTING.md`

## Critérios de aceite
- [ ] Suíte roda localmente e no CI em menos de 30 segundos
- [ ] Falhas conhecidas do script atual estão marcadas e listadas em {{C7}}
