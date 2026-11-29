<#
.SYNOPSIS
    Phase 4 - Strictly Read-Only Full C:\ Security, Bloatware & Forgotten-Files Sweep.
.DESCRIPTION
    Checks Windows Defender health, public listening TCP ports, unsigned/orphaned Startup
    entries, root C:\ non-standard folders, large ProgramData/AppData leftovers, Store Appx
    packages with TRUE AppxManifest DisplayNames, and Report-Only AI/Dev caches.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - PHASE 4: C:\ SECURITY & FORGOTTEN FILES SCAN" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. Windows Defender Status
Write-Host "`n[1] WINDOWS DEFENDER & SECURITY BASELINE" -ForegroundColor Yellow
$mp = Get-MpComputerStatus
if ($mp) {
    Write-Host ("  RealTimeProtection: {0} | Antispyware: {1} | Signatures Updated: {2}" -f $mp.RealTimeProtectionEnabled, $mp.AntispywareEnabled, $mp.AntivirusSignatureLastUpdated)
} else {
    Write-Host "  Unable to query Get-MpComputerStatus (third-party AV or restricted)."
}

# 2. Public Listening TCP Ports (0.0.0.0 or ::)
Write-Host "`n[2] PUBLIC LISTENING TCP PORTS (NON-LOCALHOST)" -ForegroundColor Yellow
$listeners = Get-NetTCPConnection -State Listen | Where-Object { $_.LocalAddress -in @('0.0.0.0', '::') } | Sort-Object LocalPort -Unique
foreach ($l in $listeners) {
    $proc = Get-Process -Id $l.OwningProcess -ErrorAction SilentlyContinue
    $pName = if ($proc) { $proc.ProcessName } else { "PID $($l.OwningProcess)" }
    Write-Host ("  Port {0,-6} ({1,-7}) -> {2}" -f $l.LocalPort, $l.LocalAddress, $pName)
}

# 3. Startup Registry Run Keys (Signature & Orphan Check)
Write-Host "`n[3] STARTUP RUN KEYS (ORPHAN & SIGNATURE CHECK)" -ForegroundColor Yellow
$runKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
)
foreach ($rk in $runKeys) {
    if (-not (Test-Path $rk)) { continue }
    $props = (Get-Item $rk).Property
    foreach ($name in $props) {
        $val = (Get-ItemProperty -Path $rk -Name $name).$name
        $exePath = $null
        if ($val -match '^"([^"]+)"') { $exePath = $Matches[1] }
        elseif ($val -match '^(\S+\.exe)') { $exePath = $Matches[1] }
        $status = 'OK'
        if ($exePath) {
            if (-not (Test-Path $exePath)) {
                $status = 'ORPHAN (TARGET MISSING!)'
            } else {
                $sig = Get-AuthenticodeSignature $exePath
                if ($sig.Status -ne 'Valid') { $status = "UNSIGNED ($($sig.Status))" } else { $status = "Signed" }
            }
        }
        $color = if ($status -like 'ORPHAN*' -or $status -like 'UNSIGNED*') { 'Yellow' } else { 'Gray' }
        Write-Host ("  [{0}] {1} -> {2} | {3}" -f ($rk -replace ':.*',''), $name, $status, $val) -ForegroundColor $color
    }
}

# 4. Non-Standard Root C:\ Folders
Write-Host "`n[4] NON-STANDARD FOLDERS AT C:\ ROOT" -ForegroundColor Yellow
$stdRoot = @('Windows', 'Program Files', 'Program Files (x86)', 'ProgramData', 'Users', 'PerfLogs', 'Recovery', '$Recycle.Bin', 'System Volume Information', 'Documents and Settings', 'MSOCache', 'Intel', 'AMD', 'NVIDIA', 'Drivers')
Get-ChildItem 'C:\' -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $stdRoot -notcontains $_.Name } | ForEach-Object {
    $bytes = (Get-ChildItem $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Write-Host ("  C:\{0,-30} | {1,8:N2} MB | Modified: {2}" -f $_.Name, ($bytes / 1MB), $_.LastWriteTime.ToString('yyyy-MM-dd'))
}

# 5. Top Space Hogs in UserProfile Dot-Folders & AppData (Report-Only)
Write-Host "`n[5] TOP DOT-FOLDERS & AI/DEV CACHES IN USERPROFILE (REPORT-ONLY)" -ForegroundColor Yellow
Get-ChildItem $env:USERPROFILE -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $_.Name -like '.*' } | ForEach-Object {
    $bytes = (Get-ChildItem $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    [PSCustomObject]@{ Folder = $_.Name; GB = [math]::Round($bytes / 1GB, 2); Modified = $_.LastWriteTime.ToString('yyyy-MM-dd') }
} | Where-Object { $_.GB -ge 0.1 } | Sort-Object GB -Descending | Format-Table -AutoSize

# 6. Top Space Hogs in C:\ProgramData (Leftover Uninstalled Bloat Detector)
Write-Host "[6] LARGEST FOLDERS IN C:\ProgramData (>200 MB)" -ForegroundColor Yellow
Get-ChildItem 'C:\ProgramData' -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notin @('Microsoft', 'Package Cache', 'WindowsHolographicDevices') } | ForEach-Object {
    $bytes = (Get-ChildItem $_.FullName -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    [PSCustomObject]@{ Folder = $_.Name; GB = [math]::Round($bytes / 1GB, 2) }
} | Where-Object { $_.GB -ge 0.2 } | Sort-Object GB -Descending | Select-Object -First 12 | Format-Table -AutoSize

# 7. Store Appx Packages with TRUE DisplayName from AppxManifest.xml
Write-Host "[7] INSTALLED NON-FRAMEWORK STORE APPS (TRUE MANIFEST DISPLAYNAME)" -ForegroundColor Yellow
Get-AppxPackage | Where-Object { -not $_.IsFramework -and $_.NonRemovable -eq $false -and $_.SignatureKind -eq 'Store' } | ForEach-Object {
    $display = $_.Name
    $mf = Join-Path $_.InstallLocation 'AppxManifest.xml'
    if (Test-Path $mf) {
        try {
            [xml]$xml = Get-Content $mf -Raw
            $dn = $xml.Package.Properties.DisplayName
            if ($dn -and $dn -notmatch '^ms-resource:') { $display = $dn }
        } catch {}
    }
    [PSCustomObject]@{ DisplayName = $display; PackageName = $_.Name }
} | Sort-Object DisplayName | Format-Table -AutoSize

Write-Host "Full C:\ security & forgotten-files scan complete (0 changes made)." -ForegroundColor Green
