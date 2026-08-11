#Requires -Version 5.1
<#
.SYNOPSIS
  Genera un reporte semanal Markdown con resumen, laboral/finde y simulador de planes.
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [int]$LastDays = 7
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
if (-not (Test-Path -LiteralPath $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
}

$multiplier = [double]$config.planRecommendationMultiplier
if ($multiplier -le 0) { $multiplier = 1.4 }
$plans = @()
if ($config.candidatePlansGb) { $plans = @($config.candidatePlansGb | ForEach-Object { [double]$_ }) }

$rows = Get-MobileDailyRows -LogDirectory $logDir -LastDays $LastDays
$allRows = Get-MobileDailyRows -LogDirectory $logDir
$summary = Get-UsageSummary -Rows $rows
$allSummary = Get-UsageSummary -Rows $allRows
$simulation = @()
if ((Get-RowCount $rows) -gt 0) {
    $rawSim = Get-PlanSimulation -Rows $rows -CandidatePlansGb $plans -Multiplier $multiplier
    # Aplanar si PowerShell anido el array de planes
    if ($rawSim -is [System.Array] -and $rawSim.Length -eq 1 -and $rawSim[0] -is [System.Array]) {
        $simulation = @($rawSim[0])
    } else {
        $simulation = @($rawSim)
    }
}

$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$weekLabel = if ($summary) { "{0}_a_{1}" -f $summary.From, $summary.To } else { $stamp }
$mdPath = Join-Path $logDir ("weekly_report_{0}.md" -f $weekLabel)
$csvPath = Join-Path $logDir ("weekly_report_{0}.csv" -f $weekLabel)

$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("# PlanMeter - reporte semanal")
[void]$sb.AppendLine("")
[void]$sb.AppendLine(("Generado: {0}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss")))
[void]$sb.AppendLine("")

if (-not $summary) {
    [void]$sb.AppendLine("Sin datos suficientes en los ultimos $LastDays dias.")
} else {
    $recommended = [math]::Ceiling($summary.MonthEstimateGB * $multiplier)
    [void]$sb.AppendLine("## Resumen ($($summary.From) -> $($summary.To))")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("| Metrica | Valor |")
    [void]$sb.AppendLine("|---|---|")
    [void]$sb.AppendLine(("| Dias | {0} |" -f $summary.Days))
    [void]$sb.AppendLine(("| Total | {0:N2} GB |" -f $summary.TotalGB))
    [void]$sb.AppendLine(("| Promedio diario | {0:N3} GB |" -f $summary.AvgDailyGB))
    [void]$sb.AppendLine(("| Pico diario | {0:N3} GB |" -f $summary.PeakDailyGB))
    [void]$sb.AppendLine(("| Estimado mensual | {0:N1} GB |" -f $summary.MonthEstimateGB))
    [void]$sb.AppendLine(("| Plan sugerido (x{0}) | {1} GB |" -f $multiplier, $recommended))
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## Laboral vs fin de semana")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("| Tipo | Dias | Promedio | Pico |")
    [void]$sb.AppendLine("|---|---:|---:|---:|")
    [void]$sb.AppendLine(("| Laboral | {0} | {1:N3} GB | {2:N3} GB |" -f $summary.WeekdayDays, $summary.AvgWeekdayGB, $summary.PeakWeekdayGB))
    [void]$sb.AppendLine(("| Fin de semana | {0} | {1:N3} GB | {2:N3} GB |" -f $summary.WeekendDays, $summary.AvgWeekendGB, $summary.PeakWeekendGB))
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## Detalle diario")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("| Fecha | Tipo | GB | SSID |")
    [void]$sb.AppendLine("|---|---|---:|---|")
    foreach ($r in $rows) {
        [void]$sb.AppendLine(("| {0} | {1} | {2:N3} | {3} |" -f $r.DateText, $r.DayKind, $r.TotalGB, $r.LastSsid))
    }
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## Simulador de planes")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("| Plan GB | Presupuesto/dia | Dias sobre cupo | % | Veredicto |")
    [void]$sb.AppendLine("|---:|---:|---:|---:|---|")
    foreach ($s in $simulation) {
        [void]$sb.AppendLine(("| {0} | {1:N3} | {2} | {3} | {4} |" -f $s.PlanGB, $s.DailyBudgetGB, $s.DaysOverBudget, $s.PctDaysOver, $s.Verdict))
    }

    $best = @($simulation | Where-Object Verdict -eq "holgado" | Sort-Object PlanGB | Select-Object -First 1)
    if (-not $best) { $best = @($simulation | Where-Object Verdict -eq "ajustado" | Sort-Object PlanGB | Select-Object -First 1) }
    if ($best) {
        [void]$sb.AppendLine("")
        [void]$sb.AppendLine(("**Mejor candidato:** {0} GB/mes ({1})" -f $best[0].PlanGB, $best[0].Verdict))
    }
}

if ($allSummary -and $allSummary.Days -gt $LastDays) {
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine("## Contexto historico completo")
    [void]$sb.AppendLine("")
    [void]$sb.AppendLine(("Dias totales observados: {0}. Promedio global: {1:N3} GB/dia. Estimado mensual global: {2:N1} GB." -f `
        $allSummary.Days, $allSummary.AvgDailyGB, $allSummary.MonthEstimateGB))
}

$sb.ToString() | Set-Content -LiteralPath $mdPath -Encoding UTF8

if ($rows.Count) {
    $rows | ForEach-Object {
        [pscustomobject]@{ Date = $_.DateText; DayKind = $_.DayKind; TotalGB = $_.TotalGB; LastSsid = $_.LastSsid }
    } | Export-Csv -LiteralPath $csvPath -NoTypeInformation -Encoding UTF8
}

$line = "[{0}] weekly_report md={1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $mdPath
Add-Content -LiteralPath (Join-Path $logDir "runs.log") -Value $line -Encoding UTF8
Write-Output $line
Write-Output "Markdown: $mdPath"
if (Test-Path -LiteralPath $csvPath) { Write-Output "CSV: $csvPath" }
