<#
.SYNOPSIS
    Phase 7 - Post-Fix & Post-Reboot Verification Scorecard (Read-Only).
.DESCRIPTION
    Re-measures C: free space, RAM, Commit Charge %, active Pagefiles,
    and post-boot Event 2004 (OOM) / WHEA-17 / Disk errors to prove fixes worked.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - PHASE 7: POST-FIX VERIFICATION SCORECARD" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

$os   = Get-CimInstance Win32_OperatingSystem
$boot = $os.LastBootUpTime
$c    = Get-PSDrive C

$totalRamGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
$freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
$commitLimitGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 2)
$commitUsedGB  = [math]::Round(($os.TotalVirtualMemorySize - $os.FreeVirtualMemory) / 1MB, 2)
$commitPct     = if ($commitLimitGB -gt 0) { [math]::Round(($commitUsedGB / $commitLimitGB) * 100, 1) } else { 0 }

Write-Host ("`n  Last Boot Time       : {0}" -f $boot.ToString('yyyy-MM-dd HH:mm:ss'))
Write-Host ("  C: Free Space        : {0:N2} GB" -f ($c.Free / 1GB)) -ForegroundColor Green
Write-Host ("  Free Physical RAM    : {0} GB / {1} GB" -f $freeRamGB, $totalRamGB) -ForegroundColor Green
Write-Host ("  Commit Charge        : {0} GB / {1} GB ({2}%)" -f $commitUsedGB, $commitLimitGB, $commitPct) -ForegroundColor $(if ($commitPct -lt 60) { 'Green' } else { 'Yellow' })

Write-Host "`n  Active Pagefiles:" -ForegroundColor Yellow
Get-CimInstance Win32_PageFileUsage | ForEach-Object {
    Write-Host ("    - {0}: Allocated {1} MB | Peak {2} MB" -f $_.Name, $_.AllocatedBaseSize, $_.PeakUsage)
}

Write-Host "`n  Post-Boot Stability Events (Since Last Boot):" -ForegroundColor Yellow
$sinceBoot = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = @(17, 41, 51, 129, 153, 2004, 4101); StartTime = $boot } -ErrorAction SilentlyContinue)
$oom  = @($sinceBoot | Where-Object { $_.Id -eq 2004 }).Count
$wheaMid = @($sinceBoot | Where-Object { $_.Id -eq 17 -and $_.TimeCreated -gt $boot.AddSeconds(45) }).Count
$wheaBoot = @($sinceBoot | Where-Object { $_.Id -eq 17 -and $_.TimeCreated -le $boot.AddSeconds(45) }).Count
$diskErr = @($sinceBoot | Where-Object { $_.Id -in @(51, 129, 153) }).Count
$tdr  = @($sinceBoot | Where-Object { $_.Id -eq 4101 }).Count

Write-Host ("    - Event 2004 (OOM)              : {0}" -f $oom) -ForegroundColor $(if ($oom -eq 0) { 'Green' } else { 'Red' })
Write-Host ("    - Event 17 (WHEA mid-session)   : {0} (cold-boot init ticks <=45s: {1})" -f $wheaMid, $wheaBoot) -ForegroundColor $(if ($wheaMid -eq 0) { 'Green' } else { 'Yellow' })
Write-Host ("    - Disk/USB Errors (51/129/153)  : {0}" -f $diskErr) -ForegroundColor $(if ($diskErr -eq 0) { 'Green' } else { 'Red' })
Write-Host ("    - GPU TDR Resets (4101)         : {0}" -f $tdr) -ForegroundColor $(if ($tdr -eq 0) { 'Green' } else { 'Red' })

Write-Host "`nVerification complete (0 changes made)." -ForegroundColor Green
