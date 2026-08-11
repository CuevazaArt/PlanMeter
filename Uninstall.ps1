#Requires -Version 5.1
param(
    [string]$TaskNamePrefix = "PlanMeter"
)

$ErrorActionPreference = "Stop"

. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "lib\Common.ps1")
Assert-Administrator

Get-ScheduledTask -ErrorAction SilentlyContinue |
    Where-Object {
        $_.TaskName -like "${TaskNamePrefix}_*" -or
        $_.TaskName -like "SterenDataMonitor_*" -or
        $_.TaskName -eq "NetworkUsageMonitor"
    } |
    ForEach-Object {
        Unregister-ScheduledTask -TaskName $_.TaskName -Confirm:$false
        Write-Host "Eliminada: $($_.TaskName)"
    }

Write-Host "PlanMeter desinstalado (los logs en disco se conservan)."
