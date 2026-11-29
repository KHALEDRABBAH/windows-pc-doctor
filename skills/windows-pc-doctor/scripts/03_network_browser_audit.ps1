<#
.SYNOPSIS
    Phase 3 - Strictly Read-Only Network, Metered Wi-Fi & Browser Diet Audit.
.DESCRIPTION
    Checks Wi-Fi metered settings, Windows Delivery Optimization monthly download GB,
    and Chromium browser profiles (Chrome, Edge, Brave) for OptGuideOnDeviceModel (~4GB),
    Memory Saver, Preload pages, Background Mode, Safe Browsing level, and risky extensions.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - PHASE 3: NETWORK & BROWSER AUDIT (READ-ONLY)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. Wi-Fi Profiles & Metered Connection Status
Write-Host "`n[1] WI-FI PROFILES & METERED STATUS" -ForegroundColor Yellow
$profilesOut = netsh wlan show profiles 2>&1
$profiles = @($profilesOut | Select-String 'All User Profile\s*:\s*(.+)' | ForEach-Object { $_.Matches[0].Groups[1].Value.Trim() })
if ($profiles.Count -eq 0) {
    Write-Host "  No Wi-Fi profiles found (Ethernet-only or WLAN service off)."
} else {
    foreach ($p in $profiles) {
        $costLine = (netsh wlan show profile name="$p" 2>&1 | Select-String '^\s*Cost\s*:') -join ''
        $cost = if ($costLine -match ':\s*(.+)') { $Matches[1].Trim() } else { 'Unknown' }
        $color = if ($cost -eq 'Fixed') { 'Green' } else { 'Yellow' }
        Write-Host ("  Wi-Fi: {0,-28} | Cost: {1}" -f $p, $cost) -ForegroundColor $color
    }
}

# 2. Windows Delivery Optimization Monthly Bytes
Write-Host "`n[2] WINDOWS DELIVERY OPTIMIZATION (BACKGROUND DATA USAGE)" -ForegroundColor Yellow
if (Get-Command Get-DeliveryOptimizationPerfSnapThisMonth -ErrorAction SilentlyContinue) {
    $do = Get-DeliveryOptimizationPerfSnapThisMonth
    if ($do) {
        $httpGB = [math]::Round($do.DownloadHttpBytes / 1GB, 2)
        $lanGB  = [math]::Round($do.DownloadLanBytes / 1GB, 2)
        $upGB   = [math]::Round(($do.UploadLanBytes + $do.UploadInternetBytes) / 1GB, 2)
        Write-Host ("  This Month -> Downloaded HTTP: {0} GB | LAN: {1} GB | Uploaded: {2} GB" -f $httpGB, $lanGB, $upGB)
    }
} else {
    Write-Host "  Delivery Optimization PowerShell cmdlet not available on this Windows SKU."
}

# 3. Chromium Browser Audit (Chrome, Edge, Brave)
Write-Host "`n[3] CHROMIUM BROWSERS AUDIT (SIZE, ON-DEVICE AI MODEL, SETTINGS)" -ForegroundColor Yellow
$browsers = @(
    @{ Name = 'Google Chrome'; Path = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data') },
    @{ Name = 'Microsoft Edge'; Path = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data') },
    @{ Name = 'Brave Browser'; Path = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data') }
)

foreach ($b in $browsers) {
    if (-not (Test-Path $b.Path)) { continue }
    Write-Host "`n  --- $($b.Name) ---" -ForegroundColor Cyan
    $totalBytes = (Get-ChildItem $b.Path -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Write-Host ("  User Data Total Size : {0:N2} GB" -f ($totalBytes / 1GB))

    # Check OptGuideOnDeviceModel (Chrome 158+ ~4 GB On-device AI model)
    $aiPath = Join-Path $b.Path 'OptGuideOnDeviceModel'
    if (Test-Path $aiPath) {
        $aiBytes = (Get-ChildItem $aiPath -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $aiGB = [math]::Round($aiBytes / 1GB, 2)
        $color = if ($aiGB -ge 0.5) { 'Red' } else { 'Gray' }
        Write-Host ("  OptGuideOnDeviceModel: {0} GB (On-device AI model folder!)" -f $aiGB) -ForegroundColor $color
    } else {
        Write-Host "  OptGuideOnDeviceModel: Not present (0 GB)" -ForegroundColor Green
    }

    # Read Local State for background_mode & performance tuning
    $lsPath = Join-Path $b.Path 'Local State'
    if (Test-Path $lsPath) {
        try {
            $ls = Get-Content $lsPath -Raw | ConvertFrom-Json
            $bgMode = $ls.background_mode.enabled
            $memSaver = $ls.performance_tuning.high_efficiency_mode.state
            Write-Host ("  Background Mode      : {0} | Memory Saver State: {1}" -f $bgMode, $memSaver)
        } catch {}
    }

    # Read Default Preferences for Preload, Safe Browsing & Extensions
    $prefPath = Join-Path $b.Path 'Default\Preferences'
    if (Test-Path $prefPath) {
        try {
            $pref = Get-Content $prefPath -Raw | ConvertFrom-Json
            $preload = $pref.net.network_prediction_options
            $sbEnhanced = $pref.safebrowsing.enhanced
            Write-Host ("  Preload Options      : {0} (2 = No preloading) | SafeBrowsing Enhanced: {1}" -f $preload, $sbEnhanced)
        } catch {}
    }

    # Scan installed extension manifests in Default\Extensions
    $extRoot = Join-Path $b.Path 'Default\Extensions'
    if (Test-Path $extRoot) {
        $extList = @()
        Get-ChildItem $extRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $extId = $_.Name
            $verDir = Get-ChildItem $_.FullName -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
            if ($verDir) {
                $mfPath = Join-Path $verDir.FullName 'manifest.json'
                if (Test-Path $mfPath) {
                    try {
                        $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
                        $ename = $mf.name
                        if ($ename -match '^__MSG_') { $ename = "$ename ($extId)" }
                        $flag = if ($ename -match 'urban|hola|proxy|vpn' -or $extId -eq 'eppiocemhmnlbhjplcgkofciiegomcon') { ' [REVIEW: VPN/PROXY]' } else { '' }
                        $extList += "    - $ename$flag"
                    } catch {}
                }
            }
        }
        Write-Host ("  Extensions ({0}):" -f $extList.Count)
        $extList | ForEach-Object { Write-Host $_ }
    }
}

Write-Host "`nNetwork & browser audit complete (0 changes made)." -ForegroundColor Green
