<#
.SYNOPSIS
    Phase 2 - Strictly Read-Only Windows Crash, Hang & Gaming Forensics.
.DESCRIPTION
    Scans last N days of System and Application Event Logs for OOM (2004),
    PCIe WHEA-17, Kernel-Power 41, Disk/USB drops (51/129/153), Display TDR (4101),
    Application Crash/Hang (1000/1002), LiveKernelEvent 0x193, Minidumps,
    CrashDumps, stuck WER queues, and currently hung processes.
#>
[CmdletBinding()]
param(
    [int]$Days = 30
)

$ErrorActionPreference = 'SilentlyContinue'
$since = (Get-Date).AddDays(-$Days)

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - PHASE 2: CRASH & HANG FORENSICS (LAST ${Days}d)" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. System Event Log Summary (Key Reliability Event IDs)
Write-Host "`n[1] SYSTEM EVENT LOG COUNTS (LAST $Days DAYS)" -ForegroundColor Yellow
$sysIds = @(17, 41, 51, 129, 153, 1001, 2004, 4101)
$sysEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = $sysIds; StartTime = $since } -ErrorAction SilentlyContinue)

$descriptions = @{
    17   = 'WHEA-Logger (PCIe AER / GPU bus / ASPM)'
    41   = 'Kernel-Power (Unexpected shutdown / hard crash)'
    51   = 'Disk paging error (USB / drive drop)'
    129  = 'Storport / UASPStor reset (drive freeze/disconnect)'
    153  = 'Disk I/O retry (cable / drive / USB power drop)'
    1001 = 'BugCheck (BSOD recorded)'
    2004 = 'Resource-Exhaustion-Detector (Virtual Memory / Commit OOM!)'
    4101 = 'Display driver stopped responding (GPU TDR)'
}

foreach ($id in $sysIds) {
    $matches = @($sysEvents | Where-Object { $_.Id -eq $id })
    $latest = if ($matches.Count -gt 0) { ($matches | Select-Object -First 1).TimeCreated.ToString('yyyy-MM-dd HH:mm') } else { '-' }
    $color = if ($matches.Count -gt 0 -and $id -in @(41, 1001, 2004, 4101)) { 'Red' } elseif ($matches.Count -gt 5) { 'Yellow' } else { 'Gray' }
    Write-Host ("  ID {0,4} | Count: {1,4} | Latest: {2,-16} | {3}" -f $id, $matches.Count, $latest, $descriptions[$id]) -ForegroundColor $color
}

# Show sample details for top critical events
$oomEvents = @($sysEvents | Where-Object { $_.Id -eq 2004 } | Select-Object -First 3)
if ($oomEvents.Count -gt 0) {
    Write-Host "`n  Recent Event 2004 (OOM) Samples:" -ForegroundColor Red
    foreach ($e in $oomEvents) {
        $msg = ($e.Message -replace '\s+', ' ')
        Write-Host ("    [{0}] {1}" -f $e.TimeCreated.ToString('MM-dd HH:mm'), $msg.Substring(0, [math]::Min(220, $msg.Length)))
    }
}

$wheaEvents = @($sysEvents | Where-Object { $_.Id -eq 17 } | Select-Object -First 3)
if ($wheaEvents.Count -gt 0) {
    $boot = (Get-CimInstance Win32_OperatingSystem).LastBootUpTime
    $postBootWhea = @($sysEvents | Where-Object { $_.Id -eq 17 -and $_.TimeCreated -gt $boot.AddSeconds(45) })
    Write-Host ("`n  WHEA-17 Total: {0} | Mid-Session (after boot+45s): {1}" -f (@($sysEvents | Where-Object { $_.Id -eq 17 }).Count), $postBootWhea.Count) -ForegroundColor Yellow
}

# 2. Application Crashes (1000) & Hangs (1002)
Write-Host "`n[2] APPLICATION CRASHES (1000) & HANGS (1002) - TOP OFFENDERS" -ForegroundColor Yellow
$appEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = @(1000, 1002); StartTime = $since } -ErrorAction SilentlyContinue)
Write-Host ("  Total App Crash/Hang events: {0}" -f $appEvents.Count)
if ($appEvents.Count -gt 0) {
    $parsed = foreach ($e in $appEvents) {
        $appName = if ($e.Message -match 'Faulting application name:\s*([^,\r\n]+)') { $Matches[1].Trim() }
                   elseif ($e.Message -match 'The program\s+(\S+)\s+version') { $Matches[1].Trim() }
                   else { 'Unknown' }
        $exCode = if ($e.Message -match 'Exception code:\s*(0x[0-9a-fA-F]+)') { $Matches[1] } else { '-' }
        [PSCustomObject]@{ App = $appName; EventId = $e.Id; Code = $exCode; Time = $e.TimeCreated }
    }
    $parsed | Group-Object App, EventId, Code | Sort-Object Count -Descending | Select-Object -First 15 | ForEach-Object {
        $latest = ($_.Group | Sort-Object Time -Descending | Select-Object -First 1).Time.ToString('MM-dd HH:mm')
        Write-Host ("  {0,3}x | {1,-45} | Latest: {2}" -f $_.Count, $_.Name, $latest)
    }
}

# 3. WER LiveKernelEvent (0x193 DirectX Watchdog, 0x141 GPU, etc.)
Write-Host "`n[3] WINDOWS ERROR REPORTING (LIVE KERNEL EVENTS & CRASH DUMPS)" -ForegroundColor Yellow
$werEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue |
    Where-Object { $_.Message -match 'LiveKernelEvent|BlueScreen|APPCRASH|AppHang' })
$lke = @($werEvents | Where-Object { $_.Message -match 'LiveKernelEvent' })
Write-Host ("  WER LiveKernelEvent count: {0}" -f $lke.Count)
if ($lke.Count -gt 0) {
    $lke | ForEach-Object {
        if ($_.Message -match 'P1:\s*([0-9a-fA-F]+)') { "0x$($Matches[1])" } else { 'Other' }
    } | Group-Object | Sort-Object Count -Descending | ForEach-Object {
        Write-Host ("    - Code {0}: {1}x" -f $_.Name, $_.Count)
    }
}

# Check Minidumps, Watchdog dumps, User CrashDumps, and stuck WER ReportQueue
$dumpLocations = @(
    @{ Label = 'Kernel Minidumps';   Path = 'C:\Windows\Minidump' },
    @{ Label = 'LiveKernelReports';  Path = 'C:\Windows\LiveKernelReports' },
    @{ Label = 'User CrashDumps';    Path = (Join-Path $env:LOCALAPPDATA 'CrashDumps') },
    @{ Label = 'WER ReportQueue';    Path = 'C:\ProgramData\Microsoft\Windows\WER\ReportQueue' }
)
foreach ($loc in $dumpLocations) {
    if (Test-Path $loc.Path) {
        $files = @(Get-ChildItem $loc.Path -Recurse -File -ErrorAction SilentlyContinue)
        $mb = [math]::Round((($files | Measure-Object Length -Sum).Sum) / 1MB, 1)
        Write-Host ("  {0,-20}: {1,3} files ({2} MB) -> {3}" -f $loc.Label, $files.Count, $mb, $loc.Path)
    }
}

# 4. Currently Unresponsive (Hung) Processes
Write-Host "`n[4] LIVE UNRESPONSIVE PROCESSES CHECK" -ForegroundColor Yellow
$hung = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and -not $_.Responding })
if ($hung.Count -eq 0) {
    Write-Host "  No hung windowed processes right now." -ForegroundColor Green
} else {
    foreach ($p in $hung) {
        Write-Host ("  [HUNG] {0} (PID {1}) | RAM: {2:N0} MB | Title: {3}" -f $p.ProcessName, $p.Id, ($p.WorkingSet64/1MB), $p.MainWindowTitle) -ForegroundColor Red
    }
}

# 5. Dirty Volume Check (note: fsutil may require Admin on some systems)
Write-Host "`n[5] VOLUME DIRTY-BIT CHECK (Requires Admin for full result)" -ForegroundColor Yellow
Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | Sort-Object DriveLetter | ForEach-Object {
    $dl = "$($_.DriveLetter):"
    $out = (fsutil dirty query $dl 2>&1) -join ' '
    Write-Host ("  {0} -> {1}" -f $dl, $out.Trim())
}

Write-Host "`nCrash forensics complete (0 changes made)." -ForegroundColor Green
