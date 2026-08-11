#Requires -Version 5.1
# Shared helpers for PlanMeter scripts.

function Get-PlanMeterRoot {
    param([string]$CallerRoot)

    if (-not [string]::IsNullOrWhiteSpace($CallerRoot)) {
        return $CallerRoot
    }

    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        # When dotted from lib\, go one level up.
        $leaf = Split-Path -Leaf $PSScriptRoot
        if ($leaf -eq "lib") {
            return (Split-Path -Parent $PSScriptRoot)
        }
        return $PSScriptRoot
    }

    return (Get-Location).Path
}

function Resolve-PlanMeterConfigPath {
    param(
        [string]$ConfigPath,
        [string]$Root
    )

    if (-not [string]::IsNullOrWhiteSpace($ConfigPath)) {
        return $ConfigPath
    }

    $candidate = Join-Path $Root "config.json"
    if (Test-Path -LiteralPath $candidate) {
        return $candidate
    }

    $example = Join-Path $Root "config.example.json"
    if (Test-Path -LiteralPath $example) {
        Copy-Item -LiteralPath $example -Destination $candidate
        Write-Host "Se creo config.json desde config.example.json. Ajusta mobileSsids si hace falta."
        return $candidate
    }

    throw "No se encontro config.json ni config.example.json en $Root"
}

function Expand-EnvPath([string]$PathValue) {
    [Environment]::ExpandEnvironmentVariables($PathValue)
}

function Assert-Administrator {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator
    )
    if (-not $isAdmin) {
        throw "Ejecuta PowerShell como Administrador."
    }
}
