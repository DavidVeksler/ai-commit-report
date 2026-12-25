# One command: refresh data, rebuild, sync into davidveksler.com, commit, deploy, verify live.
# Usage: scripts\publish.ps1 [-SkipFetch] [-NoDeploy]
# Deploying is the approval gate: run it only when David has said to publish.
param([switch]$SkipFetch, [switch]$NoDeploy)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$site = Join-Path (Split-Path $root -Parent) 'davidveksler.com'
Set-Location $root

# Windows PowerShell 5.1 (the weekly task) turns redirected native stderr into a terminating error under
# 'Stop', and git push reports progress on stderr. Judge native commands by exit code only.
function Invoke-Native([string]$What, [scriptblock]$Command) {
    $ErrorActionPreference = 'Continue'
    & $Command
    if ($LASTEXITCODE) { throw "$What failed (exit $LASTEXITCODE)" }
}

if (Invoke-Native 'site status' { git -C $site status --porcelain }) { throw "davidveksler.com has uncommitted changes; commit or stash them first" }

$refresh = @()
if ($SkipFetch) { $refresh += '--skip-fetch' }
& "$PSScriptRoot\refresh.ps1" @refresh
if ($LASTEXITCODE) { throw "refresh failed" }
Invoke-Native 'sync' { python scripts/sync_site.py }

$asof = (Get-Content data/stats.json -Raw | ConvertFrom-Json)
Invoke-Native 'site add' { git -C $site add public/commits }
if (-not (Invoke-Native 'site status' { git -C $site status --porcelain })) { Write-Host "Site already current ($($asof.asof)); nothing to deploy."; exit 0 }
Invoke-Native 'site commit' { git -C $site commit -q -m "Update /commits: counts through $($asof.asof), $('{0:N0}' -f $asof.total) commits`n`nCo-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>" }
Invoke-Native 'site push' { git -C $site push -q }
# Keep the generator repo's data in git too.
Invoke-Native 'add' { git add data/stats.json }
if (Invoke-Native 'diff' { git diff --cached --name-only }) {
    Invoke-Native 'commit' { git commit -q -m "Refresh through $($asof.asof): $('{0:N0}' -f $asof.total) commits`n`nCo-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>" }
    Invoke-Native 'push' { git push -q origin main }
}
if ($NoDeploy) { Write-Host "Committed; skipped deploy."; exit 0 }

Push-Location $site
try { Invoke-Native 'deploy' { npm run deploy:win -- -Yes } } finally { Pop-Location }
$live = (Invoke-WebRequest "https://davidveksler.com/commits/?v=$(Get-Random)" -UseBasicParsing).Content
if ($live -notmatch [regex]::Escape("`"asof`":`"$($asof.asof)`"")) { throw "live page does not show asof $($asof.asof)" }
Write-Host "Live: https://davidveksler.com/commits/ now shows $($asof.asof), $('{0:N0}' -f $asof.total) commits"
