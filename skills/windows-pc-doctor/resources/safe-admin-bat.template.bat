@echo off
setlocal EnableExtensions
title Windows PC Doctor - Approved Admin Remediation

set "WPD_SELF=%~f0"
net session >nul 2>&1
if %errorlevel%==0 goto :run

echo.
echo  Administrator rights are required to execute the user-approved actions below.
echo  Please review the script before pressing Yes on the UAC prompt.
if "%WPD_NO_ELEVATE%"=="1" exit /b 5
powershell -NoProfile -Command "try{ Start-Process -FilePath '%~f0' -Verb RunAs -ErrorAction Stop }catch{ exit 3 }"
exit /b %errorlevel%

:run
powershell -NoProfile -ExecutionPolicy Bypass -Command "$c=[IO.File]::ReadAllText($env:WPD_SELF,[Text.Encoding]::UTF8); $m='::===PS_'+'START==='; $i=$c.LastIndexOf($m); $sb=[scriptblock]::Create($c.Substring($i+$m.Length)); & $sb"
echo.
if not "%WPD_NO_PAUSE%"=="1" pause
exit /b 0

::===PS_START===
$ErrorActionPreference = 'Continue'

# Safety guard: refuse to delete protected system or user roots
$BlockedRoots = @(
    'C:\', 'C:\Windows', 'C:\Windows\System32', 'C:\Windows\WinSxS',
    'C:\Program Files', 'C:\Program Files (x86)', 'C:\Users',
    $env:USERPROFILE,
    (Join-Path $env:USERPROFILE 'Desktop'),
    (Join-Path $env:USERPROFILE 'Documents'),
    (Join-Path $env:USERPROFILE 'Downloads'),
    (Join-Path $env:USERPROFILE '.ssh'),
    (Join-Path $env:USERPROFILE '.cache')
) | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() }

function Test-SafeTarget([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $false }
    $norm = $Path.TrimEnd('\').ToLowerInvariant()
    if ($BlockedRoots -contains $norm) { return $false }
    return $true
}

$freeBefore = (Get-PSDrive C).Free
Write-Host ("C: Free BEFORE: {0:N2} GB" -f ($freeBefore / 1GB)) -ForegroundColor Cyan

# Populate ONLY with explicitly user-approved targets!
$ApprovedPaths = @(
    # Example: 'C:\ProgramData\UninstalledVendorLeftover'
)

foreach ($target in $ApprovedPaths) {
    if (-not (Test-SafeTarget $target)) {
        Write-Host ("  BLOCK {0} (protected path!)" -f $target) -ForegroundColor Red
        continue
    }
    if (Test-Path -LiteralPath $target) {
        Remove-Item -LiteralPath $target -Recurse -Force -ErrorAction Continue
        $status = if (Test-Path -LiteralPath $target) { 'FAIL' } else { 'DEL' }
        Write-Host ("  {0,-5} {1}" -f $status, $target) -ForegroundColor Green
    } else {
        Write-Host ("  SKIP  {0} (not found)" -f $target) -ForegroundColor DarkGray
    }
}

Start-Sleep -Seconds 1
$freeAfter = (Get-PSDrive C).Free
Write-Host ("`nC: Free AFTER : {0:N2} GB (freed +{1:N2} GB)" -f ($freeAfter / 1GB), (($freeAfter - $freeBefore) / 1GB)) -ForegroundColor Green
Write-Host "Complete. You may delete this helper script after verifying results." -ForegroundColor DarkGray
