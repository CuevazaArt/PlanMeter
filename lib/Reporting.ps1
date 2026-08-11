#Requires -Version 5.1
# Helpers de analisis compartidos (Analyze / Weekly-Report / alertas).

function Expand-PlanMeterRows {
    param($InputObject)

    if ($null -eq $InputObject) {
        return , @()
    }

    # Desanida un nivel si vino de @(func) + return ,$array
    if ($InputObject -is [System.Array] -and $InputObject.Length -eq 1 -and $InputObject[0] -is [System.Array]) {
        return , @($InputObject[0])
    }

    if ($InputObject -is [System.Collections.IEnumerable] -and -not ($InputObject -is [string]) -and -not ($InputObject -is [System.Management.Automation.PSCustomObject])) {
        return , @($InputObject)
    }

    return , @($InputObject)
}

function Get-MobileDailyRows {
    param(
        [string]$LogDirectory,
        [int]$LastDays = 0
    )

    $mobileDailyPath = Join-Path $LogDirectory "mobile_daily.csv"
    if (-not (Test-Path -LiteralPath $mobileDailyPath)) {
        $legacy = Join-Path $LogDirectory "steren_daily.csv"
        if (Test-Path -LiteralPath $legacy) {
            $mobileDailyPath = $legacy
        } else {
            return , @()
        }
    }

    $rows = @(
        Import-Csv -LiteralPath $mobileDailyPath | ForEach-Object {
            $dt = [datetime]::ParseExact($_.Date, "yyyy-MM-dd", $null)
            [pscustomobject]@{
                Date     = $dt
                DateText = $_.Date
                TotalGB  = [double]$_.TotalGB
                Samples  = [int]$_.Samples
                LastSsid = $_.LastSsid
                DayKind  = $(if ($dt.DayOfWeek -in @([DayOfWeek]::Saturday, [DayOfWeek]::Sunday)) { "Weekend" } else { "Weekday" })
            }
        }
    )

    if ($LastDays -gt 0) {
        $cutoff = (Get-Date).Date.AddDays(-$LastDays)
        $rows = @($rows | Where-Object { $_.Date -ge $cutoff })
    }

    return , @($rows | Sort-Object Date)
}

function Get-UsageSummary {
    param($Rows)

    $Rows = Expand-PlanMeterRows $Rows
    # Expand returns via pipeline unary-comma; force local array
    if ($Rows -isnot [System.Array]) { $Rows = @($Rows) }
    elseif ($Rows.Length -eq 1 -and $Rows[0] -is [System.Array]) { $Rows = @($Rows[0]) }

    if ($Rows.Count -eq 0) {
        return $null
    }
    # Si un solo PSCustomObject, normalizar
    if ($Rows[0] -isnot [System.Management.Automation.PSObject] -and $Rows -is [System.Management.Automation.PSCustomObject]) {
        $Rows = @($Rows)
    }

    $avg = ($Rows | Measure-Object TotalGB -Average).Average
    $peak = ($Rows | Measure-Object TotalGB -Maximum).Maximum
    $sum = ($Rows | Measure-Object TotalGB -Sum).Sum
    $weekdays = @($Rows | Where-Object DayKind -eq "Weekday")
    $weekends = @($Rows | Where-Object DayKind -eq "Weekend")

    $avgWeekday = if ($weekdays.Count) { ($weekdays | Measure-Object TotalGB -Average).Average } else { 0 }
    $avgWeekend = if ($weekends.Count) { ($weekends | Measure-Object TotalGB -Average).Average } else { 0 }
    $peakWeekday = if ($weekdays.Count) { ($weekdays | Measure-Object TotalGB -Maximum).Maximum } else { 0 }
    $peakWeekend = if ($weekends.Count) { ($weekends | Measure-Object TotalGB -Maximum).Maximum } else { 0 }

    [pscustomobject]@{
        Days            = @($Rows).Count
        From            = @($Rows)[0].DateText
        To              = @($Rows)[-1].DateText
        TotalGB         = [math]::Round($sum, 3)
        AvgDailyGB      = [math]::Round($avg, 4)
        PeakDailyGB     = [math]::Round($peak, 4)
        WeekdayDays     = $weekdays.Count
        WeekendDays     = $weekends.Count
        AvgWeekdayGB    = [math]::Round($avgWeekday, 4)
        AvgWeekendGB    = [math]::Round($avgWeekend, 4)
        PeakWeekdayGB   = [math]::Round($peakWeekday, 4)
        PeakWeekendGB   = [math]::Round($peakWeekend, 4)
        MonthEstimateGB = [math]::Round($avg * 30, 2)
    }
}

function Get-PlanSimulation {
    param(
        $Rows,
        [double[]]$CandidatePlansGb,
        [double]$Multiplier = 1.4
    )

    $Rows = Expand-PlanMeterRows $Rows
    if ($Rows -isnot [System.Array]) { $Rows = @($Rows) }
    elseif ($Rows.Length -eq 1 -and $Rows[0] -is [System.Array]) { $Rows = @($Rows[0]) }

    if (@($Rows).Count -eq 0) {
        return , @()
    }
    if (-not $CandidatePlansGb -or @($CandidatePlansGb).Count -eq 0) {
        $CandidatePlansGb = @(15, 20, 30, 40, 50, 80, 100)
    }

    $avg = ($Rows | Measure-Object TotalGB -Average).Average
    $monthEstimate = $avg * 30
    $recommended = [math]::Ceiling($monthEstimate * $Multiplier)
    $out = New-Object System.Collections.Generic.List[object]

    foreach ($plan in ($CandidatePlansGb | Sort-Object)) {
        $dailyBudget = $plan / 30.0
        $overDays = @($Rows | Where-Object { $_.TotalGB -gt $dailyBudget }).Count
        $overPct = [math]::Round(100.0 * $overDays / @($Rows).Count, 1)
        $fitsAverage = $plan -ge $monthEstimate
        $fitsRecommended = $plan -ge $recommended
        $verdict = if ($fitsRecommended) { "holgado" } elseif ($fitsAverage) { "ajustado" } else { "corto" }

        $out.Add([pscustomobject]@{
            PlanGB          = [int]$plan
            DailyBudgetGB   = [math]::Round($dailyBudget, 3)
            DaysOverBudget  = $overDays
            PctDaysOver     = $overPct
            CoversAverage   = $fitsAverage
            CoversSuggested = $fitsRecommended
            Verdict         = $verdict
            SuggestedPlanGB = $recommended
            MonthEstimateGB = [math]::Round($monthEstimate, 2)
        }) | Out-Null
    }

    return , @($out.ToArray())
}

function Get-WeekToDateMobileGb {
    param(
        [string]$LogDirectory,
        [datetime]$AsOf = $(Get-Date)
    )

    $date = $AsOf.Date
    $offset = ([int]$date.DayOfWeek + 6) % 7
    $weekStart = $date.AddDays(-$offset)
    $rows = Expand-PlanMeterRows (Get-MobileDailyRows -LogDirectory $LogDirectory)
    if ($rows -isnot [System.Array]) { $rows = @($rows) }
    elseif ($rows.Length -eq 1 -and $rows[0] -is [System.Array]) { $rows = @($rows[0]) }

    $weekRows = @($rows | Where-Object { $_.Date -ge $weekStart -and $_.Date -le $date })
    if (-not $weekRows.Count) { return 0.0 }
    return [math]::Round(($weekRows | Measure-Object TotalGB -Sum).Sum, 6)
}

function Show-PlanMeterToast {
    param(
        [string]$Title,
        [string]$Message
    )

    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $notify = New-Object System.Windows.Forms.NotifyIcon
        $notify.Icon = [System.Drawing.SystemIcons]::Warning
        $notify.Visible = $true
        $notify.BalloonTipTitle = $Title
        $notify.BalloonTipText = $Message
        $notify.BalloonTipIcon = [System.Windows.Forms.ToolTipIcon]::Warning
        $notify.ShowBalloonTip(10000)
        Start-Sleep -Milliseconds 1200
        $notify.Visible = $false
        $notify.Dispose()
        return $true
    } catch {
        return $false
    }
}

function Get-RowCount($Rows) {
    if ($null -eq $Rows) { return 0 }
    if ($Rows -is [System.Array] -and $Rows.Length -eq 1 -and $Rows[0] -is [System.Array]) {
        return @($Rows[0]).Count
    }
    if ($Rows -is [System.Management.Automation.PSCustomObject]) {
        if ($Rows.PSObject.Properties.Name -contains "TotalGB") { return 1 }
        return 0
    }
    return @($Rows).Count
}
