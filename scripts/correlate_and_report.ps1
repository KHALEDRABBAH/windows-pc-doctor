<#
.SYNOPSIS
    Main Orchestrator (v2.1.0): Runs/ingests all 6 read-only audit JSONs, correlates
    cross-module root causes with strict anti-false-positive gates, surfaces standalone
    critical/high findings, and emits unified_health_report.json + PC_HEALTH_REPORT.md.
#>
[CmdletBinding()]
param(
    [switch]$RunAllModules,
    [switch]$DeepScan,
    [int]$EventWindowDays = 14,
    [int]$MaxAgeHours = 24,
    [string]$ReportsDir = (Join-Path (Split-Path -Parent $PSScriptRoot) 'reports')
)

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path $ReportsDir)) { New-Item -ItemType Directory -Path $ReportsDir -Force | Out-Null }

$runId = [guid]::NewGuid().ToString('N').Substring(0, 12)
$runStartUtc = (Get-Date).ToUniversalTime().AddSeconds(-2)
$failedModules = @()
$staleWarnings = @()

$moduleScripts = [ordered]@{
    'security-audit'         = Join-Path $root 'skills\security-audit\scripts\run_security_audit.ps1'
    'disk-space-audit'       = Join-Path $root 'skills\disk-space-audit\scripts\run_disk_space_audit.ps1'
    'performance-audit'      = Join-Path $root 'skills\performance-audit\scripts\run_performance_audit.ps1'
    'ram-audit'              = Join-Path $root 'skills\ram-audit\scripts\run_ram_audit.ps1'
    'software-updates-audit' = Join-Path $root 'skills\software-updates-audit\scripts\run_software_updates_audit.ps1'
    'hardware-health-audit'  = Join-Path $root 'skills\hardware-health-audit\scripts\run_hardware_health_audit.ps1'
}

if ($RunAllModules) {
    Write-Host "Running 6 independent read-only diagnostic modules (run_id=$runId)..." -ForegroundColor Cyan
    foreach ($kv in $moduleScripts.GetEnumerator()) {
        $finalFile = Join-Path $ReportsDir "$($kv.Key).json"
        $tmpFile   = Join-Path $ReportsDir "$($kv.Key).$runId.tmp.json"
        $global:LASTEXITCODE = 0
        if ($kv.Key -eq 'performance-audit') {
            & $kv.Value -Days $EventWindowDays -OutputPath $tmpFile | Out-Null
        } elseif ($kv.Key -eq 'disk-space-audit' -and $DeepScan) {
            & $kv.Value -DeepScan -OutputPath $tmpFile | Out-Null
        } else {
            & $kv.Value -OutputPath $tmpFile | Out-Null
        }
        $modExit = $LASTEXITCODE
        $freshOk = $false
        if ($modExit -eq 0 -and (Test-Path -LiteralPath $tmpFile)) {
            try {
                $chk = Get-Content -LiteralPath $tmpFile -Raw -Encoding UTF8 | ConvertFrom-Json
                $ts = [DateTimeOffset]::Parse([string]$chk.timestamp_utc).UtcDateTime
                if ($chk.module -eq $kv.Key -and $ts -ge $runStartUtc) { $freshOk = $true }
            } catch {}
        }
        if ($freshOk) {
            Move-Item -LiteralPath $tmpFile -Destination $finalFile -Force
            Write-Host ("  [OK]   {0,-24} -> {1}" -f $kv.Key, $finalFile) -ForegroundColor Green
        } else {
            $failedModules += $kv.Key
            Write-Host ("  [FAIL] {0,-24} (exit=$modExit; refusing to reuse stale report)" -f $kv.Key) -ForegroundColor Red
        }
    }
    if ($failedModules.Count -gt 0) {
        throw "Diagnostic run $runId aborted: module(s) failed or produced invalid/stale output: $($failedModules -join ', ')"
    }
}

# Load all 6 structured JSON reports with freshness validation
$data = [ordered]@{}
foreach ($name in $moduleScripts.Keys) {
    $path = Join-Path $ReportsDir "$name.json"
    if (-not (Test-Path $path)) { throw "Missing module output: $path (run with -RunAllModules)" }
    $obj = Get-Content $path -Raw -Encoding UTF8 | ConvertFrom-Json
    try {
        $ageHrs = [math]::Round(((Get-Date).ToUniversalTime() - [DateTimeOffset]::Parse([string]$obj.timestamp_utc).UtcDateTime).TotalHours, 1)
        if ($ageHrs -gt $MaxAgeHours) {
            $staleWarnings += "Module '$name' JSON is ${ageHrs}h old (exceeds MaxAgeHours=$MaxAgeHours); re-run with -RunAllModules for fresh telemetry."
        }
    } catch {}
    $data[$name] = $obj
}

$sec  = $data['security-audit']
$disk = $data['disk-space-audit']
$perf = $data['performance-audit']
$ram  = $data['ram-audit']
$upd  = $data['software-updates-audit']
$hw   = $data['hardware-health-audit']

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

# ==============================================================================
# CROSS-MODULE CORRELATION ENGINE (STRICT ANTI-FALSE-POSITIVE GATES)
# ==============================================================================

# CORR-001: Virtual Memory / Commit Ceiling Exhaustion
$noActivePF = (@($ram.metrics.active_pagefiles).Count -eq 0)
$oomCount   = [int]$perf.metrics.event_counts_last_days.oom_2004
$commitHigh = ($ram.metrics.commit_pct -ge 75)
$cTight     = ($null -ne $disk.metrics.c_free_gb -and $disk.metrics.c_free_gb -lt 15)

if ($ram.metrics.usb_pagefile_trap -or $noActivePF -or ($oomCount -gt 0 -and ($commitHigh -or $cTight))) {
    $correlated += [ordered]@{
        id = 'CORR-001'; severity = 'critical'; confidence = 'confirmed'
        title = 'Virtual Memory / Commit Ceiling Exhaustion'
        modules = @('ram-audit', 'disk-space-audit', 'performance-audit')
        evidence = "USB_Pagefile_Trap=$($ram.metrics.usb_pagefile_trap); ActivePagefiles=$(@($ram.metrics.active_pagefiles).Count); Commit=$($ram.metrics.commit_pct)%; C_Free=$($disk.metrics.c_free_gb) GB; OOM_2004=$oomCount"
        root_cause = 'Commit ceiling constrained by invalid/missing pagefile or severe C: expansion starvation.'
    }
    Add-ProposedFix -Id 'FIX-001' -Priority 1 -Severity 'critical' `
        -Title 'Configure active pagefile on internal NVMe/SATA drive with >=10 GB safety buffer' `
        -RootCauseId 'CORR-001' `
        -Evidence "USB_Trap=$($ram.metrics.usb_pagefile_trap), ActivePF=$(@($ram.metrics.active_pagefiles).Count), Commit=$($ram.metrics.commit_pct)%, OOM_2004=$oomCount" `
        -ExpectedImpact 'Eliminates Event 2004 silent app/game exits and stabilizes Commit Charge.' `
        -Risks 'Requires a reboot; over-allocating max pagefile near 0 GB free can starve the drive.' `
        -Prerequisites 'Administrator privileges; >=10 GB free space on target internal drive.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Re-open SystemPropertiesPerformance -> Virtual Memory and restore previous PagingFiles settings, then reboot.'
} elseif ($oomCount -gt 0) {
    $correlated += [ordered]@{
        id = 'CORR-001'; severity = 'info'; confidence = 'inconclusive'
        title = 'Historical OOM Events Detected (Current Pagefile & Commit Healthy)'
        modules = @('ram-audit', 'performance-audit')
        evidence = "Past OOM_2004=$oomCount, but USB_Trap=False, ActivePF=$(@($ram.metrics.active_pagefiles).Count), Commit=$($ram.metrics.commit_pct)%"
        root_cause = 'Insufficient evidence to blame current pagefile configuration; past OOM may have been caused by a transient workload spike or already-resolved fix.'
    }
}

# CORR-002: External USB Bus / Storage Instability (requires USB-attributed disk events!)
$diskIoCount = [int]$perf.metrics.event_counts_last_days.disk_51 + [int]$perf.metrics.event_counts_last_days.disk_129 + [int]$perf.metrics.event_counts_last_days.disk_153
$usbDiskEv   = if ($null -ne $perf.metrics.event_counts_last_days.PSObject.Properties['usb_attributed_disk_events']) {
    [int]$perf.metrics.event_counts_last_days.usb_attributed_disk_events
} else { 0 }
$lowUsbVols  = @($disk.metrics.volumes | Where-Object { $_.bus_type -eq 'USB' -and ($_.free_pct -lt 5 -or $_.free_gb -lt 5) })

if ($hw.metrics.has_external_usb_disk -and $usbDiskEv -gt 0) {
    $usbSummary = if ($lowUsbVols.Count -gt 0) { ($lowUsbVols | ForEach-Object { "$($_.drive) $($_.free_gb)GB/$($_.free_pct)%" }) -join ', ' } else { 'none <5%' }
    $correlated += [ordered]@{
        id = 'CORR-002'; severity = 'high'; confidence = 'likely'
        title = 'External USB Storage Bus Instability'
        modules = @('hardware-health-audit', 'disk-space-audit', 'performance-audit')
        evidence = "USB-attributed Disk/UASPStor events=$usbDiskEv (total 51/129/153=$diskIoCount); USB_Suspend_AC_Off=$($perf.metrics.usb_selective_suspend_ac_off); Near-full USB volumes: $usbSummary"
        root_cause = 'USB storage resets detected on external disk (root cause may be USB cable, port power, USB bridge chip, or drive; Event Logs alone cannot isolate cable vs bridge).'
    }
    Add-ProposedFix -Id 'FIX-002' -Priority 1 -Severity 'high' `
        -Title 'Stabilize external USB disk connection (direct high-power port/cable) and free >=10% space on near-full USB volumes' `
        -RootCauseId 'CORR-002' `
        -Evidence "USB-attributed resets=$usbDiskEv in $($perf.metrics.event_counts_last_days.window_days)d; Near-full USB volumes: $usbSummary" `
        -ExpectedImpact 'Stops intermittent UASPStor/Disk resets and eliminates 0xc0000006/0xc0000005 crashes on USB-hosted apps.' `
        -Risks 'None for cable/port swap; moving/deleting files on USB volumes requires explicit user file selection.' `
        -Prerequisites 'Close apps reading from the USB drive before unplugging or running chkdsk /f.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Physical port/cable swap is immediately reversible; restore any moved files from destination folder.'
} elseif ($diskIoCount -gt 0) {
    $correlated += [ordered]@{
        id = 'CORR-002'; severity = 'medium'; confidence = 'inconclusive'
        title = 'Storage I/O Resets Detected (Target Bus Unconfirmed)'
        modules = @('hardware-health-audit', 'performance-audit')
        evidence = "Disk Events 51/129/153 total=$diskIoCount, but USB-attributed count=0"
        root_cause = 'Storage I/O retries occurred, but Event Log details did not conclusively map them to an external USB disk; inspect Event Viewer System log messages before replacing cables.'
    }
}

# CORR-003: Discrete GPU / PCIe Watchdog Pressure (current-boot WHEA-17 fixed!)
$werGpu = [int]$perf.metrics.event_counts_last_days.wer_0x193 + [int]$perf.metrics.event_counts_last_days.wer_0x141
$wheaMid = [int]$perf.metrics.event_counts_last_days.whea_17_mid_session
if ($hw.metrics.has_discrete_gpu -and ($wheaMid -gt 0 -or $werGpu -ge 10)) {
    $gpuNames = ($hw.metrics.gpus | ForEach-Object { $_.name }) -join '; '
    $conf = 'likely'
    $correlated += [ordered]@{
        id = 'CORR-003'; severity = 'high'; confidence = $conf
        title = 'Discrete GPU Watchdog Timeouts (WER 0x193 / 0x141) or Mid-Session PCIe Faults'
        modules = @('performance-audit', 'hardware-health-audit')
        evidence = "GPUs: $gpuNames; WER 0x193=$($perf.metrics.event_counts_last_days.wer_0x193), 0x141=$($perf.metrics.event_counts_last_days.wer_0x141); Current-boot WHEA-17 mid-session=$wheaMid; ASPM_AC_Off=$($perf.metrics.pcie_aspm_ac_off)"
        root_cause = if (-not $perf.metrics.pcie_aspm_ac_off -and $wheaMid -gt 0) { 'Mid-session WHEA-17 faults coincide with active PCIe ASPM on AC (verify by disabling ASPM on AC and re-measuring).' } else { 'GPU watchdog timeouts under high VRAM/3D load or competing overlays (ASPM on AC is already off).' }
    }
    Add-ProposedFix -Id 'FIX-003' -Priority 2 -Severity 'high' `
        -Title 'Keep overlapping GPU overlays disabled, cap in-game texture/shadow cache to fit VRAM, and verify PCIe ASPM=Off on AC' `
        -RootCauseId 'CORR-003' `
        -Evidence "WER 0x193=$($perf.metrics.event_counts_last_days.wer_0x193), 0x141=$($perf.metrics.event_counts_last_days.wer_0x141), WHEA-17 mid-session=$wheaMid" `
        -ExpectedImpact 'Reduces DirectX watchdog resets (0x193/0x141) and prevents 3D app freezes.' `
        -Risks 'Minimal; slightly lower texture/shadow preset in VRAM-heavy titles.' `
        -Prerequisites 'Back up any game config (.ini) to .bak before editing; confirm user does not actively need NVIDIA/Discord overlay.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Re-enable desired overlay in app settings or restore game .ini from its .bak copy.'
}

# CORR-004: System Drive C: Pressure (checks actual CrashDumps/Temp thresholds & secondary internal drive availability!)
$tempMB  = [double]$disk.metrics.reclaimable_candidates_mb.user_temp_mb
$dumpsMB = [double]$disk.metrics.reclaimable_candidates_mb.crash_dumps_mb
$altInternal = @($disk.metrics.volumes | Where-Object { $_.drive -ne 'C:' -and $_.bus_type -ne 'USB' -and $_.free_gb -ge 20 })
if ($null -ne $disk.metrics.c_free_gb -and ($disk.metrics.c_free_gb -lt 20 -or $disk.metrics.c_free_pct -lt 10)) {
    $isCrashLoop = ($dumpsMB -ge 500 -or $tempMB -ge 1024)
    $altHint = if ($altInternal.Count -gt 0) { "Secondary internal drive available: $($altInternal[0].drive) ($($altInternal[0].free_gb) GB free)." } else { 'No secondary internal drive with >=20 GB free detected.' }
    $correlated += [ordered]@{
        id = 'CORR-004'; severity = 'medium'; confidence = 'confirmed'
        title = if ($isCrashLoop) { "Crash/Temp-Induced C: Pressure ($($disk.metrics.c_free_gb) GB / $($disk.metrics.c_free_pct)%)" } else { "System Volume C: Below 20 GB / 10% Safety Buffer ($($disk.metrics.c_free_gb) GB / $($disk.metrics.c_free_pct)%)" }
        modules = @('disk-space-audit', 'ram-audit')
        evidence = "C: free=$($disk.metrics.c_free_gb) GB ($($disk.metrics.c_free_pct)%); Temp=${tempMB} MB; CrashDumps=${dumpsMB} MB; $altHint"
        root_cause = if ($isCrashLoop) { 'Accumulated CrashDumps/Temp files are actively shrinking C: headroom.' } else { 'User data and installed apps reduced C: below the 10% SSD/pagefile comfort margin (Temp/CrashDumps are already small).' }
    }
    $fixTitle = if ($isCrashLoop) { 'Clean verified >3-day Temp and old CrashDumps to restore C: headroom' } elseif ($altInternal.Count -gt 0) { "Review large user folders on C: and optionally archive selected items to $($altInternal[0].drive)" } else { 'Audit large user/app folders on C: with -DeepScan and remove only user-approved items' }
    Add-ProposedFix -Id 'FIX-004' -Priority 2 -Severity 'medium' `
        -Title $fixTitle `
        -RootCauseId 'CORR-004' `
        -Evidence "C: free=$($disk.metrics.c_free_gb) GB ($($disk.metrics.c_free_pct)%); Temp=${tempMB} MB; CrashDumps=${dumpsMB} MB; $altHint" `
        -ExpectedImpact 'Restores >=20 GB C: headroom for smooth Windows updates, pagefile growth, and NVMe SSD longevity.' `
        -Risks 'Low when limited to safe >3-day temp/cache targets; zero personal files touched without explicit item-by-item approval.' `
        -Prerequisites 'Close active browsers/installers before cleaning caches; explicit user confirmation required for any folder move.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Temp/cache files regenerate automatically; any user-approved moved folders can be moved back to their original location.'
}

# CORR-005: Security Integrity + Matching Vendor Package Update (NO false correlation on unrelated packages!)
$hmItems = @()
if ($null -ne $sec.metrics.PSObject.Properties['startup_hash_mismatch_items']) {
    $hmItems = @($sec.metrics.startup_hash_mismatch_items)
}
$pendingUpgrades = @($upd.metrics.pending_upgrades)
$matchedPairs = @()
foreach ($hm in $hmItems) {
    $tokens = @($hm.name, $hm.product, $hm.company) | Where-Object { $_ } | ForEach-Object { ($_ -split '[^A-Za-z0-9]+') } | Where-Object { $_.Length -ge 4 -and $_ -notin @('Assistant','Helper','Update','Updater','Windows','System','Program','Files') } | Select-Object -Unique
    foreach ($pu in $pendingUpgrades) {
        $puHay = "$($pu.name) $($pu.id)"
        $hit = $tokens | Where-Object { $puHay -match [regex]::Escape($_) } | Select-Object -First 1
        if ($hit) {
            $matchedPairs += "$($hm.name) <-> $($pu.name) ($($pu.id): $($pu.installed_version)->$($pu.available_version))"
            break
        }
    }
}

if ($matchedPairs.Count -gt 0) {
    $correlated += [ordered]@{
        id = 'CORR-005'; severity = 'high'; confidence = 'confirmed'
        title = 'Startup Binary HashMismatch Matched to Pending Official Vendor Update'
        modules = @('security-audit', 'software-updates-audit')
        evidence = "Matched pair(s): $($matchedPairs -join '; ')"
        root_cause = 'A startup executable failing Authenticode verification corresponds directly to an outdated vendor package with an official update available.'
    }
    Add-ProposedFix -Id 'FIX-005' -Priority 2 -Severity 'high' `
        -Title 'Repair or upgrade the matched HashMismatch application from its official vendor package' `
        -RootCauseId 'CORR-005' `
        -Evidence ($matchedPairs -join '; ') `
        -ExpectedImpact 'Restores verified Authenticode binary integrity and closes known software security/stability bugs.' `
        -Risks 'Official upgrade may reset custom app plugins or prompt vendor sign-in; review before upgrading.' `
        -Prerequisites 'Close target application before repair/upgrade; verify official vendor source.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Reinstall previous package version via winget install --id <ID> --version <prev> or vendor installer archive.'
}

# CORR-006: Single-Channel RAM Under Heavy Multitasking (enforces ALL 3 documented criteria!)
$chMode = if ($null -ne $ram.metrics.PSObject.Properties['channel_mode']) { [string]$ram.metrics.channel_mode } else { 'unknown' }
$heavyCount = if ($null -ne $ram.metrics.PSObject.Properties['heavy_memory_suites_count']) { [int]$ram.metrics.heavy_memory_suites_count } else { @($ram.metrics.top_memory_suites | Where-Object { $_.ram_mb -ge 300 }).Count }

if ($chMode -eq 'single_channel_likely' -and $ram.metrics.used_ram_pct -ge 75 -and $heavyCount -ge 5) {
    $correlated += [ordered]@{
        id = 'CORR-006'; severity = 'info'; confidence = 'likely'
        title = "Likely Single-Channel RAM ($($ram.metrics.total_ram_gb) GB) Under Heavy Multitasking ($($ram.metrics.used_ram_pct)% Used, $heavyCount Heavy Suites)"
        modules = @('ram-audit', 'performance-audit')
        evidence = "channel_mode=$chMode (1/$($ram.metrics.total_ram_slots) slots); Used=$($ram.metrics.used_ram_pct)%; Heavy suites >=300MB=$heavyCount"
        root_cause = 'Heavy simultaneous multitasking across 5+ memory-intensive suites on a likely single-channel 1-DIMM board.'
    }
    Add-ProposedFix -Id 'FIX-006' -Priority 3 -Severity 'info' `
        -Title 'Close unused browser/app suites during heavy workloads (verify channel mode with CPU-Z before any RAM upgrade)' `
        -RootCauseId 'CORR-006' `
        -Evidence "channel_mode=$chMode; Used=$($ram.metrics.used_ram_pct)%; Heavy suites=$heavyCount" `
        -ExpectedImpact 'Immediate RAM headroom without fake RAM cleaners; adding a matching 2nd DIMM doubles bandwidth if single-channel is confirmed.' `
        -Risks 'None (no OS or registry changes).' `
        -Prerequisites 'Confirm actual channel mode & empty SO-DIMM slot via CPU-Z or service manual before purchasing RAM.' `
        -UserApprovalRequired $true `
        -RollbackInstructions 'Reopen closed apps anytime; hardware DIMM is physically removable.'
}

# ==============================================================================
# P0 FIX: SURFACE STANDALONE CRITICAL/HIGH MODULE FINDINGS & COMPUTE TRUE WORST STATUS
# ==============================================================================
$standaloneAlerts = @()
foreach ($mName in $data.Keys) {
    foreach ($f in @($data[$mName].findings)) {
        if ($f.severity -in @('critical', 'high')) {
            $standaloneAlerts += [ordered]@{
                module = $mName
                finding_id = $f.id
                severity = $f.severity
                title = $f.title
                evidence = $f.evidence
            }
            # Ensure critical security/hardware findings ALWAYS produce an actionable fix even with 0 correlations!
            if ($f.id -eq 'SEC-001') {
                Add-ProposedFix -Id 'FIX-SEC-001' -Priority 1 -Severity 'critical' `
                    -Title 'Re-enable Windows Defender Real-Time Protection immediately' `
                    -RootCauseId 'SEC-001' -Evidence $f.evidence `
                    -ExpectedImpact 'Restores active real-time malware protection.' `
                    -Risks 'None (restores OS security baseline).' `
                    -Prerequisites 'Administrator privileges or Windows Security UI.' `
                    -UserApprovalRequired $true `
                    -RollbackInstructions 'Can be toggled in Windows Security -> Virus & threat protection settings.'
            } elseif ($f.id -in @('HW-001', 'HW-SMART-FAIL')) {
                Add-ProposedFix -Id "FIX-$($f.id)" -Priority 1 -Severity 'critical' `
                    -Title 'Back up all data from unhealthy/SMART-failing physical disk immediately' `
                    -RootCauseId $f.id -Evidence $f.evidence `
                    -ExpectedImpact 'Prevents permanent data loss ahead of imminent drive failure.' `
                    -Risks 'Continuing heavy writes on a failing drive accelerates degradation.' `
                    -Prerequisites 'Healthy backup destination drive.' `
                    -UserApprovalRequired $true `
                    -RollbackInstructions 'Read-only backup copy does not alter original drive.'
            }
        }
    }
}

# Compute overall_status from WORST severity across ALL 6 modules + ALL findings + ALL correlations!
$rankMap = @{ 'healthy' = 0; 'info' = 1; 'low' = 1; 'medium' = 2; 'warning' = 2; 'high' = 2; 'critical' = 3 }
$maxRank = 0
foreach ($m in $data.Values) {
    $r = $rankMap[[string]$m.status]
    if ($r -gt $maxRank) { $maxRank = $r }
    foreach ($f in @($m.findings)) {
        $fr = $rankMap[[string]$f.severity]
        if ($fr -gt $maxRank) { $maxRank = $fr }
    }
}
foreach ($c in $correlated) {
    $cr = $rankMap[[string]$c.severity]
    if ($cr -gt $maxRank) { $maxRank = $cr }
}
$overall = switch ($maxRank) {
    3 { 'critical' }
    2 { 'warning' }
    1 { 'info' }
    default { 'healthy' }
}

$unified = [ordered]@{
    schema_version = '1.1.0'
    run_id = $runId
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
    standalone_critical_high_findings = $standaloneAlerts
    correlated_root_causes = $correlated
    prioritized_fixes = @($proposedFixes | Sort-Object { $_.priority })
    limitations_summary = @(
        $staleWarnings + $sec.limitations + $disk.limitations + $perf.limitations + $ram.limitations + $upd.limitations + $hw.limitations |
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
[void]$md.AppendLine("- **Overall Health Status:** **$($overall.ToUpper())** *(Worst severity across all 6 modules + correlations; 0 system changes made)*")
[void]$md.AppendLine("")
[void]$md.AppendLine("## 1. Module Status Summary")
[void]$md.AppendLine("")
[void]$md.AppendLine("| Module | Status | Key Telemetry |")
[void]$md.AppendLine("| :--- | :---: | :--- |")
[void]$md.AppendLine("| **Security Audit** | ``$($sec.status)`` | Defender RT: ``$($sec.metrics.defender_realtime_enabled)`` (Sig age: ``$($sec.metrics.defender_signature_age_days)d``), HashMismatch: ``$($sec.metrics.startup_hash_mismatch_count)``, Orphans: ``$($sec.metrics.startup_orphan_count)`` |")
[void]$md.AppendLine("| **Disk Space Audit** | ``$($disk.status)`` | C: Free ``$($disk.metrics.c_free_gb) GB`` (``$($disk.metrics.c_free_pct)%``), Temp: ``$($disk.metrics.reclaimable_candidates_mb.user_temp_mb) MB``, CrashDumps: ``$($disk.metrics.reclaimable_candidates_mb.crash_dumps_mb) MB`` |")
[void]$md.AppendLine("| **Performance Audit** | ``$($perf.status)`` | CPU: ``$($perf.metrics.cpu_usage_pct)%``, OOM(2004): ``$($perf.metrics.event_counts_last_days.oom_2004)``, WHEA-17 mid: ``$($perf.metrics.event_counts_last_days.whea_17_mid_session)``, WER 0x193/0x141: ``$($perf.metrics.event_counts_last_days.wer_0x193)/$($perf.metrics.event_counts_last_days.wer_0x141)`` |")
[void]$md.AppendLine("| **RAM Audit** | ``$($ram.status)`` | Avail: ``$($ram.metrics.available_ram_gb) / $($ram.metrics.total_ram_gb) GB`` (``$($ram.metrics.used_ram_pct)%``), Commit: ``$($ram.metrics.commit_pct)%``, Channel: ``$chMode``, USB PF Trap: ``$($ram.metrics.usb_pagefile_trap)`` |")
[void]$md.AppendLine("| **Software Updates** | ``$($upd.status)`` | Pending ``winget`` upgrades: ``$($upd.metrics.pending_upgrades_count)`` |")
[void]$md.AppendLine("| **Hardware Health** | ``$($hw.status)`` | Disks: ``$(@($hw.metrics.physical_disks).Count)`` (all Healthy: ``$((@($hw.metrics.physical_disks | Where-Object { $_.health_status -ne 'Healthy' }).Count) -eq 0)``), Discrete GPU: ``$($hw.metrics.has_discrete_gpu)`` |")
[void]$md.AppendLine("")
[void]$md.AppendLine("## 2. Correlated Root Causes")
[void]$md.AppendLine("")
if ($correlated.Count -eq 0) {
    [void]$md.AppendLine("_No cross-module correlated root causes triggered._")
    [void]$md.AppendLine("")
} else {
    foreach ($c in $correlated) {
        [void]$md.AppendLine("### [$($c.severity.ToUpper()) | confidence: $($c.confidence)] $($c.id) - $($c.title)")
        [void]$md.AppendLine("- **Correlated Modules:** ``$($c.modules -join ', ')``")
        [void]$md.AppendLine("- **Evidence:** $($c.evidence)")
        [void]$md.AppendLine("- **Root Cause:** $($c.root_cause)")
        [void]$md.AppendLine("")
    }
}
if ($standaloneAlerts.Count -gt 0) {
    [void]$md.AppendLine("## 3. Standalone High/Critical Module Findings")
    [void]$md.AppendLine("")
    foreach ($sa in $standaloneAlerts) {
        [void]$md.AppendLine("- **[$($sa.severity.ToUpper())] ``$($sa.finding_id)`` ($($sa.module)):** $($sa.title) - _$($sa.evidence)_")
    }
    [void]$md.AppendLine("")
}
[void]$md.AppendLine("## 4. Prioritized Recommendations (Approval & Rollback Contracts)")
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
[void]$md.AppendLine("## 5. Limitations & Permissions Notes")
[void]$md.AppendLine("")
foreach ($lim in $unified.limitations_summary) {
    [void]$md.AppendLine("- $lim")
}

$mdPath = Join-Path $ReportsDir 'PC_HEALTH_REPORT.md'
[IO.File]::WriteAllText($mdPath, $md.ToString(), (New-Object Text.UTF8Encoding($false)))

Write-Host "`nUnified reports generated (overall_status=$overall):" -ForegroundColor Green
Write-Host "  JSON    : $unifiedJsonPath"
Write-Host "  Markdown: $mdPath"
Write-Host "  Correlated: $($correlated.Count) | Standalone High/Crit: $($standaloneAlerts.Count) | Fixes: $($proposedFixes.Count)"
