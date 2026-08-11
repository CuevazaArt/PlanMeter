#Requires -Version 5.1
<#
.SYNOPSIS
  PlanMeter - muestra el consumo de red y registra el uso de datos moviles (MiFi/SSID).
#>
[CmdletBinding()]
param(
    [string]$ConfigPath,
    [ValidateSet("Startup", "Interval", "Manual")]
    [string]$Reason = "Manual"
)

$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $scriptDir "lib\Common.ps1")
. (Join-Path $scriptDir "lib\Reporting.ps1")
. (Join-Path $scriptDir "lib\Alerts.ps1")

$root = Get-PlanMeterRoot -CallerRoot $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path (Join-Path $root "lib\Common.ps1"))) {
    $root = $scriptDir
}
$ConfigPath = Resolve-PlanMeterConfigPath -ConfigPath $ConfigPath -Root $root

function Get-Config([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) {
        throw "No se encontro config en: $Path"
    }
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-CurrentSsid {
    try {
        $output = netsh wlan show interfaces 2>$null
        if (-not $output) { return "" }
        foreach ($line in $output) {
            if ($line -match '^\s*SSID\s*:\s*(.+)\s*$') {
                return $Matches[1].Trim()
            }
        }
    } catch {}
    return ""
}

function Test-IgnoredAdapter([string]$Name, [string[]]$IgnorePatterns) {
    foreach ($pattern in $IgnorePatterns) {
        if ($Name -like "*$pattern*") { return $true }
    }
    return $false
}

function Test-IsMobileSsid([string]$Ssid, [string]$PrimaryPattern, [string[]]$MobileSsids) {
    if ([string]::IsNullOrWhiteSpace($Ssid)) { return $false }
    if ($PrimaryPattern -and ($Ssid -like "*$PrimaryPattern*")) { return $true }
    foreach ($pattern in $MobileSsids) {
        if ($pattern -and ($Ssid -like "*$pattern*")) { return $true }
    }
    return $false
}

function Resolve-LinkKind {
    param(
        [string]$AdapterName,
        [string]$MediaType,
        [string]$Ssid,
        [string]$PrimaryPattern,
        [string[]]$MobileSsids
    )

    $isWifi = ($MediaType -match '802\.11') -or ($AdapterName -match '(?i)wi-?fi|wlan|wireless')
    $isEthernet = ($MediaType -match '802\.3') -or ($AdapterName -match '(?i)ethernet|lan')

    if ($isWifi) {
        if (Test-IsMobileSsid -Ssid $Ssid -PrimaryPattern $PrimaryPattern -MobileSsids $MobileSsids) {
            return "Mobile"
        }
        return "WiFi"
    }
    if ($isEthernet) { return "Ethernet" }
    return "Other"
}

function Ensure-Directory([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

function Read-JsonFile([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Write-JsonFile([string]$Path, $Object) {
    $Object | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $Path -Encoding UTF8
}

function Get-SafeDelta([Int64]$Current, [Int64]$Previous) {
    if ($Previous -lt 0) { return [Int64]0 }
    if ($Current -ge $Previous) { return ($Current - $Previous) }
    return $Current
}

function Get-MobileSsidList($Config) {
    if ($Config.mobileSsids) { return @($Config.mobileSsids) }
    if ($Config.mifiSsids) { return @($Config.mifiSsids) } # compat
    return @()
}

$config = Get-Config $ConfigPath
$logDir = Expand-EnvPath $config.logDirectory
Ensure-Directory $logDir

$timestamp = Get-Date
$ssid = Get-CurrentSsid
$ignore = @($config.ignoreAdapters)
$mobileSsids = Get-MobileSsidList $config
$primaryPattern = if ($config.primaryMobileSsidPattern) { [string]$config.primaryMobileSsidPattern } else { "" }
$onMobile = Test-IsMobileSsid -Ssid $ssid -PrimaryPattern $primaryPattern -MobileSsids $mobileSsids

$statePath = Join-Path $logDir "state.json"
$samplesPath = Join-Path $logDir "samples.csv"
$dailyPath = Join-Path $logDir "daily_totals.csv"
$mobilePath = Join-Path $logDir "mobile.csv"
$mobileDailyPath = Join-Path $logDir "mobile_daily.csv"

$prevState = Read-JsonFile $statePath
$prevAdapters = @{}
if ($prevState -and $prevState.adapters) {
    foreach ($prop in $prevState.adapters.PSObject.Properties) {
        $prevAdapters[$prop.Name] = $prop.Value
    }
}

$bootTime = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
$sessionMobileGbPrev = 0.0
if ($prevState -and $null -ne $prevState.sessionMobileGb) {
    $prevBoot = $null
    if ($prevState.lastBoot) {
        try { $prevBoot = [datetime]$prevState.lastBoot } catch { $prevBoot = $null }
    }
    if ($prevBoot -and ($prevBoot -eq $bootTime)) {
        $sessionMobileGbPrev = [double]$prevState.sessionMobileGb
    }
} elseif ($prevState -and $null -ne $prevState.sessionSterenGb) {
    # Migracion suave desde version anterior
    $sessionMobileGbPrev = [double]$prevState.sessionSterenGb
}

$adapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
    $_.Status -eq "Up" -and
    -not (Test-IgnoredAdapter $_.Name $ignore) -and
    -not (Test-IgnoredAdapter $_.InterfaceDescription $ignore)
}

$statsByName = @{}
foreach ($s in (Get-NetAdapterStatistics -ErrorAction SilentlyContinue)) {
    $statsByName[$s.Name] = $s
}

$sampleRows = @()
$newStateAdapters = @{}
$totalDeltaRx = [Int64]0
$totalDeltaTx = [Int64]0

foreach ($adapter in $adapters) {
    $stat = $statsByName[$adapter.Name]
    if (-not $stat) { continue }

    $rx = [Int64]$stat.ReceivedBytes
    $tx = [Int64]$stat.SentBytes
    $prev = $prevAdapters[$adapter.Name]
    $prevRx = if ($prev) { [Int64]$prev.rx } else { -1 }
    $prevTx = if ($prev) { [Int64]$prev.tx } else { -1 }
    $firstSample = ($prevRx -lt 0)

    $deltaRx = if ($firstSample) { [Int64]0 } else { Get-SafeDelta $rx $prevRx }
    $deltaTx = if ($firstSample) { [Int64]0 } else { Get-SafeDelta $tx $prevTx }
    $deltaTotal = $deltaRx + $deltaTx

    $linkKind = Resolve-LinkKind -AdapterName $adapter.Name -MediaType ([string]$adapter.MediaType) `
        -Ssid $ssid -PrimaryPattern $primaryPattern -MobileSsids $mobileSsids

    $sampleRows += [pscustomobject]@{
        Timestamp       = $timestamp.ToString("yyyy-MM-dd HH:mm:ss")
        Date            = $timestamp.ToString("yyyy-MM-dd")
        Time            = $timestamp.ToString("HH:mm:ss")
        Reason          = $Reason
        Adapter         = $adapter.Name
        Description     = $adapter.InterfaceDescription
        LinkKind        = $linkKind
        Ssid            = $(if ($linkKind -in @("WiFi", "Mobile")) { $ssid } else { "" })
        Status          = $adapter.Status
        DeltaReceivedMB = [math]::Round($deltaRx / 1MB, 3)
        DeltaSentMB     = [math]::Round($deltaTx / 1MB, 3)
        DeltaTotalMB    = [math]::Round($deltaTotal / 1MB, 3)
        DeltaTotalGB    = [math]::Round($deltaTotal / 1GB, 6)
        CumulReceivedGB = [math]::Round($rx / 1GB, 6)
        CumulSentGB     = [math]::Round($tx / 1GB, 6)
        FirstSample     = $firstSample
        CounterReset    = (-not $firstSample -and ($rx -lt $prevRx -or $tx -lt $prevTx))
    }

    $totalDeltaRx += $deltaRx
    $totalDeltaTx += $deltaTx
    $newStateAdapters[$adapter.Name] = @{
        rx          = $rx
        tx          = $tx
        description = $adapter.InterfaceDescription
        linkKind    = $linkKind
        ssid        = $ssid
        updatedAt   = $timestamp.ToString("o")
    }
}

if ($sampleRows.Count -gt 0) {
    $sampleRows | Export-Csv -LiteralPath $samplesPath -Append -NoTypeInformation -Encoding UTF8
}

$day = $timestamp.ToString("yyyy-MM-dd")
$dailyMap = @{}
if (Test-Path -LiteralPath $dailyPath) {
    Import-Csv -LiteralPath $dailyPath | ForEach-Object {
        $dailyMap[("{0}|{1}" -f $_.Date, $_.LinkKind)] = $_
    }
}

$deltasByKind = @{}
foreach ($row in $sampleRows) {
    if ($row.FirstSample) { continue }
    if (-not $deltasByKind.ContainsKey($row.LinkKind)) {
        $deltasByKind[$row.LinkKind] = [Int64]0
    }
    $deltasByKind[$row.LinkKind] += [Int64]([double]$row.DeltaTotalGB * 1GB)
}

foreach ($kind in $deltasByKind.Keys) {
    $key = "{0}|{1}" -f $day, $kind
    $addGb = [math]::Round($deltasByKind[$kind] / 1GB, 6)
    if ($dailyMap.ContainsKey($key)) {
        $dailyMap[$key].TotalGB = [math]::Round(([double]$dailyMap[$key].TotalGB) + $addGb, 6)
        $dailyMap[$key].Samples = ([int]$dailyMap[$key].Samples) + 1
        $dailyMap[$key].LastUpdated = $timestamp.ToString("yyyy-MM-dd HH:mm:ss")
    } else {
        $dailyMap[$key] = [pscustomobject]@{
            Date        = $day
            LinkKind    = $kind
            TotalGB     = $addGb
            Samples     = 1
            LastUpdated = $timestamp.ToString("yyyy-MM-dd HH:mm:ss")
        }
    }
}

if ($dailyMap.Count -gt 0) {
    $dailyMap.Values | Sort-Object Date, LinkKind |
        Export-Csv -LiteralPath $dailyPath -NoTypeInformation -Encoding UTF8
}

# --- Mobile ledger ---
$mobileDeltaGb = 0.0
foreach ($row in $sampleRows) {
    if ($row.FirstSample) { continue }
    if ($row.LinkKind -eq "Mobile") {
        $mobileDeltaGb += [double]$row.DeltaTotalGB
    }
}
$sessionMobileGb = [math]::Round($sessionMobileGbPrev + $mobileDeltaGb, 6)

$mobileDailyMap = @{}
if (Test-Path -LiteralPath $mobileDailyPath) {
    Import-Csv -LiteralPath $mobileDailyPath | ForEach-Object { $mobileDailyMap[$_.Date] = $_ }
}

if ($onMobile -or $mobileDeltaGb -gt 0 -or $Reason -in @("Startup", "Interval")) {
    $prevDayGb = 0.0
    $prevSamples = 0
    if ($mobileDailyMap.ContainsKey($day)) {
        $prevDayGb = [double]$mobileDailyMap[$day].TotalGB
        $prevSamples = [int]$mobileDailyMap[$day].Samples
    }
    $mobileDailyMap[$day] = [pscustomobject]@{
        Date        = $day
        TotalGB     = [math]::Round($prevDayGb + $mobileDeltaGb, 6)
        Samples     = $prevSamples + 1
        LastSsid    = $ssid
        Connected   = $onMobile
        LastUpdated = $timestamp.ToString("yyyy-MM-dd HH:mm:ss")
    }
    $mobileDailyMap.Values | Sort-Object Date |
        Export-Csv -LiteralPath $mobileDailyPath -NoTypeInformation -Encoding UTF8
}

$mobileDayGb = 0.0
if ($mobileDailyMap.ContainsKey($day)) {
    $mobileDayGb = [double]$mobileDailyMap[$day].TotalGB
}

$recentDays = @()
if (Test-Path -LiteralPath $mobileDailyPath) {
    $recentDays = Import-Csv -LiteralPath $mobileDailyPath | ForEach-Object {
        [pscustomobject]@{ Date = $_.Date; TotalGB = [double]$_.TotalGB }
    }
}
$avg14 = 0.0
if ($recentDays.Count -gt 0) {
    $avg14 = ($recentDays | Sort-Object Date | Select-Object -Last 14 | Measure-Object TotalGB -Average).Average
}
$monthEstimate = [math]::Round($avg14 * 30, 2)

$mobileRow = [pscustomobject]@{
    Timestamp          = $timestamp.ToString("yyyy-MM-dd HH:mm:ss")
    Reason             = $Reason
    ConnectedToMobile  = $onMobile
    Ssid               = $ssid
    IntervalDeltaGB    = [math]::Round($mobileDeltaGb, 6)
    DayTotalGB         = [math]::Round($mobileDayGb, 6)
    SessionSinceBootGB = $sessionMobileGb
    AvgDailyLast14GB   = [math]::Round($avg14, 4)
    MonthEstimateGB    = $monthEstimate
    BootTime           = $bootTime.ToString("yyyy-MM-dd HH:mm:ss")
}

# Si existe un CSV legacy con otras columnas, archivarlo y empezar limpio.
if (Test-Path -LiteralPath $mobilePath) {
    $existingHeader = (Get-Content -LiteralPath $mobilePath -TotalCount 1)
    if ($existingHeader -and ($existingHeader -notmatch 'ConnectedToMobile')) {
        $archive = Join-Path $logDir ("mobile_legacy_{0}.csv" -f (Get-Date -Format "yyyyMMdd_HHmmss"))
        Move-Item -LiteralPath $mobilePath -Destination $archive -Force
        Write-Host "CSV legacy archivado: $archive"
    }
}

$mobileRow | Export-Csv -LiteralPath $mobilePath -Append -NoTypeInformation -Encoding UTF8

# Alertas de umbral (anti-spam: una por tipo y dia)
$prevAlerts = @{}
if ($prevState -and $prevState.alerts) {
    foreach ($prop in $prevState.alerts.PSObject.Properties) {
        $prevAlerts[$prop.Name] = [string]$prop.Value
    }
}
$alertResult = Invoke-PlanMeterAlerts `
    -Config $config `
    -LogDirectory $logDir `
    -DayTotalGb $mobileDayGb `
    -DayKey $day `
    -PrevAlertState $prevAlerts

Write-JsonFile -Path $statePath -Object ([pscustomobject]@{
    lastRun         = $timestamp.ToString("o")
    lastBoot        = $bootTime.ToString("o")
    lastReason      = $Reason
    ssid            = $ssid
    connectedMobile = $onMobile
    sessionMobileGb = $sessionMobileGb
    alerts          = [pscustomobject]$alertResult.state
    adapters        = [pscustomobject]$newStateAdapters
})

$runLog = Join-Path $logDir "runs.log"
$totalDeltaGb = [math]::Round(($totalDeltaRx + $totalDeltaTx) / 1GB, 6)
$weekGbText = if ($null -ne $alertResult.weekGb) { [math]::Round([double]$alertResult.weekGb, 4) } else { 0 }
$line = "[{0}] reason={1} mobile={2} ssid='{3}' mobile_delta_gb={4} day_gb={5} week_gb={6} session_gb={7} all_delta_gb={8}" -f `
    $timestamp.ToString("yyyy-MM-dd HH:mm:ss"), $Reason, $onMobile, $ssid, `
    ([math]::Round($mobileDeltaGb, 6)), ([math]::Round($mobileDayGb, 6)), $weekGbText, $sessionMobileGb, $totalDeltaGb

Add-Content -LiteralPath $runLog -Value $line -Encoding UTF8
Write-Output $line
Write-Output "Mobile log: $mobilePath"
Write-Output "Logs: $logDir"
