#Requires -Version 5.1
# Evaluacion de umbrales diarios/semanales con anti-spam.

function Invoke-PlanMeterAlerts {
    param(
        [object]$Config,
        [string]$LogDirectory,
        [double]$DayTotalGb,
        [string]$DayKey,
        [hashtable]$PrevAlertState
    )

    if (-not $Config.alerts -or $Config.alerts.enabled -eq $false) {
        return @{ fired = @(); state = $PrevAlertState }
    }

    $dailyLimit = [double]$Config.alerts.dailyGb
    $weeklyLimit = [double]$Config.alerts.weeklyGb
    $showToast = ($Config.alerts.showToast -ne $false)
    $weekGb = Get-WeekToDateMobileGb -LogDirectory $LogDirectory

    if (-not $PrevAlertState) { $PrevAlertState = @{} }
    $fired = @()

    function Test-ShouldFire([string]$Key) {
        if (-not $PrevAlertState.ContainsKey($Key)) { return $true }
        return ([string]$PrevAlertState[$Key] -ne $DayKey)
    }

    if ($dailyLimit -gt 0 -and $DayTotalGb -ge $dailyLimit -and (Test-ShouldFire "daily")) {
        $msg = "Consumo movil del dia: {0:N2} GB (umbral {1:N2} GB)." -f $DayTotalGb, $dailyLimit
        $fired += [pscustomobject]@{ Kind = "daily"; Message = $msg; ValueGB = $DayTotalGb; LimitGB = $dailyLimit }
        $PrevAlertState["daily"] = $DayKey
    }

    if ($weeklyLimit -gt 0 -and $weekGb -ge $weeklyLimit -and (Test-ShouldFire "weekly")) {
        $msg = "Consumo movil de la semana: {0:N2} GB (umbral {1:N2} GB)." -f $weekGb, $weeklyLimit
        $fired += [pscustomobject]@{ Kind = "weekly"; Message = $msg; ValueGB = $weekGb; LimitGB = $weeklyLimit }
        $PrevAlertState["weekly"] = $DayKey
    }

    $alertsLog = Join-Path $LogDirectory "alerts.log"
    foreach ($a in $fired) {
        $line = "[{0}] kind={1} value_gb={2} limit_gb={3} msg={4}" -f `
            (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $a.Kind, $a.ValueGB, $a.LimitGB, $a.Message
        Add-Content -LiteralPath $alertsLog -Value $line -Encoding UTF8
        Write-Host ("ALERTA: " + $a.Message)
        if ($showToast) {
            [void](Show-PlanMeterToast -Title "PlanMeter" -Message $a.Message)
        }
    }

    return @{ fired = $fired; state = $PrevAlertState; weekGb = $weekGb }
}
