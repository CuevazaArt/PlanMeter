#Requires -Version 5.1
<#
.SYNOPSIS
  Resume el historial de datos moviles y sugiere un plan mensual.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [int]$LastDays = 0
)

$ErrorActionPreference = "Stop"

. (Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "lib\Common.ps1")
$root = Get-PlanMeterRoot -CallerRoot $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path (Join-Path $root "lib\Common.ps1"))) {
    $root = Split-Path -Parent $MyInvocation.MyCommand.Path
}
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root

$config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
$logDir = Expand-EnvPath $config.logDirectory
$mobileDailyPath = Join-Path $logDir "mobile_daily.csv"
$mobilePath = Join-Path $logDir "mobile.csv"
$multiplier = [double]$config.planRecommendationMultiplier
if ($multiplier -le 0) { $multiplier = 1.4 }

# Compat con logs de la version anterior
if (-not (Test-Path -LiteralPath $mobileDailyPath)) {
    $legacy = Join-Path $logDir "steren_daily.csv"
    if (Test-Path -LiteralPath $legacy) { $mobileDailyPath = $legacy }
}

if (-not (Test-Path -LiteralPath $mobileDailyPath)) {
    Write-Host "Aun no hay mobile_daily.csv en $logDir"
    Write-Host "Instala el monitor: .\Install.ps1 (como Administrador)"
    exit 1
}

$rows = Import-Csv -LiteralPath $mobileDailyPath | ForEach-Object {
    [pscustomobject]@{
        Date     = [datetime]::ParseExact($_.Date, "yyyy-MM-dd", $null)
        TotalGB  = [double]$_.TotalGB
        Samples  = [int]$_.Samples
        LastSsid = $_.LastSsid
    }
}

if ($LastDays -gt 0) {
    $cutoff = (Get-Date).Date.AddDays(-$LastDays)
    $rows = $rows | Where-Object { $_.Date -ge $cutoff }
}

if (-not $rows) {
    Write-Host "No hay filas en el rango solicitado."
    exit 1
}

$byDay = @(
    $rows | Sort-Object Date | ForEach-Object {
        [pscustomobject]@{
            Date     = $_.Date.ToString("yyyy-MM-dd")
            TotalGB  = [math]::Round($_.TotalGB, 3)
            Samples  = $_.Samples
            LastSsid = $_.LastSsid
        }
    }
)

$days = @($byDay).Count
$avg = ($byDay | Measure-Object TotalGB -Average).Average
$peak = ($byDay | Measure-Object TotalGB -Maximum).Maximum
$sum = ($byDay | Measure-Object TotalGB -Sum).Sum
$monthEstimate = $avg * 30
$recommended = [math]::Ceiling($monthEstimate * $multiplier)

Write-Host ""
Write-Host "=== PlanMeter - consumo de datos moviles ==="
Write-Host ("Dias observados      : {0}" -f $days)
Write-Host ("Desde / Hasta        : {0} -> {1}" -f $byDay[0].Date, $byDay[-1].Date)
Write-Host ("Total acumulado      : {0:N2} GB" -f $sum)
Write-Host ("Promedio diario      : {0:N3} GB/dia" -f $avg)
Write-Host ("Pico diario          : {0:N3} GB/dia" -f $peak)
Write-Host ("Estimado mensual     : {0:N1} GB/mes" -f $monthEstimate)
Write-Host ("Plan sugerido (x{0}) : {1} GB/mes" -f $multiplier, $recommended)
Write-Host ""
Write-Host "Ultimos 14 dias:"
$byDay | Select-Object -Last 14 | Format-Table -AutoSize

if (-not (Test-Path -LiteralPath $mobilePath)) {
    $legacyMobile = Join-Path $logDir "steren_mobile.csv"
    if (Test-Path -LiteralPath $legacyMobile) { $mobilePath = $legacyMobile }
}

if (Test-Path -LiteralPath $mobilePath) {
    Write-Host "Ultimas 8 mediciones:"
    Import-Csv -LiteralPath $mobilePath | Select-Object -Last 8 | Format-Table -AutoSize
}

$reportPath = Join-Path $logDir ("analysis_{0}.csv" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
$byDay | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding UTF8
Write-Host "Reporte: $reportPath"

if ($days -lt 14) {
    Write-Host "Nota: con menos de 14 dias el estimado es preliminar. Ideal: 30 dias."
}
