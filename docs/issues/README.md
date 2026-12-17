# Issues como código

| Arquivo ou pasta | Papel |
|---|---|
| `backlog.json` | Semente inicial do backlog (89 issues). Foi usada uma única vez por `scripts/create-issues.ps1`. Após a criação, o GitHub é a fonte de verdade. |
| `dual-boot/*.md` | Especificações detalhadas do épico de dual boot. Cada arquivo tem um cabeçalho (`key`, `issue`, `title`, `labels`, `milestone`, `parent`) e o corpo da issue em Markdown. |
| `0001-dual-boot-windows.md` | Resumo original da ideia. A decisão de arquitetura está em `../decisoes/0001-dual-boot-boot-e-secure-boot.md`. |

## Sincronizar com o GitHub
```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo <dono>/<repo> -DryRun
powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo <dono>/<repo>
```
O script cria as issues que faltam (reaproveitando as que já têm o mesmo título), resolve as referências `{{CHAVE}}` para `#número` e atualiza título, corpo, labels e milestone das demais. Edições feitas só no GitHub são sobrescritas na próxima execução, então altere o arquivo e sincronize.

## Referências
Dentro do corpo, `{{J3}}` vira `#87`. As chaves fixas de issues fora desta pasta estão no começo do script.
