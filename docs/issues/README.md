# Issues como código

As issues do projeto têm a especificação versionada neste diretório. Cada arquivo vira o corpo de uma issue no GitHub.

## Acompanhamento
O progresso fica na issue fixada **Tracker de progresso**, gerada por `scripts/update-tracker.ps1` e atualizada pelo workflow `tracker` a cada mudança de issue e uma vez por dia. Ela mostra o avanço por milestone e por épico (em issues e em pontos), as pendências de prioridade alta, as decisões em aberto, as issues bloqueadas e a higiene do backlog (sem estimativa ou sem milestone).

## Organização
| Pasta | Conteúdo |
|---|---|
| `infra/` | Épico A: build, CI, publicação (A1 a A12) |
| `desktop/` | Épico B: sessão live, Firefox sem Snap, rede, idiomas (B1 a B8) |
| `tema/` | Épico C: vidro fosco, claro e escuro, marca (C1 a C16) |
| `instalador/` | Épico D: Calamares, LUKS, NVIDIA, Btrfs (D1 a D8, exceto D5) |
| `dev/` | Épico E: ferramentas de desenvolvimento (E1 a E9) |
| `seguranca/` | Épico F: privacidade, firewall, cadeia de suprimentos (F1 a F6) |
| `hardware/` | Épico G: kernel, notebooks, HiDPI, impressoras, ARM64 (G1 a G7) |
| `desempenho/` | Épico H: RAM, boot, fluidez, tamanho (H1 a H4) |
| `comunidade/` | Épico I: documentação, REUSE, comunidade, site (I1 a I6) |
| `configuracoes/` | Épico ECF: app próprio de Configurações do DanOS (CF01 a CF40, ADR 0005). A #37 (C9) é o KCM de Aparência, reaproveitado como página do app |
| `dual-boot/` | Épico J e issues relacionadas, incluindo o Secure Boot (D5) |
| `backlog.json` | Semente inicial (89 issues). Usada uma vez por `scripts/create-issues.ps1`. Depois disso, a fonte de verdade são estes arquivos e o GitHub. |
| `0001-dual-boot-windows.md` | Resumo original da ideia de dual boot. A decisão está em `../decisoes/0001-dual-boot-boot-e-secure-boot.md`. |

## Formato de uma especificação
Cabeçalho entre `---`:
| Campo | Uso |
|---|---|
| `key` | Obrigatório. Chave da issue (`A1`, `EJ`, `N4`). Issues do `backlog.json` mantêm o número (posição + 1). |
| `title`, `labels`, `milestone` | Opcionais para issues existentes (se ausentes, mantém o que já está no GitHub). Obrigatórios para issues novas. `labels` separadas por `\|`. `milestone` é o índice de 0 a 4. |
| `size` | `S`, `M`, `L` ou `XL`. Gera o rótulo `size: X` (1, 3, 5 e 8 pontos no tracker). |
| `parent` | Chave do épico, para issues novas. |

Depois do cabeçalho vem o corpo em Markdown. `{{CHAVE}}` vira `#número`. Os épicos recebem automaticamente a lista de issues filhas.

## Como preencher uma issue (modelo)
Epico e requisitos; **Problema**; **Dados verificados** (com a fonte, e marcação clara do que **não** foi confirmado); **Escopo** e **Fora de escopo**; **Especificação**; **Tarefas** pequenas e verificáveis; **Critérios de aceite** medíveis; **Riscos**.

Regra de ouro: não afirmar o que não foi verificado. O que depende de teste fica marcado como "a confirmar".

## Sincronizar com o GitHub
```powershell
# simular
powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo <dono>/<repo> -DryRun
# aplicar tudo ou só algumas chaves
powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo <dono>/<repo> -Only "A1,A2"
```
O script cria as issues novas (reaproveitando as de mesmo título), resolve as referências e atualiza corpo, rótulos e milestone das demais. Edições feitas só no GitHub são sobrescritas na próxima execução: altere o arquivo e sincronize.

## Regra de estimativa
| Rótulo | Pontos | Significado |
|---|---|---|
| `size: S` | 1 | menos de 1 dia |
| `size: M` | 3 | 1 a 3 dias |
| `size: L` | 5 | 3 a 7 dias |
| `size: XL` | 8 | mais de 1 semana: dividir em issues menores após o primeiro passo |
