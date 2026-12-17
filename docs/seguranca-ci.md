# Segurança da cadeia de suprimentos do CI

O CI controla o que entra na ISO. Se uma dependência do CI for comprometida, a ISO sai comprometida. Este documento reúne as verificações automáticas e as rotinas manuais (issue #66, RNF05 e RNF06). A política de atualização de actions está em [CONTRIBUTING.md](../CONTRIBUTING.md), seção "CI e dependências".

## Verificação automática: `scripts/audit-workflows.sh`
O job `workflows` do workflow `lint` roda o script em todo PR e reprova se achar:

| Regra | Motivo |
|---|---|
| `uses:` externa sem SHA de 40 caracteres e sem tag em comentário | Tags podem ser movidas; o SHA não. |
| Action fora da lista (`actions/*`, `github/*`, `fsfe/reuse-action`) | Toda action nova entra na lista **depois** de revisão. |
| Workflow sem `permissions:` no nível raiz | Sem ele, o token herda as permissões padrão do repositório. |
| `actions/checkout` sem `persist-credentials: false` | O token ficaria gravado no `.git` do runner. |
| `${{ ... }}` dentro de `run:` | Dado de evento (título de PR, nome de branch) vira comando de shell. Passe por `env:` e use `"$VARIAVEL"`. |
| Gatilho `pull_request_target` | Executa código de PR com acesso a segredos. |

Reproduzir localmente: `scripts/audit-workflows.sh` (sem argumentos, audita `.github/workflows`). Os testes ficam em `tests/supply-chain/`.

Limite: a análise é por linhas, não um parser YAML completo. Um `run:` de várias linhas sem `|` ou `>` não é inspecionado, então use sempre bloco.

## Como adicionar uma action nova
1. Justifique no PR por que ela é necessária e por que o `run:` com ferramentas já presentes no runner não basta.
2. Leia o código e as notas da versão. Prefira actions do GitHub.
3. Fixe o SHA do commit da tag oficial e deixe a tag em comentário: `uses: dono/acao@<sha40> # v1.2.3`. Confira com `git ls-remote https://github.com/dono/acao 'refs/tags/v1.2.3*'` (para tag anotada, vale o SHA da linha `^{}`).
4. Se o dono não for o GitHub, inclua-a na lista de permitidas do repositório (Configurações > Actions > General) **e** na checagem de `nome` dentro de `scripts/audit-workflows.sh`, no mesmo PR.

## Downloads externos no build
Chave, binário ou pacote baixado fora dos repositórios Ubuntu exige no script o hash SHA-256 ou a impressão digital GPG esperados, conferidos antes do uso, com falha se não baterem. A imagem base do contêiner é fixada por *digest* (issue #20).

## Revisão trimestral (roteiro do dono)
Faça uma vez por trimestre e registre a data e o resultado em um comentário da issue #66.

1. **Avisos dos runs.** Aba Actions: abra os últimos runs de `lint`, `tests` e `build-iso` e leia as anotações de aviso (por exemplo, runtime descontinuado). Atualize uma action só por motivo concreto, seguindo a política do CONTRIBUTING.
2. **Dependabot.** Configurações > Segurança > Dependabot: atualizações de segurança ativas e nenhum PR de versão aberto. `gh pr list -R Ooliveiradev/DanOS --label "area: ci" --search "author:app/dependabot"` deve vir vazio, salvo alertas de segurança.
3. **Permissões do token.** Configurações > Actions > General: *Workflow permissions* em "Read repository contents" e sem "Allow GitHub Actions to create and approve pull requests". Aprovação manual para PRs de colaboradores externos (primeira contribuição) ligada.
4. **Segredos e ambientes.** `gh secret list -R Ooliveiradev/DanOS` e `gh api repos/Ooliveiradev/DanOS/environments`: cada segredo tem dono e uso conhecido. Remova o que não é usado. Nenhum job de PR usa segredos.
5. **Scanning de segredos.** Configurações > Segurança: *Secret scanning* e *Push protection* ligados.
6. **Lista de permitidas.** Configurações > Actions > General: só as actions do GitHub e `fsfe/reuse-action`.
7. **Auditoria dos workflows.** `scripts/audit-workflows.sh` sem achados.

## `gitleaks` local (opcional)
O GitHub já faz o *secret scanning*. Para checar antes de abrir o PR:

```sh
gitleaks detect --source . --no-banner     # histórico
gitleaks protect --staged --no-banner      # só o que está no stage
```
