---
key: A5
size: M
---
**Épico:** {{EA}}
**Requisitos:** RF01
**Dependências:** {{A1}}, {{A3}}, {{A12}}

## Problema
Quem quer testar a versão mais recente do DanOS precisa compilar a ISO ou procurar artefatos de CI que expiram. Builds noturnas dão um ponto de teste estável e estimulam feedback.

## Escopo
Gerar, testar e publicar a ISO de `main` uma vez por dia, quando houver mudança. **Não** é uma release estável ({{F4}} e `docs/08-releases.md` tratam das releases).

## Especificação
- Gatilho: `schedule` (cron diário) e `workflow_dispatch`. Só roda na branch padrão.
- Pula a execução se o commit de `main` não mudou desde a última noturna.
- Etapas: `build` → `boot-test` ({{A3}}) → publicação.
- Publicação (destino definido em {{A12}}): ISO, `SHA256SUMS`, log do build. A pré-release `nightly` no GitHub guarda as notas e os **links**, e os arquivos pequenos (`SHA256SUMS`).
- Retenção: manter as últimas 7 noturnas, remover as anteriores.
- Falhou o boot-test: não publica, e abre ou comenta uma issue de falha com label `area: ci`.
- Nome do arquivo: `danos-nightly-AAAAMMDD-<sha7>-amd64.iso`.

## Tarefas
- [ ] Workflow `nightly.yml` com `schedule`, permissões mínimas e ambiente protegido para o segredo de upload
- [ ] Lógica de "sem mudanças, pular"
- [ ] Publicação conforme {{A12}} e atualização da pré-release
- [ ] Política de retenção (7 noturnas)
- [ ] Aviso de falha por issue
- [ ] Texto da pré-release com aviso: "pré-alfa, não use em máquina com dados importantes"

## Critérios de aceite
- [ ] Três noites seguidas gerando e publicando, ou pulando por falta de mudança
- [ ] Hash do arquivo publicado confere com `SHA256SUMS`
- [ ] Nenhum segredo disponível a jobs de PR (verificado revisando o workflow)
