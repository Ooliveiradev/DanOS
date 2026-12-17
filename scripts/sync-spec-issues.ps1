# Sincroniza as especificacoes em docs/issues/<pasta>/*.md com as issues do GitHub.
# - Issues do backlog.json: o numero e (indice + 1). Basta informar "key" no cabecalho.
# - Issues novas: informe title, labels e milestone no cabecalho. Sao criadas se o titulo ainda nao existir.
# - Campos opcionais do cabecalho: title, labels ("a | b"), milestone (indice 0..4), parent, size (S|M|L|XL), issue.
# - Referencias {{CHAVE}} no corpo viram #numero.
# Uso: powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo dono/repo [-DryRun] [-Only CH1,CH2]
param([Parameter(Mandatory)][string]$Repo, [switch]$DryRun, [string[]]$Only)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
# PowerShell 5.1 decodifica a saida de programas nativos (gh) com a pagina de codigo do console. Forcar UTF-8.
[Console]::OutputEncoding = $utf8; $OutputEncoding = $utf8
$root = Split-Path $PSScriptRoot -Parent
$issuesDir = Join-Path $root 'docs/issues'

# --- backlog.json: chave -> numero ---
$backlog = [IO.File]::ReadAllText((Join-Path $issuesDir 'backlog.json'), $utf8) | ConvertFrom-Json
$num = @{}; $btitle = @{}
for ($i = 0; $i -lt $backlog.Count; $i++) { $num[$backlog[$i].k] = $i + 1; $btitle[$backlog[$i].k] = $backlog[$i].t }

function Read-Spec($path) {
  $lines = [IO.File]::ReadAllText($path, $utf8) -split "`r?`n"
  if ($lines[0].Trim() -ne '---') { throw "Cabecalho ausente em $path" }
  $meta = @{}; $i = 1
  while ($lines[$i].Trim() -ne '---') {
    $idx = $lines[$i].IndexOf(':')
    $meta[$lines[$i].Substring(0, $idx).Trim()] = $lines[$i].Substring($idx + 1).Trim()
    $i++
  }
  $meta['body'] = (($lines[($i + 1)..($lines.Count - 1)]) -join "`n").Trim()
  $meta['file'] = $path
  return [pscustomobject]$meta
}

$specs = @()
foreach ($d in (Get-ChildItem $issuesDir -Directory)) {
  $specs += @(Get-ChildItem $d.FullName -Filter *.md | Sort-Object Name | ForEach-Object { Read-Spec $_.FullName })
}
$keys = @($specs | ForEach-Object { $_.key })
if (($keys | Group-Object | Where-Object Count -gt 1)) { throw 'Chaves duplicadas nas especificacoes.' }

$ms = @((gh api "repos/$Repo/milestones?state=all&per_page=100" | ConvertFrom-Json) | Sort-Object number | ForEach-Object { $_.number })

$byTitle = @{}
for ($p = 1; $p -le 10; $p++) {
  $page = gh api "repos/$Repo/issues?state=all&per_page=100&page=$p" | ConvertFrom-Json
  if (-not $page) { break }
  foreach ($x in $page) { if (-not $x.pull_request) { $byTitle[$x.title] = [int]$x.number } }
}
foreach ($s in $specs) {
  if ($num.ContainsKey($s.key)) { continue }
  if ($s.issue) { $num[$s.key] = [int]$s.issue }
  elseif ($s.title -and $byTitle.ContainsKey($s.title)) { $num[$s.key] = $byTitle[$s.title] }
}

$tmp = Join-Path ([IO.Path]::GetTempPath()) 'danos-spec.json'
function Call-Api($method, $path, $payload) {
  [IO.File]::WriteAllText($tmp, ($payload | ConvertTo-Json -Depth 5), $utf8)
  for ($try = 1; $try -le 4; $try++) {
    $out = gh api -X $method $path --input $tmp 2>&1
    if ($LASTEXITCODE -eq 0) { return ($out | ConvertFrom-Json) }
    Write-Host "retry $try : $out"; Start-Sleep -Seconds (20 * $try)
  }
  throw "Falha em $method $path"
}
function Selected($s) { return (-not $Only) -or ($Only -contains $s.key) }

# --- passo 1: criar as novas ---
foreach ($s in $specs) {
  if ($num.ContainsKey($s.key) -or -not (Selected $s)) { continue }
  foreach ($f in 'title', 'labels', 'milestone') { if (-not $s.$f) { throw "Issue nova '$($s.key)' sem '$f' no cabecalho." } }
  if ($DryRun) { Write-Host "[dry-run] criaria: $($s.title)"; $num[$s.key] = 9000 + [array]::IndexOf($keys, $s.key); continue }
  $payload = @{ title = $s.title; body = 'Especificacao em preparo.'; labels = [string[]]($s.labels -split '\s*\|\s*'); milestone = [int]$ms[[int]$s.milestone] }
  $r = Call-Api POST "repos/$Repo/issues" $payload
  $num[$s.key] = [int]$r.number
  Write-Host "criada #$($r.number) $($s.key)"
  Start-Sleep -Seconds 2
}

function Resolve-Refs($text) {
  return [regex]::Replace($text, '\{\{(\w+)\}\}', { param($m) $k = $m.Groups[1].Value; if (-not $num.ContainsKey($k)) { throw "Chave desconhecida: $k" }; "#$($num[$k])" })
}

# --- passo 2: atualizar ---
foreach ($s in $specs) {
  if (-not (Selected $s)) { continue }
  $n = $num[$s.key]
  $body = Resolve-Refs $s.body
  $isEpic = $false
  foreach ($b in $backlog) { if ($b.k -eq $s.key -and $b.epic) { $isEpic = $true } }
  if ($s.key -eq 'EJ') { $isEpic = $true }
  if ($isEpic) {
    $kids = @()
    foreach ($b in $backlog) { if ($b.e -eq $s.key) { $t = $b.t; foreach ($x in $specs) { if ($x.key -eq $b.k -and $x.title) { $t = $x.title } }; $kids += [pscustomobject]@{ n = $num[$b.k]; t = $t } } }
    foreach ($x in $specs) { if ($x.parent -eq $s.key -and $x.title -and -not ($kids | Where-Object { $_.n -eq $num[$x.key] })) { $kids += [pscustomobject]@{ n = $num[$x.key]; t = $x.title } } }
    $body += "`n`n## Issues`n" + ((($kids | Sort-Object n) | ForEach-Object { "- [ ] #$($_.n) $($_.t)" }) -join "`n")
  }
  $payload = @{ body = $body }
  if ($s.title) { $payload['title'] = $s.title }
  if ($s.milestone) { $payload['milestone'] = [int]$ms[[int]$s.milestone] }
  if ($DryRun) { Write-Host "[dry-run] atualizaria #$n $($s.key)"; continue }
  # labels: as do cabecalho, ou as atuais; sempre troca o size:
  $cur = (gh api "repos/$Repo/issues/$n" | ConvertFrom-Json)
  $labels = @(); if ($s.labels) { $labels = @($s.labels -split '\s*\|\s*') } else { $labels = @($cur.labels | ForEach-Object { $_.name }) }
  if ($s.size) { $labels = @($labels | Where-Object { $_ -notlike 'size:*' }) + "size: $($s.size)" }
  $payload['labels'] = [string[]]$labels
  Call-Api PATCH "repos/$Repo/issues/$n" $payload | Out-Null
  Write-Host "atualizada #$n $($s.key)"
  Start-Sleep -Seconds 2
}
Remove-Item $tmp -ErrorAction SilentlyContinue
