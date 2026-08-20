# dsh-mobile-remote — Windows setup
# ===================================
# One-shot wizard: install Tailscale on this PC, enable `tailscale serve`,
# capture the ts.net URL, and set DSH_TAILNET_HOST so the plugin's patch wires
# the host into dsh's /api trust fence.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1
#   powershell -ExecutionPolicy Bypass -File .\scripts\setup.ps1 -Port 3080
#
# Requires: an existing DeepSeek Harness web install (the patch is applied by
# the dsh-mobile-remote bundle; see README for plugin install).

param(
    [int]$Port = 3080,
    [string]$TailscaleUrl = "https://tailscale.com/download/windows",
    [switch]$SkipInstall
)

$ErrorActionPreference = "Stop"

function Write-Step([string]$msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg) { Write-Host "  OK: $msg" -ForegroundColor Green }
function Write-Warn([string]$msg) { Write-Host "  !  $msg" -ForegroundColor Yellow }

# ── Step 0: sanity checks ──────────────────────────────────────────────────
Write-Step "Preflight"
if (-not (Get-Command tailscale -ErrorAction SilentlyContinue)) {
    if ($SkipInstall) {
        Write-Warn "tailscale not found on PATH and -SkipInstall was passed; continuing (serve will fail)."
    } else {
        Write-Host "Tailscale is not installed. Downloading the Windows installer..." -ForegroundColor Yellow
        $installer = Join-Path $env:TEMP "tailscale-setup.exe"
        Invoke-WebRequest -Uri $TailscaleUrl -OutFile $installer -UseBasicParsing
        Write-Host "Launching installer: $installer"
        Write-Host "Please complete the install and sign in, then re-run this script." -ForegroundColor Yellow
        Start-Process $installer
        exit 0
    }
} else {
    Write-Ok "tailscale CLI found"
}

# ── Step 1: signed in? ─────────────────────────────────────────────────────
Write-Step "Check Tailscale sign-in"
$who = tailscale whois 2>$null
if ($LASTEXITCODE -ne 0 -or -not $who) {
    Write-Host "You are not signed in. Run 'tailscale login' (or open the tray app and sign in), then re-run." -ForegroundColor Yellow
    tailscale login
    exit 1
}
Write-Ok ("Signed in as: " + ($who | Select-Object -First 1))

# ── Step 2: publish the port ───────────────────────────────────────────────
Write-Step "Publish port $Port into the tailnet"
Write-Host "Running: tailscale serve --bg $Port"
$serveOut = tailscale serve --bg $Port 2>&1
$serveText = ($serveOut | Out-String)

if ($serveText -match "Serve is not enabled") {
    Write-Host "`nTailscale 'Serve' is not enabled for this account yet." -ForegroundColor Yellow
    Write-Host "Open this link, click Enable, then re-run this script:" -ForegroundColor Yellow
    Write-Host "`n  https://login.tailscale.com/f/serve" -ForegroundColor Cyan
    exit 1
}

# The serve output prints a URL like: https://jin.xxx.ts.net/
$urlMatch = [regex]::Match($serveText, 'https://([a-z0-9.-]+\.ts\.net)/?')
if (-not $urlMatch.Success) {
    Write-Warn "Could not parse a ts.net URL from 'tailscale serve' output:"
    Write-Host $serveText
    # Fall back to asking.
    $url = Read-Host "Paste the ts.net URL tailscale serve printed (e.g. https://jin.xxx.ts.net/)"
} else {
    $url = $urlMatch.Value
}
Write-Ok "Serving at: $url"

# ── Step 3: set DSH_TAILNET_HOST ───────────────────────────────────────────
Write-Step "Persist DSH_TAILNET_HOST"
$hostname = ([Uri]$url).Host   # strip scheme + trailing slash -> jin.xxx.ts.net
$dshHome = $env:DSH_HOME
if (-not $dshHome) { $dshHome = Join-Path $HOME ".dsh" }
$envFile = Join-Path $dshHome ".env"

$line = "DSH_TAILNET_HOST=$hostname"
if (Test-Path $envFile) {
    $content = Get-Content $envFile -Raw
    if ($content -match "(?m)^DSH_TAILNET_HOST=.*$") {
        $content = [regex]::Replace($content, "(?m)^DSH_TAILNET_HOST=.*$", [regex]::Escape($line))
    } else {
        $content = $content.TrimEnd() + "`n" + $line + "`n"
    }
    Set-Content -Path $envFile -Value $content -NoNewline
} else {
    New-Item -ItemType Directory -Force -Path $dshHome | Out-Null
    Set-Content -Path $envFile -Value ($line + "`n") -NoNewline
}
Write-Ok "Wrote $line to $envFile"

# ── Step 4: summary ────────────────────────────────────────────────────────
Write-Step "Done"
Write-Host @"

  Mobile URL : $url
  Tailnet host: $hostname (written to DSH_TAILNET_HOST)

  Next steps:
    1. Install Tailscale on your phone and sign in with the SAME account.
       (Android: enable Always-on VPN in Settings -> VPN to avoid drops.)
    2. Restart your DeepSeek Harness (the composition loads at boot).
    3. Open $url on your phone.

  If the page loads but the API returns HTTP 403 ("no sessions", directory
  picker fails), the tailnet host is not reaching the trust fence. Verify:
     - $hostname is in $envFile, and
     - you restarted dsh after the change (see docs/troubleshooting.md).

  Security: keep this URL private and DO NOT enable Tailscale 'funnel'.
  trustedHosts is a DNS-rebinding fence, not authentication.
"@ -ForegroundColor Green
