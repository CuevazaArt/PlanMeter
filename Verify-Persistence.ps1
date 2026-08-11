#Requires -Version 5.1
<#
.SYNOPSIS
  Verifica persistencia post-reinicio y muestra el modelo del reporte.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir "lib\Common.ps1")
. (Join-Path $scriptDir "lib\Reporting.ps1")

$root = $scriptDir
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root
$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$logDir = Expand-EnvPath $config.logDirectory

$boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$uptime = (Get-Date) - $boot

Write-Host ""
Write-Host "=== PlanMeter - verificacion de persistencia ==="
Write-Host ("Ahora                 : {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"))
Write-Host ("Ultimo boot           : {0}" -f $boot.ToString("yyyy-MM-dd HH:mm:ss"))
Write-Host ("Uptime                : {0:N1} minutos" -f $uptime.TotalMinutes)
Write-Host ""

Write-Host "-- Tareas programadas --"
$tasks = @(Get-ScheduledTask | Where-Object { $_.TaskName -like 'PlanMeter*' })
if (-not $tasks.Count) {
    Write-Host "NO hay tareas PlanMeter. Corre .\Install.ps1 como Administrador."
} else {
    $tasks | ForEach-Object {
        $i = $_ | Get-ScheduledTaskInfo
        [pscustomobject]@{
            Task       = $_.TaskName
            Enabled    = $_.Settings.Enabled
            State      = $_.State
            LastRun    = $i.LastRunTime
            NextRun    = $i.NextRunTime
            LastResult = $i.LastTaskResult
        }
    } | Format-Table -AutoSize
}

$startup = $tasks | Where-Object TaskName -like '*Startup' | Select-Object -First 1
$interval = $tasks | Where-Object TaskName -like '*Every*' | Select-Object -First 1
$weekly = $tasks | Where-Object TaskName -like '*Weekly*' | Select-Object -First 1

Write-Host "-- Checklist persistencia --"
$checks = @()
$checks += [pscustomobject]@{ Check = "Tarea Startup existe"; Ok = [bool]$startup }
$checks += [pscustomobject]@{ Check = "Tarea Interval existe"; Ok = [bool]$interval }
$checks += [pscustomobject]@{ Check = "Tarea WeeklyReport existe"; Ok = [bool]$weekly }

$startupInfo = $null
if ($startup) { $startupInfo = $startup | Get-ScheduledTaskInfo }
$intervalInfo = $null
if ($interval) { $intervalInfo = $interval | Get-ScheduledTaskInfo }

# Startup se considera ok si corrio despues del boot (con margen del delay)
$startupRan = $false
if ($startupInfo -and $startupInfo.LastRunTime -and $startupInfo.LastRunTime -gt ([datetime]"2000-01-01")) {
    $startupRan = $startupInfo.LastRunTime -ge $boot.AddMinutes(-1)
}
$checks += [pscustomobject]@{ Check = "Startup corrio tras este boot"; Ok = $startupRan }

$hasPostBootLog = $false
$runsPath = Join-Path $logDir "runs.log"
if (Test-Path -LiteralPath $runsPath) {
    $post = @(Get-Content -LiteralPath $runsPath | Where-Object {
        if ($_ -match '^\[(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})\]') {
            try {
                $ts = [datetime]::ParseExact($Matches[1], "yyyy-MM-dd HH:mm:ss", $null)
                return $ts -ge $boot
            } catch { return $false }
        }
        return $false
    })
    $hasPostBootLog = $post.Count -gt 0
    Write-Host ""
    Write-Host "-- Lineas de runs.log posteriores al boot --"
    if ($post.Count) { $post | Select-Object -Last 10 | ForEach-Object { Write-Host $_ } }
    else { Write-Host "(ninguna todavia; si acabas de entrar, espera el delay de Startup ~2 min)" }
}
$checks += [pscustomobject]@{ Check = "Hay log post-boot en runs.log"; Ok = $hasPostBootLog }

Write-Host ""
$checks | Format-Table -AutoSize

Write-Host "-- Modelo del reporte (Analyze) --"
$rows = Get-MobileDailyRows -LogDirectory $logDir
if ((Get-RowCount $rows) -lt 1) {
    Write-Host "Sin mobile_daily.csv todavia."
} else {
    & (Join-Path $root "Analyze.ps1") -ConfigPath $ConfigPath
}

Write-Host ""
Write-Host "-- Ultimo reporte semanal (si existe) --"
$weeklyFiles = @(Get-ChildItem -LiteralPath $logDir -Filter "weekly_report_*.md" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
if ($weeklyFiles.Count) {
    Write-Host ("Archivo: {0}" -f $weeklyFiles[0].FullName)
    Get-Content -LiteralPath $weeklyFiles[0].FullName -TotalCount 40
} else {
    Write-Host "Aun no hay weekly_report_*.md. Genera uno con: .\Weekly-Report.ps1"
}

Write-Host ""
Write-Host "Sugerencia: si WeeklyReport falta, ejecuta .\Install.ps1 como Administrador."
