# Gera o painel de progresso e atualiza a issue "Tracker de progresso".
# Uso: pwsh|powershell -File scripts/update-tracker.ps1 -Repo dono/repo [-DryRun]
# Requer: gh autenticado (GH_TOKEN no CI). Compativel com PowerShell 5.1 e 7.
param([Parameter(Mandatory)][string]$Repo, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8; $OutputEncoding = $utf8
$TrackerTitle = 'Tracker de progresso'
$points = @{ 'size: S' = 1; 'size: M' = 3; 'size: L' = 5; 'size: XL' = 8 }

# --- coleta (sem PRs) ---
$all = @()
for ($p = 1; $p -le 10; $p++) {
  $raw = gh api "repos/$Repo/issues?state=all&per_page=100&page=$p"
  if ($LASTEXITCODE -ne 0) { throw 'Falha ao listar issues' }
  $page = $raw | ConvertFrom-Json
  if (-not $page -or $page.Count -eq 0) { break }
  $all += @($page | Where-Object { -not $_.pull_request })
}
$tracker = $all | Where-Object { $_.title -eq $TrackerTitle } | Select-Object -First 1
$issues = @($all | Where-Object { $_.title -ne $TrackerTitle })

function Has-Label($i, $name) { return (@($i.labels | ForEach-Object { $_.name }) -contains $name) }
function Pts($i) { foreach ($l in $i.labels) { if ($points.ContainsKey($l.name)) { return $points[$l.name] } }; return 0 }
function Bar($done, $total) {
  if ($total -le 0) { return ('{0} 0%' -f ([string]::new([char]0x2591, 12))) }
  $n = [int][math]::Round(12 * $done / $total)
  $pct = [int][math]::Round(100 * $done / $total)
  return ('{0}{1} {2}%' -f ([string]::new([char]0x2588, $n)), ([string]::new([char]0x2591, 12 - $n)), $pct)
}
function Row($name, $items) {
  $total = $items.Count; $done = @($items | Where-Object { $_.state -eq 'closed' }).Count
  $ptsT = ($items | ForEach-Object { Pts $_ } | Measure-Object -Sum).Sum
  $ptsD = (@($items | Where-Object { $_.state -eq 'closed' }) | ForEach-Object { Pts $_ } | Measure-Object -Sum).Sum
  if (-not $ptsT) { $ptsT = 0 }; if (-not $ptsD) { $ptsD = 0 }
  return "| $name | $(Bar $done $total) | $done/$total | $ptsD/$ptsT |"
}

$work = @($issues | Where-Object { -not (Has-Label $_ 'type: epic') })
$epics = @($issues | Where-Object { Has-Label $_ 'type: epic' })
$open = @($work | Where-Object { $_.state -eq 'open' })

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine('> Painel gerado automaticamente por `scripts/update-tracker.ps1`. N' + [char]0xE3 + 'o edite a m' + [char]0xE3 + 'o.')
[void]$sb.AppendLine("> Atualizado em $([DateTime]::UtcNow.ToString('yyyy-MM-dd HH:mm')) UTC. Pontos: S=1, M=3, L=5, XL=8.")
[void]$sb.AppendLine()
[void]$sb.AppendLine('## Vis' + [char]0xE3 + 'o geral')
[void]$sb.AppendLine('| Escopo | Progresso | Issues | Pontos |')
[void]$sb.AppendLine('|---|---|---|---|')
[void]$sb.AppendLine((Row 'Projeto' $work))
[void]$sb.AppendLine()

[void]$sb.AppendLine('## Por milestone')
[void]$sb.AppendLine('| Milestone | Progresso | Issues | Pontos |')
[void]$sb.AppendLine('|---|---|---|---|')
$groups = $work | Group-Object { if ($_.milestone) { $_.milestone.number } else { 0 } } | Sort-Object { [int]$_.Name }
foreach ($g in $groups) {
  $title = if ($g.Group[0].milestone) { $g.Group[0].milestone.title } else { '(sem milestone)' }
  [void]$sb.AppendLine((Row $title $g.Group))
}
[void]$sb.AppendLine()

[void]$sb.AppendLine('## Por ' + [char]0xE9 + 'pico')
[void]$sb.AppendLine('| ' + [char]0xC9 + 'pico | Progresso | Issues | Pontos |')
[void]$sb.AppendLine('|---|---|---|---|')
foreach ($e in ($epics | Sort-Object number)) {
  $refs = [regex]::Matches($e.body, '(?m)^- \[[ xX]\] #(\d+)') | ForEach-Object { [int]$_.Groups[1].Value } | Sort-Object -Unique
  $kids = @($work | Where-Object { $refs -contains [int]$_.number })
  $name = ($e.title -replace '^\[.pico\]\s*', '')
  [void]$sb.AppendLine((Row "#$($e.number) $name" $kids))
}
[void]$sb.AppendLine()

$high = @($open | Where-Object { Has-Label $_ 'priority: high' } | Sort-Object number)
[void]$sb.AppendLine('## Prioridade alta em aberto (' + $high.Count + ')')
foreach ($i in $high) { [void]$sb.AppendLine("- #$($i.number) $($i.title)") }
[void]$sb.AppendLine()

$dec = @($open | Where-Object { Has-Label $_ 'status: needs-decision' } | Sort-Object number)
[void]$sb.AppendLine('## Decis' + [char]0xF5 + 'es pendentes (' + $dec.Count + ')')
foreach ($i in $dec) { [void]$sb.AppendLine("- #$($i.number) $($i.title)") }
[void]$sb.AppendLine()

$blk = @($open | Where-Object { Has-Label $_ 'status: blocked' } | Sort-Object number)
[void]$sb.AppendLine('## Bloqueadas (' + $blk.Count + ')')
foreach ($i in $blk) { [void]$sb.AppendLine("- #$($i.number) $($i.title)") }
[void]$sb.AppendLine()

$noSize = @($open | Where-Object { (Pts $_) -eq 0 })
[void]$sb.AppendLine('## Higiene do backlog')
[void]$sb.AppendLine("- Issues abertas sem estimativa (`size:`): **$($noSize.Count)** de $($open.Count).")
$noMs = @($open | Where-Object { -not $_.milestone })
[void]$sb.AppendLine("- Issues abertas sem milestone: **$($noMs.Count)**.")

$body = $sb.ToString()
if ($DryRun) { $body; return }

$tmp = Join-Path ([IO.Path]::GetTempPath()) 'danos-tracker.json'
if ($tracker) {
  [IO.File]::WriteAllText($tmp, (@{ body = $body } | ConvertTo-Json), $utf8)
  gh api -X PATCH "repos/$Repo/issues/$($tracker.number)" --input $tmp --jq '.html_url'
} else {
  [IO.File]::WriteAllText($tmp, (@{ title = $TrackerTitle; body = $body } | ConvertTo-Json), $utf8)
  gh api -X POST "repos/$Repo/issues" --input $tmp --jq '.html_url'
}
Remove-Item $tmp -ErrorAction SilentlyContinue
