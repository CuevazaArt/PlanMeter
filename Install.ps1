#Requires -Version 5.1
<#
.SYNOPSIS
  Instala PlanMeter como tareas programadas de Windows:
  - Al iniciar sesion
  - Cada N horas (por defecto 2)
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [string]$TaskNamePrefix = "PlanMeter"
)

$ErrorActionPreference = "Stop"

. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "lib\Common.ps1")
$root = Get-PlanMeterRoot -CallerRoot $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path (Join-Path $root "lib\Common.ps1"))) {
    $root = Split-Path -Parent $MyInvocation.MyCommand.Path
}
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root
Assert-Administrator

$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$measureScript = Join-Path $root "Measure.ps1"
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
    -ExecutionTimeLimit (New-TimeSpan -Minutes 10)

$principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited

function Install-PlanMeterTask {
    param([string]$Name, [string]$Reason, $Triggers, [string]$Description)

    $arg = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$measureScript`" -ConfigPath `"$ConfigPath`" -Reason $Reason"
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg

    Register-ScheduledTask `
        -TaskName $Name `
        -Action $action `
        -Trigger $Triggers `
        -Settings $settings `
        -Principal $principal `
        -Description $Description `
        -Force | Out-Null
}

# Limpia nombres legacy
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
    Install-PlanMeterTask `
        -Name "${TaskNamePrefix}_Startup" `
        -Reason "Startup" `
        -Triggers $startupTrigger `
        -Description "PlanMeter: registra consumo de datos moviles al iniciar sesion."
    Write-Host "Instalada: ${TaskNamePrefix}_Startup (+${startupDelayMinutes} min)"
}

$startAt = (Get-Date).AddMinutes(1)
$intervalTrigger = New-ScheduledTaskTrigger -Once -At $startAt `
    -RepetitionInterval (New-TimeSpan -Hours $intervalHours) `
    -RepetitionDuration (New-TimeSpan -Days 3650)

Install-PlanMeterTask `
    -Name "${TaskNamePrefix}_Every${intervalHours}h" `
    -Reason "Interval" `
    -Triggers $intervalTrigger `
    -Description "PlanMeter: revisa y registra consumo cada ${intervalHours} horas."

Write-Host "Instalada: ${TaskNamePrefix}_Every${intervalHours}h"
Write-Host ""
Write-Host "Primera medicion (baseline)..."
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $measureScript -ConfigPath $ConfigPath -Reason Startup
Write-Host ""
Write-Host "Logs: $([Environment]::ExpandEnvironmentVariables($config.logDirectory))"
Write-Host "Analizar: powershell -File `"$(Join-Path $root 'Analyze.ps1')`""
