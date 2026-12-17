# Cria as issues de docs/issues/backlog.json no GitHub (uso unico, em repositorio sem issues).
# Uso: .\scripts\create-issues.ps1 -Repo Ooliveiradev/DanOS
param([Parameter(Mandatory)][string]$Repo)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$root = Split-Path $PSScriptRoot -Parent
$items = [IO.File]::ReadAllText((Join-Path $root 'docs/issues/backlog.json'), $utf8) | ConvertFrom-Json

$existing = [int](gh api "repos/$Repo" --jq '.open_issues_count')
if ($existing -ne 0) { throw "O repositorio ja tem $existing issues/PRs abertos. Abortando para evitar duplicatas." }

$ms = @((gh api "repos/$Repo/milestones?state=all&per_page=100" | ConvertFrom-Json) | Sort-Object number | ForEach-Object { $_.number })
if ($ms.Count -lt 5) { throw 'Milestones nao encontrados.' }

$num = @{}
for ($i = 0; $i -lt $items.Count; $i++) { $num[$items[$i].k] = $i + 1 }
$title = @{}; foreach ($it in $items) { $title[$it.k] = $it.t }

$areaMap = @{ iso='area: iso'; theme='area: theme'; installer='area: installer'; 'dev-tools'='area: dev-tools'; security='area: security'; ci='area: ci'; hardware='area: hardware' }
$typeMap = @{ feat='type: feature'; docs='type: docs'; chore='type: chore' }
$prioMap = @{ h='priority: high'; m='priority: medium'; l='priority: low'; low='priority: low' }
$hEpico = "$([char]0xC9)pico"; $hDeps = "Depend$([char]0xEA)ncias"; $hCrit = "Crit$([char]0xE9)rios de aceite"

$tmp = Join-Path ([IO.Path]::GetTempPath()) 'danos-issue.json'
foreach ($it in $items) {
  $expected = $num[$it.k]
  $body = ''
  $labels = @($areaMap[$it.a], $prioMap[$it.p])
  if ($it.epic) {
    $labels += 'type: epic'
    $children = @($items | Where-Object { $_.e -eq $it.k })
    $body = "$($it.c)`n`n## Issues`n" + (($children | ForEach-Object { "- [ ] #$($num[$_.k]) $($_.t)" }) -join "`n")
  } else {
    $labels += $typeMap[$it.ty]
    $head = "**${hEpico}:** #$($num[$it.e])"
    if ($it.r) { $head += "`n**Requisitos:** $($it.r)" }
    if ($it.d) { $head += "`n**${hDeps}:** " + (($it.d | ForEach-Object { "#$($num[$_])" }) -join ', ') }
    $body = "$head`n`n## Contexto`n$($it.c)`n`n## Tarefas`n" + (($it.ts | ForEach-Object { "- [ ] $_" }) -join "`n") + "`n`n## ${hCrit}`n" + (($it.ok | ForEach-Object { "- [ ] $_" }) -join "`n")
    if ($it.gfi) { $labels += 'good first issue' }
    if ($it.flag -eq 'help') { $labels += 'help wanted' }
    if ($it.flag -eq 'decide') { $labels += 'status: needs-decision' }
  }
  $payload = @{ title = $it.t; body = $body; labels = [string[]]$labels; milestone = [int]$ms[$it.m] }
  [IO.File]::WriteAllText($tmp, ($payload | ConvertTo-Json -Depth 4), $utf8)

  $created = $null
  for ($try = 1; $try -le 4 -and -not $created; $try++) {
    $out = gh api -X POST "repos/$Repo/issues" --input $tmp --jq '.number' 2>&1
    if ($LASTEXITCODE -eq 0) { $created = [int]$out } else { Write-Host "retry $try ($($it.k)): $out"; Start-Sleep -Seconds (30 * $try) }
  }
  if (-not $created) { throw "Falha ao criar $($it.k)" }
  if ($created -ne $expected) { throw "Numero inesperado para $($it.k): $created (esperado $expected)" }
  Write-Host "#$created $($it.k)"
  Start-Sleep -Seconds 2
}
Remove-Item $tmp -ErrorAction SilentlyContinue
