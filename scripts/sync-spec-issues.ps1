# Sincroniza docs/issues/dual-boot/*.md com as issues do GitHub (cria as novas e atualiza as existentes).
# Uso: powershell -ExecutionPolicy Bypass -File .\scripts\sync-spec-issues.ps1 -Repo Ooliveiradev/DanOS [-DryRun]
param([Parameter(Mandatory)][string]$Repo, [switch]$DryRun)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$root = Split-Path $PSScriptRoot -Parent
$dir = Join-Path $root 'docs/issues/dual-boot'

# Issues existentes referenciadas por chave nos textos.
$known = @{ ED = 4; A3 = 13; D3 = 47; D5 = 49; D6 = 50; C12 = 40 }

function Read-Spec($path) {
  $lines = [IO.File]::ReadAllText($path, $utf8) -split "`r?`n"
  if ($lines[0].Trim() -ne '---') { throw "Front matter ausente em $path" }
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

$specs = @(Get-ChildItem $dir -Filter *.md | Sort-Object Name | ForEach-Object { Read-Spec $_.FullName })
$ms = @((gh api "repos/$Repo/milestones?state=all&per_page=100" | ConvertFrom-Json) | Sort-Object number | ForEach-Object { $_.number })

# Mapa titulo -> numero das issues existentes (evita duplicar em nova execucao).
$byTitle = @{}
for ($p = 1; $p -le 5; $p++) {
  $page = gh api "repos/$Repo/issues?state=all&per_page=100&page=$p" | ConvertFrom-Json
  if (-not $page) { break }
  foreach ($x in $page) { if (-not $x.pull_request) { $byTitle[$x.title] = [int]$x.number } }
}

$num = @{}
foreach ($k in $known.Keys) { $num[$k] = $known[$k] }
foreach ($s in $specs) {
  if ($s.issue) { $num[$s.key] = [int]$s.issue }
  elseif ($byTitle.ContainsKey($s.title)) { $num[$s.key] = $byTitle[$s.title] }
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

# Passo 1: criar as issues novas com corpo provisorio.
foreach ($s in $specs) {
  if ($num.ContainsKey($s.key)) { continue }
  if ($DryRun) { Write-Host "[dry-run] criaria: $($s.title)"; $num[$s.key] = 9000 + $specs.IndexOf($s); continue }
  $payload = @{ title = $s.title; body = 'Especificacao em preparo.'; labels = [string[]]($s.labels -split '\s*\|\s*'); milestone = [int]$ms[[int]$s.milestone] }
  $r = Call-Api POST "repos/$Repo/issues" $payload
  $num[$s.key] = [int]$r.number
  Write-Host "criada #$($r.number) $($s.key)"
  Start-Sleep -Seconds 2
}

# Passo 2: resolver referencias e atualizar todas.
function Resolve-Refs($text) {
  return [regex]::Replace($text, '\{\{(\w+)\}\}', { param($m) $k = $m.Groups[1].Value; if (-not $num.ContainsKey($k)) { throw "Chave desconhecida: $k" }; "#$($num[$k])" })
}
foreach ($s in $specs) {
  $body = Resolve-Refs $s.body
  if ($s.key -eq 'EJ') {
    $kids = $specs | Where-Object { $_.parent -eq 'EJ' }
    $body += "`n`n## Issues`n" + (($kids | ForEach-Object { "- [ ] #$($num[$_.key]) $($_.title)" }) -join "`n")
  }
  elseif ($s.parent) { }
  $payload = @{ title = $s.title; body = $body; labels = [string[]]($s.labels -split '\s*\|\s*'); milestone = [int]$ms[[int]$s.milestone] }
  if ($DryRun) { Write-Host "[dry-run] atualizaria #$($num[$s.key]) $($s.key)"; continue }
  Call-Api PATCH "repos/$Repo/issues/$($num[$s.key])" $payload | Out-Null
  Write-Host "atualizada #$($num[$s.key]) $($s.key)"
  Start-Sleep -Seconds 2
}
Remove-Item $tmp -ErrorAction SilentlyContinue
