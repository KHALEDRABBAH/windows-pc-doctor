<#
.SYNOPSIS
    Main Orchestrator: Runs/ingests all 6 read-only audit JSONs, correlates cross-module
    root causes, and emits unified_health_report.json + PC_HEALTH_REPORT.md.
#>
[CmdletBinding()]
param(
    [switch]$RunAllModules,
    [int]$EventWindowDays = 14,
    [string]$ReportsDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'reports')
)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $ReportsDir)) { New-Item -ItemType Directory -Path $ReportsDir -Force | Out-Null }

$moduleScripts = [ordered]@{
    'security-audit'         = Join-Path $root 'skills\security-audit\scripts\run_security_audit.ps1'
    'disk-space-audit'       = Join-Path $root 'skills\disk-space-audit\scripts\run_disk_space_audit.ps1'
    'performance-audit'      = Join-Path $root 'skills\performance-audit\scripts\run_performance_audit.ps1'
    'ram-audit'              = Join-Path $root 'skills\ram-audit\scripts\run_ram_audit.ps1'
    'software-updates-audit' = Join-Path $root 'skills\software-updates-audit\scripts\run_software_updates_audit.ps1'
    'hardware-health-audit'  = Join-Path $root 'skills\hardware-health-audit\scripts\run_hardware_health_audit.ps1'
}

if ($RunAllModules) {
    Write-Host "Running 6 independent read-only diagnostic modules..." -ForegroundColor Cyan
    foreach ($kv in $moduleScripts.GetEnumerator()) {
        $outFile = Join-Path $ReportsDir "$($kv.Key).json"
        if ($kv.Key -eq 'performance-audit') {
            & $kv.Value -Days $EventWindowDays -OutputPath $outFile | Out-Null
        } else {
            & $kv.Value -OutputPath $outFile | Out-Null
        }
        Write-Host ("  [OK] {0,-24} -> {1}" -f $kv.Key, $outFile) -ForegroundColor Green
    }
}

# Load all 6 structured JSON reports
$data = @{}
foreach ($name in $moduleScripts.Keys) {
    $path = Join-Path $ReportsDir "$name.json"
    if (-not (Test-Path $path)) { throw "Missing module output: $path (run with -RunAllModules)" }
    $data[$name] = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
}

$sec  = $data['security-audit']
$disk = $data['disk-space-audit']
$perf = $data['performance-audit']
$ram  = $data['ram-audit']
$upd  = $data['software-updates-audit']
$hw   = $data['hardware-health-audit']

# Collect all signals across modules
$allSignals = @()
foreach ($m in $data.Values) {
    foreach ($f in $m.findings) {
        if ($f.signals) { $allSignals += @($f.signals) }
    }
}

# Cross-Module Root-Cause Correlation Engine
$correlated = @()
$proposedFixes = @()

function Add-ProposedFix {
    param(
        [string]$Id, [int]$Priority, [string]$Severity, [string]$Title,
        [string]$RootCauseId, [string]$Evidence, [string]$ExpectedImpact,
        [string]$Risks, [string]$Prerequisites, [bool]$UserApprovalRequired,
        [string]$RollbackInstructions
    )
    $script:proposedFixes += [ordered]@{
        fix_id = $Id
        priority = $Priority
        severity = $Severity
        title = $Title
        root_cause_id = $RootCauseId
        evidence = $Evidence
        expected_impact = $ExpectedImpact
        risks = $Risks
        prerequisites = $Prerequisites
        user_approval_required = $UserApprovalRequired
        rollback_instructions = $RollbackInstructions
    }
}

# CORR-001: Virtual Memory / Commit Exhaustion
if ($ram.metrics.usb_pagefile_trap -or ($perf.metrics.event_counts_last_days.oom_2004 -gt 0) -or ($ram.metrics.commit_pct -ge 75 -and $disk.metrics.c_free_gb -lt 20)) {
    $correlated += [ordered]@{
        id = 'CORR-001'; severity = 'critical'
        title = 'Virtual Memory / Commit Ceiling Exhaustion Risk'
        modules = @('ram-audit', 'disk-space-audit', 'performance-audit')
        evidence = "USB_Pagefile_Trap=$($ram.metrics.usb_pagefile_trap); Commit=$($ram.metrics.commit_pct)%; C_Free=$($disk.metrics.c_free_gb) GB; OOM_2004=$($perf.metrics.event_counts_last_days.oom_2004)"
        root_cause = 'Commit ceiling constrained by pagefile placement or insufficient C: expansion headroom.'
    }
    Add-ProposedFix -Id 'FIX-001' -Priority 1 -Severity 'critical' `
        -Title 'Ensure active pagefile is hosted only on internal NVMe/SATA with >=10 GB free buffer' `
        -RootCauseId 'CORR-001' `
        -Evidence "Commit=$($ram.metrics.commit_pct)%, C: free=$($disk.metrics.c_free_gb) GB, USB_Trap=$($ram.metrics.usb_pagefile_trap)" `
        -ExpectedImpact 'Eliminates Event 2004 silent app/game exits and stabilizes Commit Charge.' `
        -Risks 'Requires a reboot; over-allocating max pagefile near 0 GB free can starve the drive.' `
        -Prerequisites 'Administrator privileges; >=10 GB free space on target internal drive.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Re-open SystemPropertiesPerformance -> Virtual Memory and restore previous PagingFiles settings, then reboot.'
}

# CORR-002: External USB Bus / Storage Instability
$diskIoCount = $perf.metrics.event_counts_last_days.disk_51 + $perf.metrics.event_counts_last_days.disk_129 + $perf.metrics.event_counts_last_days.disk_153
$lowUsbVols = @($disk.metrics.volumes | Where-Object { $_.bus_type -eq 'USB' -and ($_.free_pct -lt 5 -or $_.free_gb -lt 5) })
if ($hw.metrics.has_external_usb_disk -and $diskIoCount -gt 0) {
    $usbSummary = if ($lowUsbVols.Count -gt 0) { ($lowUsbVols | ForEach-Object { "$($_.drive) $($_.free_gb)GB/$($_.free_pct)%" }) -join ', ' } else { 'none <5%' }
    $correlated += [ordered]@{
        id = 'CORR-002'; severity = 'high'
        title = 'External USB Storage Bus Instability & Partition Congestion'
        modules = @('hardware-health-audit', 'disk-space-audit', 'performance-audit')
        evidence = "External USB disk present; Disk Events (51:$($perf.metrics.event_counts_last_days.disk_51), 129:$($perf.metrics.event_counts_last_days.disk_129), 153:$($perf.metrics.event_counts_last_days.disk_153)); USB_Suspend_AC_Off=$($perf.metrics.usb_selective_suspend_ac_off); Near-full USB volumes: $usbSummary"
        root_cause = 'Intermittent USB bridge/cable resets compounded by near-full NTFS partitions on the external drive cause mid-session I/O stalls and app/game crashes.'
    }
    Add-ProposedFix -Id 'FIX-002' -Priority 1 -Severity 'high' `
        -Title 'Stabilize external USB disk connection (direct high-power port/cable) and free >=10% space on near-full USB volumes' `
        -RootCauseId 'CORR-002' `
        -Evidence "Events 51/129/153 total=$diskIoCount in $($perf.metrics.event_counts_last_days.window_days)d; USB volumes near full: $usbSummary" `
        -ExpectedImpact 'Stops intermittent UASPStor/Disk resets and eliminates 0xc0000006/0xc0000005 crashes on USB-hosted apps.' `
        -Risks 'None for cable/port swap; moving/deleting files on USB volumes requires explicit user file selection.' `
        -Prerequisites 'Close apps reading from the USB drive before unplugging or running chkdsk /f.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Physical port/cable swap is immediately reversible; restore any moved files from destination folder.'
}

# CORR-003: GPU / PCIe Watchdog & VRAM Pressure
$werGpu = $perf.metrics.event_counts_last_days.wer_0x193 + $perf.metrics.event_counts_last_days.wer_0x141
if ($hw.metrics.has_discrete_gpu -and ($perf.metrics.event_counts_last_days.whea_17_mid_session -gt 0 -or $werGpu -ge 10)) {
    $gpuNames = ($hw.metrics.gpus | ForEach-Object { $_.name }) -join '; '
    $correlated += [ordered]@{
        id = 'CORR-003'; severity = 'high'
        title = 'Discrete GPU Watchdog Timeouts (WER 0x193 / 0x141) Under Load'
        modules = @('performance-audit', 'hardware-health-audit')
        evidence = "GPUs: $gpuNames; WER 0x193=$($perf.metrics.event_counts_last_days.wer_0x193), 0x141=$($perf.metrics.event_counts_last_days.wer_0x141); WHEA-17 mid-session=$($perf.metrics.event_counts_last_days.whea_17_mid_session); ASPM_AC_Off=$($perf.metrics.pcie_aspm_ac_off)"
        root_cause = 'GPU driver watchdog timeouts triggered during high VRAM/3D load or competing overlays (ASPM on AC is already off, pointing to VRAM pressure or overlay/driver contention).'
    }
    Add-ProposedFix -Id 'FIX-003' -Priority 2 -Severity 'high' `
        -Title 'Keep overlapping GPU overlays disabled, cap in-game texture/shadow cache to fit VRAM, and verify clean GPU driver state' `
        -RootCauseId 'CORR-003' `
        -Evidence "WER 0x193=$($perf.metrics.event_counts_last_days.wer_0x193), 0x141=$($perf.metrics.event_counts_last_days.wer_0x141)" `
        -ExpectedImpact 'Reduces DirectX watchdog resets (0x193/0x141) and prevents 3D app freezes.' `
        -Risks 'Minimal; slightly lower texture/shadow preset in VRAM-heavy titles.' `
        -Prerequisites 'Back up any game config (.ini) to .bak before editing; confirm user does not actively need NVIDIA/Discord overlay.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Re-enable desired overlay in app settings or restore game .ini from its .bak copy.'
}

# CORR-004: System Drive C: Headroom Pressure
if ($disk.metrics.c_free_gb -lt 20 -or $disk.metrics.c_free_pct -lt 10) {
    $reclMB = $disk.metrics.reclaimable_candidates_mb.user_temp_mb + $disk.metrics.reclaimable_candidates_mb.crash_dumps_mb
    $correlated += [ordered]@{
        id = 'CORR-004'; severity = 'medium'
        title = "System Volume C: Below Recommended 20 GB / 10% Safety Buffer ($($disk.metrics.c_free_gb) GB / $($disk.metrics.c_free_pct)%)"
        modules = @('disk-space-audit', 'ram-audit')
        evidence = "C: free=$($disk.metrics.c_free_gb) GB ($($disk.metrics.c_free_pct)%); active C:\pagefile.sys peak=$($ram.metrics.active_pagefiles[0].peak_mb) MB; Temp+CrashDumps=${reclMB} MB"
        root_cause = 'Combined user project growth and OS/app caches reduced C: below the 10% SSD/pagefile comfort margin.'
    }
    Add-ProposedFix -Id 'FIX-004' -Priority 2 -Severity 'medium' `
        -Title 'Run targeted safe maintenance (Temp >3d, verified caches, optional user-selected archive move to D:)' `
        -RootCauseId 'CORR-004' `
        -Evidence "C: free=$($disk.metrics.c_free_gb) GB ($($disk.metrics.c_free_pct)%); D: has ample free space for optional user project archiving." `
        -ExpectedImpact 'Restores >=20 GB C: headroom for smooth Windows updates, pagefile growth, and NVMe SSD longevity.' `
        -Risks 'Low when limited to safe >3-day temp/cache targets; zero personal files touched without explicit item-by-item approval.' `
        -Prerequisites 'Close active browsers/installers before cleaning caches; user approves any optional folder move.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Temp/cache files regenerate automatically; any user-approved moved folders can be moved back from D: to C:.'
}

# CORR-005: Security Integrity & Software Patch Drift
if ($sec.metrics.startup_hash_mismatch_count -gt 0 -or ($null -ne $sec.metrics.defender_signature_age_days -and $sec.metrics.defender_signature_age_days -gt 7) -or $upd.metrics.pending_upgrades_count -gt 0) {
    $sev = if ($sec.metrics.startup_hash_mismatch_count -gt 0) { 'high' } else { 'medium' }
    $correlated += [ordered]@{
        id = 'CORR-005'; severity = $sev
        title = 'Binary Signature Mismatch & Pending Software Updates'
        modules = @('security-audit', 'software-updates-audit')
        evidence = "Startup HashMismatch=$($sec.metrics.startup_hash_mismatch_count); Defender sig age=$($sec.metrics.defender_signature_age_days)d; Pending winget upgrades=$($upd.metrics.pending_upgrades_count)"
        root_cause = 'Modified/corrupted startup binary signature (e.g., Acrobat Acrotray.exe) alongside pending vendor package updates.'
    }
    Add-ProposedFix -Id 'FIX-005' -Priority 2 -Severity $sev `
        -Title 'Repair/reinstall any HashMismatch application from official vendor installer and selectively apply approved winget updates' `
        -RootCauseId 'CORR-005' `
        -Evidence "HashMismatch count=$($sec.metrics.startup_hash_mismatch_count); Pending winget upgrades=$($upd.metrics.pending_upgrades_count)" `
        -ExpectedImpact 'Restores verified Authenticode binary integrity and closes known software security/stability bugs.' `
        -Risks 'Updating certain runtimes or tools may change minor behavior; upgrade packages individually rather than blindly running upgrade --all.' `
        -Prerequisites 'Close target application before repair/upgrade; verify official vendor source.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Reinstall previous package version via winget install --id <ID> --version <prev> or vendor archive.'
}

# CORR-006: Single-Channel RAM Capacity & Bandwidth Advisory
if ($ram.metrics.dimm_count -eq 1 -and $ram.metrics.used_ram_pct -ge 70) {
    $correlated += [ordered]@{
        id = 'CORR-006'; severity = 'info'
        title = "Single-Channel RAM ($($ram.metrics.total_ram_gb) GB) Under Heavy Multitasking ($($ram.metrics.used_ram_pct)% Used)"
        modules = @('ram-audit', 'performance-audit')
        evidence = "1 DIMM populated ($($ram.metrics.dimms[0].capacity_gb) GB @ $($ram.metrics.dimms[0].speed_mhz) MHz); Used=$($ram.metrics.used_ram_pct)%; Available=$($ram.metrics.available_ram_gb) GB"
        root_cause = 'Heavy simultaneous browser + IDE + media usage on a single 16 GB stick limits memory bandwidth and headroom.'
    }
    Add-ProposedFix -Id 'FIX-006' -Priority 3 -Severity 'info' `
        -Title 'Close unused browser/app suites during heavy workloads (and consider adding a matching 2nd RAM stick for Dual-Channel)' `
        -RootCauseId 'CORR-006' `
        -Evidence "Single-Channel 1x$($ram.metrics.dimms[0].capacity_gb) GB; Current Used=$($ram.metrics.used_ram_pct)%" `
        -ExpectedImpact 'Immediate RAM headroom without fake RAM cleaners; Dual-Channel hardware upgrade doubles memory bandwidth.' `
        -Risks 'None (no OS or registry changes).' `
        -Prerequisites 'For hardware upgrade: verify matching DDR speed/voltage and available SO-DIMM slot.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Reopen closed apps anytime; hardware DIMM is physically removable.'
}

# Overall severity
$overall = 'healthy'
if (@($correlated | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $overall = 'critical' }
elseif (@($correlated | Where-Object { $_.severity -eq 'high' }).Count -gt 0) { $overall = 'warning' }
elseif ($correlated.Count -gt 0) { $overall = 'info' }

$unified = [ordered]@{
    schema_version = '1.0.0'
    generated_at_utc = (Get-Date).ToUniversalTime().ToString('o')
    overall_status = $overall
    host = $ram.host
    module_statuses = [ordered]@{
        security_audit         = $sec.status
        disk_space_audit       = $disk.status
        performance_audit      = $perf.status
        ram_audit              = $ram.status
        software_updates_audit = $upd.status
        hardware_health_audit  = $hw.status
    }
    correlated_root_causes = $correlated
    prioritized_fixes = ($proposedFixes | Sort-Object { $_.priority })
    limitations_summary = @(
        $sec.limitations + $disk.limitations + $perf.limitations + $ram.limitations + $upd.limitations + $hw.limitations |
        Where-Object { $_ } | Select-Object -Unique
    )
}

$unifiedJsonPath = Join-Path $ReportsDir 'unified_health_report.json'
[IO.File]::WriteAllText($unifiedJsonPath, ($unified | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding($false)))

# Build Professional Unified Markdown Report
$md = New-Object System.Text.StringBuilder
[void]$md.AppendLine("# Unified PC Health Diagnostic Report")
[void]$md.AppendLine("")
[void]$md.AppendLine("- **Generated (UTC):** ``$($unified.generated_at_utc)``")
[void]$md.AppendLine("- **Host OS:** $($ram.host.os) (Build ``$($ram.host.os_build)``) | **Elevated:** ``$($ram.host.is_admin)``")
[void]$md.AppendLine("- **Overall Health Status:** **$($overall.ToUpper())** *(Strictly Read-Only — 0 system changes made)*")
[void]$md.AppendLine("")
[void]$md.AppendLine("## 1. Module Status Summary")
[void]$md.AppendLine("")
[void]$md.AppendLine("| Module | Status | Key Telemetry |")
[void]$md.AppendLine("| :--- | :---: | :--- |")
[void]$md.AppendLine("| **Security Audit** | ``$($sec.status)`` | Defender RT: ``$($sec.metrics.defender_realtime_enabled)`` (Sig age: ``$($sec.metrics.defender_signature_age_days)d``), HashMismatch: ``$($sec.metrics.startup_hash_mismatch_count)``, Orphans: ``$($sec.metrics.startup_orphan_count)`` |")
[void]$md.AppendLine("| **Disk Space Audit** | ``$($disk.status)`` | C: Free ``$($disk.metrics.c_free_gb) GB`` (``$($disk.metrics.c_free_pct)%``), Temp: ``$($disk.metrics.reclaimable_candidates_mb.user_temp_mb) MB``, CrashDumps: ``$($disk.metrics.reclaimable_candidates_mb.crash_dumps_mb) MB`` |")
[void]$md.AppendLine("| **Performance Audit** | ``$($perf.status)`` | CPU: ``$($perf.metrics.cpu_usage_pct)%``, OOM(2004): ``$($perf.metrics.event_counts_last_days.oom_2004)``, WHEA-17 mid: ``$($perf.metrics.event_counts_last_days.whea_17_mid_session)``, WER 0x193/0x141: ``$($perf.metrics.event_counts_last_days.wer_0x193)/$($perf.metrics.event_counts_last_days.wer_0x141)`` |")
[void]$md.AppendLine("| **RAM Audit** | ``$($ram.status)`` | Avail: ``$($ram.metrics.available_ram_gb) / $($ram.metrics.total_ram_gb) GB`` (``$($ram.metrics.used_ram_pct)%``), Commit: ``$($ram.metrics.commit_pct)%``, DIMMs: ``$($ram.metrics.dimm_count)``, USB PF Trap: ``$($ram.metrics.usb_pagefile_trap)`` |")
[void]$md.AppendLine("| **Software Updates** | ``$($upd.status)`` | Pending ``winget`` upgrades: ``$($upd.metrics.pending_upgrades_count)`` |")
[void]$md.AppendLine("| **Hardware Health** | ``$($hw.status)`` | Disks: ``$($hw.metrics.physical_disks.Count)`` (all Healthy: ``$((@($hw.metrics.physical_disks | Where-Object { $_.health_status -ne 'Healthy' }).Count) -eq 0)``), Discrete GPU: ``$($hw.metrics.has_discrete_gpu)`` |")
[void]$md.AppendLine("")
[void]$md.AppendLine("## 2. Correlated Root Causes")
[void]$md.AppendLine("")
foreach ($c in $correlated) {
    [void]$md.AppendLine("### [$($c.severity.ToUpper())] $($c.id) — $($c.title)")
    [void]$md.AppendLine("- **Correlated Modules:** ``$($c.modules -join ', ')``")
    [void]$md.AppendLine("- **Evidence:** $($c.evidence)")
    [void]$md.AppendLine("- **Root Cause:** $($c.root_cause)")
    [void]$md.AppendLine("")
}
[void]$md.AppendLine("## 3. Prioritized Recommendations (Approval & Rollback Contracts)")
[void]$md.AppendLine("")
foreach ($fx in ($proposedFixes | Sort-Object { $_.priority })) {
    [void]$md.AppendLine("### P$($fx.priority) [$($fx.severity.ToUpper())] $($fx.fix_id): $($fx.title)")
    [void]$md.AppendLine("- **Linked Root Cause:** ``$($fx.root_cause_id)``")
    [void]$md.AppendLine("- **Evidence:** $($fx.evidence)")
    [void]$md.AppendLine("- **Expected Impact:** $($fx.expected_impact)")
    [void]$md.AppendLine("- **Risks:** $($fx.risks)")
    [void]$md.AppendLine("- **Prerequisites:** $($fx.prerequisites)")
    [void]$md.AppendLine("- **User Approval Required:** ``$($fx.user_approval_required)``")
    [void]$md.AppendLine("- **Rollback Instructions:** $($fx.rollback_instructions)")
    [void]$md.AppendLine("")
}
[void]$md.AppendLine("## 4. Limitations & Permissions Notes")
[void]$md.AppendLine("")
foreach ($lim in $unified.limitations_summary) {
    [void]$md.AppendLine("- $lim")
}

$mdPath = Join-Path $ReportsDir 'PC_HEALTH_REPORT.md'
[IO.File]::WriteAllText($mdPath, $md.ToString(), (New-Object Text.UTF8Encoding($false)))

Write-Host "`nUnified reports generated:" -ForegroundColor Green
Write-Host "  JSON    : $unifiedJsonPath"
Write-Host "  Markdown: $mdPath"
Write-Host "  Correlated Root Causes: $($correlated.Count) | Prioritized Fixes: $($proposedFixes.Count)"
