#Requires -Version 5.1
<#
.SYNOPSIS
  Instala PlanMeter:
  - Al iniciar sesion
  - Cada N horas
  - Reporte semanal (opcional)
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [string]$TaskNamePrefix = "PlanMeter"
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir "lib\Common.ps1")
$root = Get-PlanMeterRoot -CallerRoot $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path (Join-Path $root "lib\Common.ps1"))) {
    $root = $scriptDir
}
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root
Assert-Administrator

$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$measureScript = Join-Path $root "Measure.ps1"
$weeklyScript = Join-Path $root "Weekly-Report.ps1"
if (-not (Test-Path -LiteralPath $measureScript)) {
    throw "No se encontro Measure.ps1"
}

$intervalHours = 2
if ($config.intervalHours) { $intervalHours = [int]$config.intervalHours }
if ($intervalHours -lt 1) { $intervalHours = 2 }

$startupDelayMinutes = 2
if ($config.startupDelayMinutes) { $startupDelayMinutes = [int]$config.startupDelayMinutes }

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 15)

$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited

function Register-PlanMeterActionTask {
    param(
        [string]$Name,
        [string]$ScriptPath,
        [string]$ExtraArgs,
        $Triggers,
        [string]$Description
    )

    $arg = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`" -ConfigPath `"$ConfigPath`" $ExtraArgs"
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg.Trim()
    Register-ScheduledTask `
        -TaskName $Name `
        -Action $action `
        -Trigger $Triggers `
        -Settings $settings `
        -Principal $principal `
        -Description $Description `
        -Force | Out-Null
}

Get-ScheduledTask -ErrorAction SilentlyContinue |
    Where-Object {
        $_.TaskName -like "SterenDataMonitor_*" -or
        $_.TaskName -eq "NetworkUsageMonitor" -or
        $_.TaskName -like "${TaskNamePrefix}_*"
    } |
    ForEach-Object {
        Unregister-ScheduledTask -TaskName $_.TaskName -Confirm:$false
        Write-Host "Tarea previa eliminada: $($_.TaskName)"
    }

if ($config.runOnStartup -ne $false) {
    $startupTrigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
    $startupTrigger.Delay = "PT{0}M" -f $startupDelayMinutes
    Register-PlanMeterActionTask `
        -Name "${TaskNamePrefix}_Startup" `
        -ScriptPath $measureScript `
        -ExtraArgs "-Reason Startup" `
        -Triggers $startupTrigger `
        -Description "PlanMeter: registra consumo movil al iniciar sesion."
    Write-Host "Instalada: ${TaskNamePrefix}_Startup (+${startupDelayMinutes} min)"
}

$startAt = (Get-Date).AddMinutes(1)
$intervalTrigger = New-ScheduledTaskTrigger -Once -At $startAt `
    -RepetitionInterval (New-TimeSpan -Hours $intervalHours) `
    -RepetitionDuration (New-TimeSpan -Days 3650)

Register-PlanMeterActionTask `
    -Name "${TaskNamePrefix}_Every${intervalHours}h" `
    -ScriptPath $measureScript `
    -ExtraArgs "-Reason Interval" `
    -Triggers $intervalTrigger `
    -Description "PlanMeter: medicion cada ${intervalHours} horas."

Write-Host "Instalada: ${TaskNamePrefix}_Every${intervalHours}h"

# Reporte semanal
$weeklyEnabled = $true
if ($config.weeklyReport -and $config.weeklyReport.enabled -eq $false) { $weeklyEnabled = $false }
if ($weeklyEnabled -and (Test-Path -LiteralPath $weeklyScript)) {
    $dayName = "Sunday"
    $timeText = "09:00"
    if ($config.weeklyReport.dayOfWeek) { $dayName = [string]$config.weeklyReport.dayOfWeek }
    if ($config.weeklyReport.time) { $timeText = [string]$config.weeklyReport.time }

    $parts = $timeText.Split(":")
    $hour = [int]$parts[0]
    $minute = if ($parts.Count -gt 1) { [int]$parts[1] } else { 0 }
    $at = Get-Date -Hour $hour -Minute $minute -Second 0

    $dayMap = @{
        Sunday    = "Sunday"
        Monday    = "Monday"
        Tuesday   = "Tuesday"
        Wednesday = "Wednesday"
        Thursday  = "Thursday"
        Friday    = "Friday"
        Saturday  = "Saturday"
        Domingo   = "Sunday"
        Lunes     = "Monday"
        Martes    = "Tuesday"
        Miercoles = "Wednesday"
        Jueves    = "Thursday"
        Viernes   = "Friday"
        Sabado    = "Saturday"
    }
    if ($dayMap.ContainsKey($dayName)) { $dayName = $dayMap[$dayName] }

    $weeklyTrigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek $dayName -At $at
    Register-PlanMeterActionTask `
        -Name "${TaskNamePrefix}_WeeklyReport" `
        -ScriptPath $weeklyScript `
        -ExtraArgs "-LastDays 7" `
        -Triggers $weeklyTrigger `
        -Description "PlanMeter: reporte semanal Markdown/CSV."
    Write-Host "Instalada: ${TaskNamePrefix}_WeeklyReport ($dayName $timeText)"
}

Write-Host ""
Write-Host "Primera medicion (baseline)..."
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $measureScript -ConfigPath $ConfigPath -Reason Startup
Write-Host ""
Write-Host "Logs: $([Environment]::ExpandEnvironmentVariables($config.logDirectory))"
Write-Host "Analizar:  powershell -File `"$(Join-Path $root 'Analyze.ps1')`""
Write-Host "Semanal:   powershell -File `"$(Join-Path $root 'Weekly-Report.ps1')`""
