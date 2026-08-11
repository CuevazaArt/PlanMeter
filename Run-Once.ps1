#Requires -Version 5.1
# Medicion manual (sin depender de la tarea programada).
$root = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root)) {
    $root = Split-Path -Parent $MyInvocation.MyCommand.Path
}
& (Join-Path $root "Measure.ps1") -Reason Manual
