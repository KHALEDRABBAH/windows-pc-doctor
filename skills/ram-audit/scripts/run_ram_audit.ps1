<#
.SYNOPSIS
    Independent Skill 4 - Strictly Read-Only RAM & Virtual Memory Audit (Structured JSON, v2.1.0).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\ram-audit.json')
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()

# 1. Primary psutil memory telemetry
$psutilMem = $null
if (Get-Command python -ErrorAction SilentlyContinue) {
    $pyCode = "import psutil, json; vm=psutil.virtual_memory(); sm=psutil.swap_memory(); print(json.dumps({'version':psutil.__version__,'total_gb':round(vm.total/1073741824,2),'available_gb':round(vm.available/1073741824,2),'used_gb':round(vm.used/1073741824,2),'percent':vm.percent,'swap_total_gb':round(sm.total/1073741824,2),'swap_used_gb':round(sm.used/1073741824,2),'swap_percent':sm.percent}))"
    $pyOut = & python -c $pyCode 2>$null
    if ($LASTEXITCODE -eq 0 -and $pyOut) {
        $psutilMem = $pyOut | ConvertFrom-Json
        $toolsUsed += [ordered]@{
            name = 'psutil (Python)'; source = 'giampaolo/psutil'; available = $true
            version = [string]$psutilMem.version; command_executed = 'psutil.virtual_memory(); psutil.swap_memory()'
        }
    }
}

# 2. Windows CIM Commit Charge, DIMMs, MemoryArray Slots & Channel Mode (honest 3-state detection!)
$totalRamGB    = [math]::Round($os.TotalVisibleMemorySize / 1MB, 2)
$availRamGB    = [math]::Round($os.FreePhysicalMemory / 1MB, 2)
$usedRamPct    = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100, 1)
$commitLimitGB = [math]::Round($os.TotalVirtualMemorySize / 1MB, 2)
$commitUsedGB  = [math]::Round(($os.TotalVirtualMemorySize - $os.FreeVirtualMemory) / 1MB, 2)
$commitPct     = if ($commitLimitGB -gt 0) { [math]::Round(($commitUsedGB / $commitLimitGB) * 100, 1) } else { 0 }

$memArray = Get-CimInstance Win32_PhysicalMemoryArray | Select-Object -First 1
$totalSlots = if ($memArray -and $memArray.MemoryDevices) { [int]$memArray.MemoryDevices } else { 0 }

$dimms = @(Get-CimInstance Win32_PhysicalMemory | ForEach-Object {
    [ordered]@{
        slot = [string]$_.DeviceLocator
        bank = [string]$_.BankLabel
        form_factor = $_.FormFactor
        capacity_gb = [math]::Round($_.Capacity / 1GB, 1)
        speed_mhz = $_.Speed
        manufacturer = [string]$_.Manufacturer
    }
})

# Honest channel topology classification: dual_or_multi_channel_confirmed / single_channel_likely / unknown
# FormFactor 12 = SODIMM, 8 = DIMM; soldered/LPDDR or single-slot boards should report 'unknown'
$channelMode = 'unknown'
if ($dimms.Count -ge 2) {
    $channelMode = 'dual_or_multi_channel_likely'
} elseif ($dimms.Count -eq 1 -and $totalSlots -ge 2 -and $dimms[0].form_factor -in @(8, 12)) {
    $channelMode = 'single_channel_likely'
} else {
    $channelMode = 'unknown'
    $limitations += 'Exact RAM channel mode cannot be confirmed from SMBIOS alone (e.g., soldered/LPDDR or unreported slot count).'
}

$regPF = @((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' -Name PagingFiles -ErrorAction SilentlyContinue).PagingFiles)
$activePF = @(Get-CimInstance Win32_PageFileUsage | ForEach-Object {
    [ordered]@{
        name = [string]$_.Name
        allocated_mb = $_.AllocatedBaseSize
        current_mb = $_.CurrentUsage
        peak_mb = $_.PeakUsage
    }
})

# Detect USB pagefile trap
$usbDrives = @()
Get-Partition | ForEach-Object {
    if ($_.DriveLetter) {
        $d = Get-Disk -Number $_.DiskNumber -ErrorAction SilentlyContinue
        if ($d -and $d.BusType -eq 'USB') { $usbDrives += "$($_.DriveLetter):" }
    }
}
$usbPagefileTrap = $false
foreach ($entry in $regPF) {
    foreach ($u in $usbDrives) {
        if ($entry -like "$u*") { $usbPagefileTrap = $true }
    }
}

$npBytes = (Get-Counter '\Memory\Pool Nonpaged Bytes' -ErrorAction SilentlyContinue).CounterSamples.CookedValue
$npMB = if ($npBytes) { [math]::Round($npBytes / 1MB, 0) } else { $null }

$topSuites = @(Get-Process | Group-Object ProcessName | ForEach-Object {
    [ordered]@{
        name = $_.Name
        count = $_.Count
        ram_mb = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum) / 1MB, 1)
    }
} | Sort-Object { $_.ram_mb } -Descending | Select-Object -First 10)
$heavySuitesCount = @($topSuites | Where-Object { $_.ram_mb -ge 300 }).Count

$toolsUsed += [ordered]@{
    name = 'Windows CIM Memory & Pagefile'; source = 'Native Windows'; available = $true
    version = [string]$os.BuildNumber; command_executed = 'Win32_OperatingSystem; Win32_PhysicalMemory; Win32_PhysicalMemoryArray; Win32_PageFileUsage'
}

if ($usbPagefileTrap) {
    $findings += [ordered]@{
        id = 'RAM-001'; severity = 'critical'; category = 'pagefile-trap'
        title = 'Pagefile is configured on an external USB drive (silently ignored by Windows)'
        evidence = "Registry PagingFiles=$($regPF -join ' | '); USB drives=$($usbDrives -join ',')"
        impact = 'Caps Commit Limit artificially and triggers Event 2004 OOM crashes.'
        signals = @('usb_pagefile_trap')
    }
}
if ($activePF.Count -eq 0) {
    $findings += [ordered]@{
        id = 'RAM-002'; severity = 'high'; category = 'pagefile-missing'
        title = 'No active pagefile detected'
        evidence = 'Win32_PageFileUsage returned 0 entries'
        impact = 'Prevents kernel Minidump capture and increases OOM crash risk.'
        signals = @('no_active_pagefile')
    }
}
if ($commitPct -ge 75) {
    $findings += [ordered]@{
        id = 'RAM-003'; severity = 'high'; category = 'commit-pressure'
        title = "High Virtual Memory Commit Charge ($commitPct%)"
        evidence = "CommitUsed=$commitUsedGB GB / CommitLimit=$commitLimitGB GB"
        impact = 'Approaching commit ceiling can trigger silent app/browser termination.'
        signals = @('high_commit_charge')
    }
}
if ($channelMode -eq 'single_channel_likely') {
    $findings += [ordered]@{
        id = 'RAM-004'; severity = 'info'; category = 'hardware-topology'
        title = "Single-Channel RAM likely (1 of $totalSlots slots populated: $($dimms[0].capacity_gb) GB)"
        evidence = "Populated=$($dimms.Count)/$totalSlots ($($dimms[0].slot) @ $($dimms[0].speed_mhz) MHz, FormFactor=$($dimms[0].form_factor))"
        impact = 'Single DIMM in a multi-slot board typically runs in single-channel mode (verify with CPU-Z before upgrading).'
        signals = @('single_channel_ram')
    }
}
if ($usedRamPct -ge 75) {
    $findings += [ordered]@{
        id = 'RAM-005'; severity = 'low'; category = 'ram-utilization'
        title = "High current RAM utilization ($usedRamPct% - $availRamGB GB available)"
        evidence = "Heavy suites (>=300MB): $heavySuitesCount; Top: $(($topSuites | Select-Object -First 4 | ForEach-Object { "$($_.name)=$($_.ram_mb)MB" }) -join ', ')"
        impact = 'High working-set multitasking increases paging; close unused browser/IDE suites rather than using RAM cleaners.'
        signals = @('high_ram_usage')
    }
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $status = 'critical' }
elseif (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$payload = [ordered]@{
    module = 'ram-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = 'read-only-light'
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        total_ram_gb = $totalRamGB
        available_ram_gb = $availRamGB
        used_ram_pct = $usedRamPct
        commit_used_gb = $commitUsedGB
        commit_limit_gb = $commitLimitGB
        commit_pct = $commitPct
        non_paged_pool_mb = $npMB
        dimm_count = $dimms.Count
        total_ram_slots = $totalSlots
        channel_mode = $channelMode
        dimms = $dimms
        automatic_managed_pagefile = [bool]$cs.AutomaticManagedPagefile
        registry_paging_files = $regPF
        active_pagefiles = $activePF
        usb_pagefile_trap = $usbPagefileTrap
        psutil_snapshot = $psutilMem
        heavy_memory_suites_count = $heavySuitesCount
        top_memory_suites = $topSuites
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
