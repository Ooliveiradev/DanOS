---
key: A4
size: M
---
**Épico:** {{EA}}
**Requisitos:** RNF05
**Dependências:** {{A1}}

## Problema
Os workflows atuais (`lint`, `dco`, `build-iso`) são mínimos. Para uma ISO de vários GiB, precisamos de cache, controle de espaço, tempo e custo, sem enfraquecer a segurança já configurada.

## Estado atual (já feito no PR #90 e na auditoria de workflows)
Permissões `contents: read`, actions fixadas por SHA (`actions/checkout` na v7.0.1, Node 24), `concurrency` com cancelamento, `persist-credentials: false`, aprovação manual para PRs de colaboradores externos, `timeout-minutes` em `lint` e `dco`. O `build-iso` está **somente manual** até a primeira ISO compilar, porque falhava em 6 de 6 PRs e só gerava ruído. O `tracker` dispara só em mudanças de estado de issue e uma vez por dia.

## Escopo
Reorganizar o pipeline em jobs com responsabilidades separadas e medir o que ainda não sabemos.

## Especificação
| Job | Quando | Conteúdo |
|---|---|---|
| `lint` | todo PR e push em `main` | `reuse`, `shellcheck`, DCO, `scripts/check-packages.sh` ({{A1}}) |
| `build` | PR que toca `iso/`, `scripts/` ou workflows; nightly | gera a ISO e anexa artefato (retenção 14 dias) |
| `boot-test` | depois de `build` | {{A3}} |
| `measure` | depois de `boot-test` | {{A7}} |

- **Espaço em disco:** medir `df -h` no início e no fim do `build` e registrar no resumo do job. Se faltar, liberar espaço removendo diretórios pré-instalados do runner com comandos próprios, sem action de terceiros (o repositório só permite actions do GitHub e `fsfe/reuse-action`).
- **Cache:** `actions/cache` (action do GitHub) para o cache de pacotes `.deb` e para o *bootstrap* base, com chave derivada do hash das listas de pacotes e da base. Cache de PR não deve poluir o de `main`.
- **Resumo:** `$GITHUB_STEP_SUMMARY` com tamanho da ISO, tempo de cada etapa e espaço em disco.
- **Limites:** `timeout-minutes` em todos os jobs. Um job de runner hospedado tem limite de 6 horas, e o alvo é abaixo de 60 minutos.
- **Segurança:** nenhum segredo disponível em jobs de PR. Jobs que publicam só rodam em `main` e tags ({{A12}}).

## Tarefas
- [ ] Separar `lint`, `build`, `boot-test`, `measure` em jobs com `needs`
- [ ] Cache de pacotes e do bootstrap com chave estável
- [ ] Resumo do job com tamanho, tempo e disco
- [ ] Definir `timeout-minutes` com base na primeira medição real
- [ ] Documentar o desenho em `CONTRIBUTING.md` (como reproduzir cada job localmente)
- [ ] Marcar `lint` (`reuse`, `shellcheck`, `signoff`) como obrigatório na proteção do `main` e revisar quando `boot-test` virar obrigatório

## Critérios de aceite
- [ ] Segunda execução do `build` mais rápida que a primeira, com o ganho registrado
- [ ] Nenhum job de PR acessa segredos
- [ ] Todas as actions continuam fixadas por SHA

## Riscos
- Cache grande consome a cota de cache do repositório. Medir o tamanho e definir política de limpeza.
