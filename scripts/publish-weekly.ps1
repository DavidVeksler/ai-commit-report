# Weekly unattended run of publish.ps1 (started by the "ai-commit-report-weekly" scheduled task).
# Logs to .cache\weekly\<date>.log (gitignored) and keeps the last 12 logs. Exit code is publish.ps1's.
# Register or change the schedule with scripts\register-weekly-task.ps1.
$ErrorActionPreference = 'Continue'
$root = Split-Path $PSScriptRoot -Parent
$logDir = Join-Path $root '.cache\weekly'
New-Item -ItemType Directory -Force $logDir | Out-Null
$log = Join-Path $logDir ("{0:yyyy-MM-dd-HHmm}.log" -f (Get-Date))
$env:PATH = "$env:USERPROFILE\bin;$env:PATH"   # gh/git credential shims (see ~/AGENTS.md)

"[{0:u}] start" -f (Get-Date) | Tee-Object $log
$code = 0
try { & "$PSScriptRoot\publish.ps1" *>&1 | Tee-Object $log -Append }
catch { $code = 1; "ERROR: $_" | Tee-Object $log -Append }   # without this a throw ends the run with nothing logged
"[{0:u}] exit $code" -f (Get-Date) | Tee-Object $log -Append

Get-ChildItem $logDir -Filter *.log | Sort-Object Name -Descending | Select-Object -Skip 12 | Remove-Item -Force
exit $code
