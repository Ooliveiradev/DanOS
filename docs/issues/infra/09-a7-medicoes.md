---
key: A7
size: L
---
**Épico:** {{EA}}
**Requisitos:** RNF01, RNF02, RNF03
**Dependências:** {{A3}}

## Problema
Metas de leveza só valem se alguém medir a cada mudança. Sem isso, o sistema engorda um pacote por vez.

## O que o CI mede e o que ele não mede
| Medida | No CI (VM) | Fonte de verdade |
|---|---|---|
| Tamanho da ISO | Sim, absoluto (RNF02) | CI |
| RAM em repouso | Sim, como **tendência** | Hardware real em {{H1}} (RNF01) |
| Tempo de boot | Sim, como tendência | Hardware real em {{H2}} (RNF03) |
| Fluidez com blur | **Não** | Hardware real em {{H3}} (RNF04) |

Uma VM em CI, sem GPU real, não representa o desktop de um usuário. Por isso o CI usa **comparação com a linha de base de `main`**, e os valores absolutos da meta ficam para medições em máquina real.

## Especificação
- Depois do boot da ISO instalada ou live, esperar 2 minutos e coletar `free -m` (coluna `used`), `systemd-analyze` e a lista de processos principais por RSS (`ps`).
- Gravar JSON `measure.json` com os valores, o commit e a versão da base.
- Comparar com a última medição de `main` (guardada como artefato ou em um arquivo de dados versionado). Falhar o job se a RAM subir mais de 5% ou o tamanho da ISO exceder o limite.
- Publicar em `$GITHUB_STEP_SUMMARY`. **Não** comentar em PR (PRs de forks não têm permissão de escrita).
- Medir também o top 10 de processos por memória, para saber o que engordou.

## Tarefas
- [ ] Script `scripts/measure.sh` que roda dentro da VM via serial/SSH e devolve JSON
- [ ] Armazenar e comparar com a linha de base de `main`
- [ ] Limites configuráveis em arquivo versionado (`tests/limits.json`)
- [ ] Resumo do job com tabela e variação em relação à base
- [ ] Documentar como a medição difere de hardware real

## Critérios de aceite
- [ ] Um PR que adicione um pacote grande de teste faz o job falhar pelo limite de tamanho
- [ ] A medição fica repetível: três execuções do mesmo commit variam menos de 3% na RAM
