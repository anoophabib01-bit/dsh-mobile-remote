#!/usr/bin/env pwsh
# dsh-mobile-remote — diagnose whether dsh's /api still answers 403 over the
# tailnet. Useful when the mobile page loads but "no sessions" / directory
# picker fails with HTTP 403.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File .\scripts\verify-remote.ps1 -Url "https://jin.xxx.ts.net/"
param(
    [Parameter(Mandatory=$true)][string]$Url,
    [switch]$PrintHostHeader
)

$ErrorActionPreference = "Stop"

Write-Host "Probing $Url ..."
try {
    $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 15 -SkipHttpErrorCheck
} catch {
    Write-Host "  Could not reach $Url : $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host "  HTTP status: $($resp.StatusCode) $($resp.StatusDescription)" -ForegroundColor Cyan

$hostname = ([Uri]$Url).Host
$envFile = Join-Path ($env:DSH_HOME ?? (Join-Path $HOME ".dsh")) ".env"

Write-Host ""
Write-Host "Checks:"
$ok = $true

# 1. Is the tailnet host present in DSH_TAILNET_HOST / the env file?
if (Test-Path $envFile) {
    $line = Get-Content $envFile | Where-Object { $_ -match "^DSH_TAILNET_HOST=" }
    if ($line) {
        Write-Host "  [env]  $line" -ForegroundColor Green
    } else {
        Write-Host "  [env]  DSH_TAILNET_HOST missing from $envFile" -ForegroundColor Red
        $ok = $false
    }
} else {
    Write-Host "  [env]  no $envFile found" -ForegroundColor Yellow
}

# 2. Does the /api trust fence accept this host? dsh returns 403 on the api
#    routes when the Host header is not trusted. Probe a harmless GET.
Write-Host "  [api]  probing /api (Host: $hostname) ..."
try {
    $apiResp = Invoke-WebRequest -Uri "$Url/api/session.list" -UseBasicParsing -TimeoutSec 15 -SkipHttpErrorCheck
    Write-Host "        HTTP $($apiResp.StatusCode)" -ForegroundColor $(if ($apiResp.StatusCode -eq 200) { "Green" } else { "Yellow" })
} catch {
    Write-Host "        probe failed: $($_.Exception.Message)" -ForegroundColor Yellow
}

if ($ok) { Write-Host "`nEnv wiring looks correct. If you still see 403, you likely did not restart dsh after editing — restart and retry." -ForegroundColor Green }
else     { Write-Host "`nThe tailnet host is not wired into the trust fence. Re-run scripts/setup.ps1 (or edit the env file) and restart dsh." -ForegroundColor Red }
