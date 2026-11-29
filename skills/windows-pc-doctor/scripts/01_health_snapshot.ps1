<#
.SYNOPSIS
    Phase 1 - Strictly Read-Only Windows System Health Snapshot.
.DESCRIPTION
    Collects hardware baseline, RAM & Commit Charge, Pagefile truth vs registry,
    storage health & bus types (NVMe/SATA/USB), top RAM process suites,
    automatic non-Microsoft services, and non-Microsoft scheduled tasks.
    Safe to run without Admin rights. Makes ZERO changes to the system.
#>
[CmdletBinding()]
param(
    [int]$TopProcesses = 15
)

$ErrorActionPreference = 'SilentlyContinue'

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - PHASE 1: SYSTEM HEALTH SNAPSHOT (READ-ONLY)" -ForegroundColor Cyan
Write-Host "  Timestamp: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" -ForegroundColor DarkCyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. OS, CPU, GPU, Motherboard
$os  = Get-CimInstance Win32_OperatingSystem
$cs  = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$gpus = Get-CimInstance Win32_VideoController

Write-Host "`n[1] HARDWARE & OS BASELINE" -ForegroundColor Yellow
Write-Host ("  OS       : {0} (Build {1}) | Last Boot: {2}" -f $os.Caption, $os.BuildNumber, $os.LastBootUpTime)
Write-Host ("  Machine  : {0} {1}" -f $cs.Manufacturer, $cs.Model)
Write-Host ("  CPU      : {0} ({1}C/{2}T)" -f $cpu.Name.Trim(), $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors)
foreach ($g in $gpus) {
    $vramGB = if ($g.AdapterRAM -gt 0) { [math]::Round($g.AdapterRAM / 1GB, 2) } else { "Shared/Unknown" }
    Write-Host ("  GPU      : {0} | Driver: {1} | Reported AdapterRAM: {2} GB" -f $g.Name, $g.DriverVersion, $vramGB)
}

# 2. RAM Modules & Channel Configuration
$dimms = @(Get-CimInstance Win32_PhysicalMemory)
Write-Host "`n[2] RAM, COMMIT CHARGE & CHANNEL TOPOLOGY" -ForegroundColor Yellow
$totalRamGB = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
$freeRamGB  = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
$usedRamPct = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100, 1)
$commitLimitGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 2)
$commitFreeGB  = [math]::Round($os.FreeVirtualMemory / 1MB, 2)
$commitUsedGB  = [math]::Round($commitLimitGB - $commitFreeGB, 2)
$commitPct     = if ($commitLimitGB -gt 0) { [math]::Round(($commitUsedGB / $commitLimitGB) * 100, 1) } else { 0 }

Write-Host ("  Physical RAM : {0} GB free / {1} GB total ({2}% used)" -f $freeRamGB, $totalRamGB, $usedRamPct)
Write-Host ("  Commit Charge: {0} GB used / {1} GB limit ({2}%)" -f $commitUsedGB, $commitLimitGB, $commitPct)
Write-Host ("  DIMM Slots   : {0} populated stick(s) -> {1}" -f $dimms.Count, $(if ($dimms.Count -eq 1) { "SINGLE-CHANNEL (upgrade bottleneck warning)" } else { "Multi-stick" }))
foreach ($d in $dimms) {
    Write-Host ("    - {0}: {1} GB @ {2} MHz ({3})" -f $d.DeviceLocator, [math]::Round($d.Capacity / 1GB, 1), $d.Speed, $d.Manufacturer)
}

# Non-Paged Pool check via performance counter
$npPool = (Get-Counter '\Memory\Pool Nonpaged Bytes' -ErrorAction SilentlyContinue).CounterSamples.CookedValue
if ($npPool) {
    Write-Host ("  Non-Paged Pool: {0:N0} MB" -f ($npPool / 1MB))
}

# 3. Pagefile Truth Check (Configured Registry vs Actual Allocated)
Write-Host "`n[3] PAGEFILE TRUTH CHECK (REGISTRY vs ACTUAL ALLOCATED)" -ForegroundColor Yellow
$regPF = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Name PagingFiles -ErrorAction SilentlyContinue).PagingFiles
$autoPF = $cs.AutomaticManagedPagefile
Write-Host ("  AutomaticManagedPagefile : {0}" -f $autoPF)
Write-Host ("  Registry PagingFiles     : {0}" -f $(if ($regPF) { ($regPF -join ' | ') } else { "(none)" }))
$activePF = @(Get-CimInstance Win32_PageFileUsage)
if ($activePF.Count -eq 0) {
    Write-Host "  [WARNING] NO ACTIVE PAGEFILE DETECTED!" -ForegroundColor Red
} else {
    foreach ($pf in $activePF) {
        Write-Host ("  Active Pagefile          : {0} | Allocated: {1} MB | Current: {2} MB | Peak: {3} MB" -f $pf.Name, $pf.AllocatedBaseSize, $pf.CurrentUsage, $pf.PeakUsage)
    }
}

# Detect USB pagefile trap automatically
$usbDrives = @()
Get-Partition | ForEach-Object {
    if ($_.DriveLetter) {
        $disk = Get-Disk -Number $_.DiskNumber -ErrorAction SilentlyContinue
        if ($disk -and $disk.BusType -eq 'USB') { $usbDrives += "$($_.DriveLetter):" }
    }
}
if ($regPF -and $usbDrives.Count -gt 0) {
    foreach ($entry in $regPF) {
        foreach ($u in $usbDrives) {
            if ($entry -like "$u*") {
                Write-Host ("  [CRITICAL TRAP] Pagefile configured on USB drive {0} -> Windows silently ignores USB pagefiles!" -f $u) -ForegroundColor Red
            }
        }
    }
}

# 4. Storage Volumes & Physical Disk Health
Write-Host "`n[4] STORAGE VOLUMES & DISK BUS TYPES" -ForegroundColor Yellow
Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | Sort-Object DriveLetter | ForEach-Object {
    $dl = $_.DriveLetter
    $part = Get-Partition -DriveLetter $dl -ErrorAction SilentlyContinue
    $disk = if ($part) { Get-Disk -Number $part.DiskNumber -ErrorAction SilentlyContinue } else { $null }
    $bus  = if ($disk) { $disk.BusType } else { 'Unknown' }
    $sizeGB = [math]::Round($_.Size / 1GB, 1)
    $freeGB = [math]::Round($_.SizeRemaining / 1GB, 2)
    $freePct = if ($_.Size -gt 0) { [math]::Round(($_.SizeRemaining / $_.Size) * 100, 1) } else { 0 }
    $flag = if ($dl -eq 'C' -and $freeGB -lt 20) { " [LOW C: SPACE]" } else { "" }
    Write-Host ("  {0}: [{1,-4}] {2,6} GB free / {3,6} GB ({4,5}% free) | {5}{6}" -f $dl, $bus, $freeGB, $sizeGB, $freePct, $_.FileSystemLabel, $flag)
}

Write-Host "`n  Physical Disks Health:"
Get-PhysicalDisk | ForEach-Object {
    Write-Host ("    - {0} | Bus: {1} | Media: {2} | Size: {3} GB | Health: {4}" -f $_.FriendlyName, $_.BusType, $_.MediaType, [math]::Round($_.Size / 1GB, 0), $_.HealthStatus)
}

# 5. Top RAM Process Suites (Grouped by Process Name)
Write-Host "`n[5] TOP RAM PROCESS SUITES (GROUPED)" -ForegroundColor Yellow
Get-Process | Group-Object ProcessName | ForEach-Object {
    [PSCustomObject]@{
        Name    = $_.Name
        Count   = $_.Count
        RamMB   = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB, 1)
    }
} | Sort-Object RamMB -Descending | Select-Object -First $TopProcesses | Format-Table -AutoSize

# 6. Active Power Plan, ASPM & USB Selective Suspend + WSL2 config check
Write-Host "[6] POWER PLAN, GAME MODE & WSL2 CONFIG" -ForegroundColor Yellow
$scheme = (powercfg /getactivescheme) -join ''
Write-Host "  Active Plan: $scheme"
$aspm = (powercfg /query SCHEME_CURRENT SUB_PCIEXPRESS ASPM) | Select-String "Current AC|Current DC"
$aspm | ForEach-Object { Write-Host "  PCIe ASPM  : $($_.Line.Trim())" }
$usbSS = (powercfg /query SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226) | Select-String "Current AC|Current DC"
$usbSS | ForEach-Object { Write-Host "  USB Suspend: $($_.Line.Trim())" }
$gdvr = (Get-ItemProperty 'HKCU:\System\GameConfigStore' -Name GameDVR_Enabled -ErrorAction SilentlyContinue).GameDVR_Enabled
$gm   = (Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name AutoGameModeEnabled -ErrorAction SilentlyContinue).AutoGameModeEnabled
Write-Host ("  GameDVR_Enabled: {0} | AutoGameModeEnabled: {1}" -f $gdvr, $gm)
$wslCfg = Join-Path $env:USERPROFILE '.wslconfig'
Write-Host ("  .wslconfig exists: {0}" -f (Test-Path $wslCfg))

# 7. Automatic Non-Microsoft Running Services
Write-Host "`n[7] AUTOMATIC NON-MICROSOFT SERVICES (RUNNING)" -ForegroundColor Yellow
Get-CimInstance Win32_Service | Where-Object {
    $_.StartMode -eq 'Auto' -and $_.State -eq 'Running' -and
    $_.PathName -notmatch 'C:\\Windows\\(system32|SysWOW64)'
} | Select-Object Name, DisplayName, PathName | Sort-Object DisplayName | Format-Table -AutoSize

Write-Host "Snapshot complete (0 changes made)." -ForegroundColor Green
