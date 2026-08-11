#Requires -Version 5.1
<#
.SYNOPSIS
  Resume historial movil, desglose laboral/fin de semana y simula planes candidatos.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [int]$LastDays = 0
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir "lib\Common.ps1")
. (Join-Path $scriptDir "lib\Reporting.ps1")

$root = Get-PlanMeterRoot -CallerRoot $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path (Join-Path $root "lib\Common.ps1"))) {
    $root = $scriptDir
}
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root

$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$logDir = Expand-EnvPath $config.logDirectory
$mobilePath = Join-Path $logDir "mobile.csv"
$multiplier = [double]$config.planRecommendationMultiplier
if ($multiplier -le 0) { $multiplier = 1.4 }

$plans = @()
if ($config.candidatePlansGb) { $plans = @($config.candidatePlansGb | ForEach-Object { [double]$_ }) }

$rows = Get-MobileDailyRows -LogDirectory $logDir -LastDays $LastDays
if ((Get-RowCount $rows) -lt 1) {
    Write-Host "Aun no hay mobile_daily.csv en $logDir"
    Write-Host "Instala el monitor: .\Install.ps1 (como Administrador)"
    exit 1
}

$summary = Get-UsageSummary -Rows $rows
$recommended = [math]::Ceiling($summary.MonthEstimateGB * $multiplier)
$simulation = Get-PlanSimulation -Rows $rows -CandidatePlansGb $plans -Multiplier $multiplier
$simulation = @($simulation)

Write-Host ""
Write-Host "=== PlanMeter - consumo de datos moviles ==="
Write-Host ("Dias observados      : {0}" -f $summary.Days)
Write-Host ("Desde / Hasta        : {0} -> {1}" -f $summary.From, $summary.To)
Write-Host ("Total acumulado      : {0:N2} GB" -f $summary.TotalGB)
Write-Host ("Promedio diario      : {0:N3} GB/dia" -f $summary.AvgDailyGB)
Write-Host ("Pico diario          : {0:N3} GB/dia" -f $summary.PeakDailyGB)
Write-Host ("Estimado mensual     : {0:N1} GB/mes" -f $summary.MonthEstimateGB)
Write-Host ("Plan sugerido (x{0}) : {1} GB/mes" -f $multiplier, $recommended)

Write-Host ""
Write-Host "--- Laboral vs fin de semana ---"
Write-Host ("Dias laborales       : {0} | avg {1:N3} GB | pico {2:N3} GB" -f `
    $summary.WeekdayDays, $summary.AvgWeekdayGB, $summary.PeakWeekdayGB)
Write-Host ("Fin de semana        : {0} | avg {1:N3} GB | pico {2:N3} GB" -f `
    $summary.WeekendDays, $summary.AvgWeekendGB, $summary.PeakWeekendGB)

if ($summary.AvgWeekendGB -gt 0 -and $summary.AvgWeekdayGB -gt 0) {
    $ratio = $summary.AvgWeekendGB / $summary.AvgWeekdayGB
    Write-Host ("Ratio weekend/weekday: {0:N2}x" -f $ratio)
}

Write-Host ""
Write-Host "--- Simulador de planes ---"
$simulation | Format-Table PlanGB, DailyBudgetGB, DaysOverBudget, PctDaysOver, Verdict -AutoSize

$best = @($simulation | Where-Object Verdict -eq "holgado" | Sort-Object PlanGB | Select-Object -First 1)
if (-not $best) {
    $best = @($simulation | Where-Object Verdict -eq "ajustado" | Sort-Object PlanGB | Select-Object -First 1)
}
if ($best) {
    Write-Host ("Mejor candidato segun historial: {0} GB/mes ({1})" -f $best[0].PlanGB, $best[0].Verdict)
}

Write-Host ""
Write-Host "Ultimos 14 dias:"
$rows | Select-Object -Last 14 | ForEach-Object {
    [pscustomobject]@{
        Date     = $_.DateText
        DayKind  = $_.DayKind
        TotalGB  = [math]::Round($_.TotalGB, 3)
        Samples  = $_.Samples
        LastSsid = $_.LastSsid
    }
} | Format-Table -AutoSize

if (-not (Test-Path -LiteralPath $mobilePath)) {
    $legacyMobile = Join-Path $logDir "steren_mobile.csv"
    if (Test-Path -LiteralPath $legacyMobile) { $mobilePath = $legacyMobile }
}
if (Test-Path -LiteralPath $mobilePath) {
    Write-Host "Ultimas 8 mediciones:"
    Import-Csv -LiteralPath $mobilePath | Select-Object -Last 8 | Format-Table -AutoSize
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$reportPath = Join-Path $logDir ("analysis_{0}.csv" -f $stamp)
$simPath = Join-Path $logDir ("plan_simulation_{0}.csv" -f $stamp)
$rows | ForEach-Object {
    [pscustomobject]@{
        Date = $_.DateText; DayKind = $_.DayKind; TotalGB = $_.TotalGB; Samples = $_.Samples; LastSsid = $_.LastSsid
    }
} | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding UTF8
$simulation | Export-Csv -LiteralPath $simPath -NoTypeInformation -Encoding UTF8

Write-Host "Reporte diario : $reportPath"
Write-Host "Simulacion     : $simPath"

if ($summary.Days -lt 14) {
    Write-Host "Nota: con menos de 14 dias el estimado es preliminar. Ideal: 30 dias."
}
