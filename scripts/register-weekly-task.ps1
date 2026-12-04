# Register (or replace) the Windows scheduled task that runs scripts\publish-weekly.ps1 every week.
# Usage: scripts\register-weekly-task.ps1 [-Day Monday] [-At 03:30] [-Remove]
# Runs as the current user, only while logged on (git/gh credentials live in the user profile);
# StartWhenAvailable catches up a missed run after the PC was off or asleep.
param([string]$Day = 'Monday', [string]$At = '03:30', [switch]$Remove)
$ErrorActionPreference = 'Stop'
$name = 'ai-commit-report-weekly'
if ($Remove) { Unregister-ScheduledTask -TaskName $name -Confirm:$false; Write-Host "Removed $name"; return }

$script = Join-Path $PSScriptRoot 'publish-weekly.ps1'
$pwsh = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'   # not the pwsh MSIX alias, which is unreliable under Task Scheduler
$action = New-ScheduledTaskAction -Execute $pwsh -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$script`"" -WorkingDirectory (Split-Path $PSScriptRoot -Parent)
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $Day -At $At
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -WakeToRun -ExecutionTimeLimit (New-TimeSpan -Minutes 30) -MultipleInstances IgnoreNew -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Force `
    -Description 'Weekly refresh and deploy of https://davidveksler.com/commits/ (scripts\publish-weekly.ps1 in ai-commit-report).' | Out-Null
Get-ScheduledTask $name | Get-ScheduledTaskInfo | Select-Object @{n='Task';e={$name}}, NextRunTime | Format-List
