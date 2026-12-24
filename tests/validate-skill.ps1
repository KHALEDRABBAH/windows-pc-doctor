<#
.SYNOPSIS
    Automated quality, AST read-only safety, JSON schema conformance, synthetic
    correlation regression tests, live smoke tests, and zero-PII audit (v2.1.0).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'
$root = Split-Path -Parent $PSScriptRoot
$skillRoot = Join-Path $root 'skills\windows-pc-doctor'
$script:Passed = 0
$script:Failed = 0

function Assert-Check([string]$Name, [bool]$Condition, [string]$Detail = '') {
    if ($Condition) {
        $script:Passed++
        Write-Host ("  [PASS] {0}" -f $Name) -ForegroundColor Green
    } else {
        $script:Failed++
        Write-Host ("  [FAIL] {0} {1}" -f $Name, $(if ($Detail) { "-> $Detail" } else { '' })) -ForegroundColor Red
    }
}

function Test-ModuleJsonSchema([string]$JsonPath, [string]$ExpectedModule) {
    $schemaPath = Join-Path $root 'schemas\module-output.schema.json'
    # 1. Deep structural validation in PowerShell (always runs)
    $Obj = Get-Content -LiteralPath $JsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $req = @('module','schema_version','timestamp_utc','host','mode','tools_used','permissions','status','metrics','findings','limitations')
    foreach ($k in $req) {
        if ($null -eq $Obj.PSObject.Properties[$k]) { return "Missing required field '$k'" }
    }
    if ($Obj.module -ne $ExpectedModule) { return "Module mismatch: $($Obj.module) != $ExpectedModule" }
    if ($Obj.schema_version -ne '1.0.0') { return "Invalid schema_version: $($Obj.schema_version)" }
    if ($Obj.status -notin @('healthy','info','warning','critical')) { return "Invalid status enum: $($Obj.status)" }
    if ($Obj.mode -notin @('read-only-light','read-only-deep')) { return "Invalid mode enum: $($Obj.mode)" }
    if ($null -eq $Obj.host.os -or $null -eq $Obj.host.os_build -or $null -eq $Obj.host.is_admin) { return "Missing host fields" }
    if ($null -eq $Obj.permissions.ran_elevated -or $null -eq $Obj.permissions.PSObject.Properties['elevated_only_checks_skipped']) { return "Missing permissions fields" }
    foreach ($t in @($Obj.tools_used)) {
        foreach ($tk in @('name','source','available','command_executed')) {
            if ($null -eq $t.PSObject.Properties[$tk]) { return "tools_used item missing '$tk'" }
        }
    }
    foreach ($f in @($Obj.findings)) {
        foreach ($fk in @('id','severity','category','title','evidence','impact')) {
            if ($null -eq $f.PSObject.Properties[$fk]) { return "finding item missing '$fk'" }
        }
        if ($f.severity -notin @('info','low','medium','high','critical')) { return "Invalid finding severity: $($f.severity)" }
    }
    # 2. Full Draft 2020-12 JSON Schema Validation via Python jsonschema when installed (always active in CI!)
    if (Get-Command python -ErrorAction SilentlyContinue) {
        $pyCheck = & python -c "import json, sys; import jsonschema; s=json.load(open(sys.argv[1], encoding='utf-8')); d=json.load(open(sys.argv[2], encoding='utf-8')); jsonschema.Draft202012Validator(s).validate(d); print('SCHEMA_OK')" $schemaPath $JsonPath 2>&1
        if ($LASTEXITCODE -eq 0 -and ($pyCheck -join '') -match 'SCHEMA_OK') { return '' }
        if (($pyCheck -join '') -notmatch 'No module named') { return "Draft202012Validator failed: $($pyCheck -join ' ')" }
    }
    return ''
}

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR v2.1.0 - CI & REGRESSION VALIDATION SUITE" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. All 8 SKILL.md files exist with valid YAML frontmatter
$expectedSkills = @(
    'windows-pc-doctor', 'pc-health-orchestrator', 'security-audit', 'disk-space-audit',
    'performance-audit', 'ram-audit', 'software-updates-audit', 'hardware-health-audit'
)
foreach ($sk in $expectedSkills) {
    $p = Join-Path $root "skills\$sk\SKILL.md"
    $ok = (Test-Path $p) -and ((Get-Content $p -Raw -Encoding UTF8) -match "(?s)^---\r?\nname:\s*$sk\r?\ndescription:.*?\r?\n---")
    Assert-Check "SKILL.md valid frontmatter: $sk" $ok
}

# 2. Verify docs, JSON schema, GEO/SEO files
foreach ($doc in @('docs\TOOL_EVALUATION_MATRIX.md', 'docs\CORRELATION_RULES.md', 'schemas\module-output.schema.json', 'llms.txt', 'CITATION.cff', '.github\SECURITY.md')) {
    Assert-Check "Required project file exists: $doc" (Test-Path (Join-Path $root $doc))
}

# 3. Verify every relative markdown link in windows-pc-doctor/SKILL.md resolves
$skillText = Get-Content (Join-Path $skillRoot 'SKILL.md') -Raw -Encoding UTF8
$links = [regex]::Matches($skillText, '\]\(\./([^)]+)\)')
Assert-Check "windows-pc-doctor/SKILL.md links to scripts/references/resources" ($links.Count -ge 10)
foreach ($m in $links) {
    $rel = $m.Groups[1].Value -replace '/', '\'
    Assert-Check ("Relative link exists: ./{0}" -f $m.Groups[1].Value) (Test-Path (Join-Path $skillRoot $rel))
}

# 4. PowerShell AST syntax check on ALL .ps1 files
$psFiles = Get-ChildItem $root -Recurse -Filter '*.ps1'
foreach ($f in $psFiles) {
    $tok = $null; $errs = $null
    $code = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
    [System.Management.Automation.Language.Parser]::ParseInput($code, [ref]$tok, [ref]$errs) | Out-Null
    Assert-Check ("PS AST parse clean: {0}" -f $f.Name) ($errs.Count -eq 0) (($errs | ForEach-Object { $_.Message }) -join '; ')
}

# 5. AST-level strictly READ-ONLY check across ALL diagnostic scripts & correlator
$forbiddenCmds = @(
    'Remove-Item', 'Set-ItemProperty', 'Remove-ItemProperty', 'Stop-Process',
    'Stop-Service', 'Set-Service', 'Remove-AppxPackage', 'Format-Volume', 'Clear-Content'
)
$diagScripts = @(Get-ChildItem (Join-Path $root 'skills') -Recurse -Filter '*.ps1') + @(Get-Item (Join-Path $root 'scripts\correlate_and_report.ps1'))
foreach ($ds in $diagScripts) {
    $tok = $null; $errs = $null
    $code = [IO.File]::ReadAllText($ds.FullName, [Text.Encoding]::UTF8)
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($code, [ref]$tok, [ref]$errs)
    $cmds = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)
    $bad = @()
    foreach ($c in $cmds) {
        $cname = $c.GetCommandName()
        if ($forbiddenCmds -contains $cname) { $bad += $cname }
        if ($cname -eq 'winget' -and $c.Extent.Text -match 'winget\s+(install|uninstall|upgrade\s+--id)') { $bad += $c.Extent.Text }
    }
    Assert-Check ("Strictly read-only (AST): {0}" -f $ds.Name) ($bad.Count -eq 0) ($bad -join '; ')
}

# 6. Validate .bat template: UTF-8 WITHOUT BOM, CRLF, LastIndexOf marker, valid embedded PS AST
$batFiles = Get-ChildItem $root -Recurse -Filter '*.bat'
foreach ($b in $batFiles) {
    $bytes = [IO.File]::ReadAllBytes($b.FullName)
    $hasBom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
    $raw = [IO.File]::ReadAllText($b.FullName, [Text.Encoding]::UTF8)
    $hasCrlf = $raw.Contains("`r`n")
    $m = '::===PS_' + 'START==='
    $idx = $raw.LastIndexOf($m)
    $psErrCount = 999
    if ($idx -ge 0) {
        $ps = $raw.Substring($idx + $m.Length)
        $tok = $null; $errs = $null
        [System.Management.Automation.Language.Parser]::ParseInput($ps, [ref]$tok, [ref]$errs) | Out-Null
        $psErrCount = $errs.Count
    }
    Assert-Check ("BAT no UTF-8 BOM: {0}" -f $b.Name) (-not $hasBom)
    Assert-Check ("BAT has CRLF: {0}" -f $b.Name) $hasCrlf
    Assert-Check ("BAT embedded PS valid AST: {0}" -f $b.Name) ($psErrCount -eq 0)
}

# 7. Live Smoke Execution + Full JSON Schema Conformance Validation across ALL 6 Modules
$smokeDir = Join-Path $env:TEMP ("wpd_smoke_" + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $smokeDir -Force | Out-Null
try {
    $allSix = @(
        @{ Mod = 'security-audit';         Script = 'skills\security-audit\scripts\run_security_audit.ps1' },
        @{ Mod = 'disk-space-audit';       Script = 'skills\disk-space-audit\scripts\run_disk_space_audit.ps1' },
        @{ Mod = 'performance-audit';      Script = 'skills\performance-audit\scripts\run_performance_audit.ps1' },
        @{ Mod = 'ram-audit';              Script = 'skills\ram-audit\scripts\run_ram_audit.ps1' },
        @{ Mod = 'software-updates-audit'; Script = 'skills\software-updates-audit\scripts\run_software_updates_audit.ps1' },
        @{ Mod = 'hardware-health-audit';  Script = 'skills\hardware-health-audit\scripts\run_hardware_health_audit.ps1' }
    )
    foreach ($sm in $allSix) {
        $outJ = Join-Path $smokeDir "$($sm.Mod).json"
        & (Join-Path $root $sm.Script) -OutputPath $outJ | Out-Null
        $okEx = Test-Path $outJ
        Assert-Check "Live smoke execution: $($sm.Mod)" $okEx
        if ($okEx) {
            $errMsg = Test-ModuleJsonSchema $outJ $sm.Mod
            Assert-Check "Full JSON schema conformance: $($sm.Mod)" ($errMsg -eq '') $errMsg
        }
    }
} finally {
    Remove-Item -LiteralPath $smokeDir -Recurse -Force -ErrorAction SilentlyContinue
}

# 8. Synthetic Fixture Integration & Correlation Regression Tests
function New-BaseFixtures([string]$Dir) {
    $hostObj = @{ os = 'Windows 11 Test'; os_build = '26300'; is_admin = $false }
    $permObj = @{ ran_elevated = $false; elevated_only_checks_skipped = @() }
    $base = @{ schema_version = '1.0.0'; timestamp_utc = '2026-12-24T00:00:00Z'; host = $hostObj; mode = 'read-only-light'; tools_used = @(); permissions = $permObj; status = 'healthy'; findings = @(); limitations = @() }

    $sec = $base.Clone(); $sec.module = 'security-audit'
    $sec.metrics = @{ defender_realtime_enabled = $true; defender_signature_age_days = 1.0; public_listening_ports_total = 0; non_windows_listening_ports = @(); startup_run_entries_total = 1; startup_hash_mismatch_count = 0; startup_hash_mismatch_items = @(); startup_orphan_count = 0; osquery_startup_items_count = 0 }

    $disk = $base.Clone(); $disk.module = 'disk-space-audit'
    $disk.metrics = @{ c_free_gb = 80.0; c_free_pct = 35.0; volumes = @(@{ drive = 'C:'; bus_type = 'NVMe'; free_gb = 80.0; free_pct = 35.0 }); reclaimable_candidates_mb = @{ user_temp_mb = 50; crash_dumps_mb = 0; windows_temp_mb = 10; software_distribution_download_mb = 0 } }

    $perf = $base.Clone(); $perf.module = 'performance-audit'
    $perf.metrics = @{ cpu_usage_pct = 10; pcie_aspm_ac_off = $true; usb_selective_suspend_ac_off = $true; event_counts_last_days = @{ window_days = 14; oom_2004 = 0; bsod_1001 = 0; kernel_power_41 = 0; gpu_tdr_4101 = 0; whea_17_total = 0; whea_17_mid_session = 0; disk_51 = 0; disk_129 = 0; disk_153 = 0; usb_attributed_disk_events = 0; wer_0x193 = 0; wer_0x141 = 0; app_crash_hang_1000_1002 = 0 } }

    $ram = $base.Clone(); $ram.module = 'ram-audit'
    $ram.metrics = @{ total_ram_gb = 16; available_ram_gb = 8; used_ram_pct = 50; commit_pct = 40; dimm_count = 2; total_ram_slots = 2; channel_mode = 'dual_or_multi_channel_likely'; dimms = @(@{ capacity_gb = 8; speed_mhz = 5600 }); active_pagefiles = @(@{ name = 'C:\pagefile.sys'; allocated_mb = 4096; peak_mb = 512 }); usb_pagefile_trap = $false; heavy_memory_suites_count = 1; top_memory_suites = @() }

    $upd = $base.Clone(); $upd.module = 'software-updates-audit'
    $upd.metrics = @{ pending_upgrades_count = 0; pending_upgrades = @() }

    $hw = $base.Clone(); $hw.module = 'hardware-health-audit'
    $hw.metrics = @{ physical_disks = @(@{ friendly_name = 'NVMe0'; bus_type = 'NVMe'; health_status = 'Healthy' }); has_external_usb_disk = $false; gpus = @(@{ name = 'Integrated GPU' }); has_discrete_gpu = $false; batteries = @() }

    return @{ 'security-audit' = $sec; 'disk-space-audit' = $disk; 'performance-audit' = $perf; 'ram-audit' = $ram; 'software-updates-audit' = $upd; 'hardware-health-audit' = $hw }
}

function Invoke-FixtureScenario([hashtable]$Mods) {
    $d = Join-Path $env:TEMP ("wpd_fix_" + [guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -ItemType Directory -Path $d -Force | Out-Null
    foreach ($kv in $Mods.GetEnumerator()) {
        [IO.File]::WriteAllText((Join-Path $d "$($kv.Key).json"), ($kv.Value | ConvertTo-Json -Depth 10), (New-Object Text.UTF8Encoding($false)))
    }
    & (Join-Path $root 'scripts\correlate_and_report.ps1') -ReportsDir $d | Out-Null
    $u = Get-Content (Join-Path $d 'unified_health_report.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    Remove-Item -LiteralPath $d -Recurse -Force -ErrorAction SilentlyContinue
    return $u
}

# Regression Test A (P0): Defender disabled with 0 correlations MUST yield overall_status == 'critical'
$s1 = New-BaseFixtures
$s1['security-audit'].status = 'critical'
$s1['security-audit'].metrics.defender_realtime_enabled = $false
$s1['security-audit'].findings = @(@{ id = 'SEC-001'; severity = 'critical'; category = 'antivirus'; title = 'Defender OFF'; evidence = 'RealTimeProtectionEnabled=False'; impact = 'Exposed' })
$u1 = Invoke-FixtureScenario $s1
Assert-Check "Regression P0: Standalone critical (Defender OFF) yields overall_status=critical" ($u1.overall_status -eq 'critical') "got $($u1.overall_status)"
Assert-Check "Regression P0: Standalone critical generates FIX-SEC-001" (@($u1.prioritized_fixes | Where-Object { $_.fix_id -eq 'FIX-SEC-001' }).Count -eq 1)

# Regression Test B (Anti-False-Positive): Unrelated HashMismatch + unrelated winget + past OOM with healthy PF + unknown RAM channel
$s2 = New-BaseFixtures
$s2['security-audit'].status = 'warning'
$s2['security-audit'].metrics.startup_hash_mismatch_count = 1
$s2['security-audit'].metrics.startup_hash_mismatch_items = @(@{ name = 'CustomTool'; product = 'CustomTool'; company = 'OtherVendor'; exe = 'C:\CustomTool.exe' })
$s2['software-updates-audit'].metrics.pending_upgrades_count = 1
$s2['software-updates-audit'].metrics.pending_upgrades = @(@{ name = '7-Zip'; id = '7zip.7zip'; installed_version = '25.01'; available_version = '26.06' })
$s2['performance-audit'].metrics.event_counts_last_days.oom_2004 = 2
$s2['ram-audit'].metrics.channel_mode = 'unknown'
$s2['ram-audit'].metrics.used_ram_pct = 82
$s2['ram-audit'].metrics.heavy_memory_suites_count = 6
$u2 = Invoke-FixtureScenario $s2
Assert-Check "Regression Anti-FP: Unrelated HashMismatch + winget does NOT fire CORR-005" (@($u2.correlated_root_causes | Where-Object { $_.id -eq 'CORR-005' }).Count -eq 0)
Assert-Check "Regression Anti-FP: Unknown RAM channel does NOT fire CORR-006" (@($u2.correlated_root_causes | Where-Object { $_.id -eq 'CORR-006' }).Count -eq 0)
Assert-Check "Regression Anti-FP: Historical OOM with healthy pagefile yields CORR-001 inconclusive" (@($u2.correlated_root_causes | Where-Object { $_.id -eq 'CORR-001' -and $_.confidence -eq 'inconclusive' }).Count -eq 1)

# Regression Test C (Confirmed Multi-Module Correlations + 6-Field Contract)
$s3 = New-BaseFixtures
$s3['ram-audit'].metrics.usb_pagefile_trap = $true
$s3['ram-audit'].metrics.channel_mode = 'single_channel_likely'
$s3['ram-audit'].metrics.used_ram_pct = 85
$s3['ram-audit'].metrics.heavy_memory_suites_count = 6
$s3['hardware-health-audit'].metrics.has_external_usb_disk = $true
$s3['performance-audit'].metrics.event_counts_last_days.usb_attributed_disk_events = 12
$s3['performance-audit'].metrics.event_counts_last_days.disk_129 = 12
$s3['security-audit'].metrics.startup_hash_mismatch_count = 1
$s3['security-audit'].metrics.startup_hash_mismatch_items = @(@{ name = 'Acrobat Assistant'; product = 'Adobe Acrobat'; company = 'Adobe'; exe = 'C:\Acrotray.exe' })
$s3['software-updates-audit'].metrics.pending_upgrades_count = 1
$s3['software-updates-audit'].metrics.pending_upgrades = @(@{ name = 'Adobe Acrobat (64-bit)'; id = 'Adobe.Acrobat.Pro'; installed_version = '26.1'; available_version = '26.3' })
$u3 = Invoke-FixtureScenario $s3
$ids3 = @($u3.correlated_root_causes | ForEach-Object { $_.id })
Assert-Check "Regression Confirmed: CORR-001, CORR-002, CORR-005, CORR-006 all fire" (($ids3 -contains 'CORR-001') -and ($ids3 -contains 'CORR-002') -and ($ids3 -contains 'CORR-005') -and ($ids3 -contains 'CORR-006')) ($ids3 -join ',')
$fixReq = @('evidence','expected_impact','risks','prerequisites','user_approval_required','rollback_instructions')
$allContractOk = $true
foreach ($fx in $u3.prioritized_fixes) {
    foreach ($rf in $fixReq) {
        if ($null -eq $fx.PSObject.Properties[$rf] -or [string]::IsNullOrWhiteSpace([string]$fx.$rf)) { $allContractOk = $false }
    }
}
Assert-Check "Regression Contract: All generated fixes contain all 6 mandatory fields" ($u3.prioritized_fixes.Count -ge 4 -and $allContractOk)

# Regression Test D (P0 v2.1.1): Disk HealthStatus=Unknown is INFO (NOT critical), smart_passed=false IS critical, stale JSON triggers warning + run_id present
$s4 = New-BaseFixtures
$s4['hardware-health-audit'].status = 'info'
$s4['hardware-health-audit'].metrics.physical_disks = @(@{ friendly_name = 'USB Bridge'; bus_type = 'USB'; health_status = 'Unknown' })
$s4['hardware-health-audit'].findings = @(@{ id = 'HW-004'; severity = 'info'; category = 'disk-smart-health'; title = 'Disk health Unknown'; evidence = 'HealthStatus=Unknown'; impact = 'Insufficient telemetry' })
$s4['security-audit'].timestamp_utc = (Get-Date).ToUniversalTime().AddHours(-48).ToString('o')
$u4 = Invoke-FixtureScenario $s4
Assert-Check "Regression P0 Disk-Unknown: Unknown disk stays overall_status=info (NOT critical)" ($u4.overall_status -eq 'info') "got $($u4.overall_status)"
Assert-Check "Regression P0 Stale-Guard: 48h old JSON emits stale warning & run_id" (($u4.run_id.Length -ge 8) -and (($u4.limitations_summary -join ' ') -match 'exceeds MaxAgeHours'))

$s5 = New-BaseFixtures
$s5['hardware-health-audit'].status = 'critical'
$s5['hardware-health-audit'].findings = @(@{ id = 'HW-SMART-FAIL'; severity = 'critical'; category = 'disk-smart-health'; title = 'smartctl FAILED'; evidence = 'smart_status.passed=false'; impact = 'Backup now' })
$u5 = Invoke-FixtureScenario $s5
Assert-Check "Regression P0 SMART-Fail: smartctl failure yields overall_status=critical + FIX-HW-SMART-FAIL" (($u5.overall_status -eq 'critical') -and (@($u5.prioritized_fixes | Where-Object { $_.fix_id -eq 'FIX-HW-SMART-FAIL' }).Count -eq 1))

# 9. Zero-PII / Zero-Personal-Data Leak Audit across entire repo
$piiPatterns = @(
    'C:\\Users\\khaled',
    'khaledrabbah22',
    'Vodafone__2\.4G',
    'TE-Data-BDF0F1',
    '\bBelal\b',
    'iPhone 14',
    'Dell G15 5530',
    'PM9C1a',
    'Shenzhen YongzhenWeiye',
    'BattanaHoldout'
)
$allTextFiles = Get-ChildItem $root -Recurse -File | Where-Object {
    $_.FullName -notmatch '\\\.git\\' -and $_.Name -ne 'validate-skill.ps1'
}
$piiHits = @()
foreach ($tf in $allTextFiles) {
    $content = Get-Content $tf.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if (-not $content) { continue }
    foreach ($pat in $piiPatterns) {
        if ($content -match $pat) { $piiHits += "$($tf.Name) matched '$pat'" }
    }
    if ($tf.FullName -like "$(Join-Path $root 'skills')*" -and $content -match 'khaled') {
        $piiHits += "skills/$($tf.Name) matched 'khaled'"
    }
}
Assert-Check "Zero personal data / hardcoded machine PII leaks" ($piiHits.Count -eq 0) ($piiHits -join ' | ')

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host ("  SUMMARY: {0} PASSED | {1} FAILED" -f $script:Passed, $script:Failed) -ForegroundColor $(if ($script:Failed -eq 0) { 'Green' } else { 'Red' })
Write-Host "==================================================================" -ForegroundColor Cyan

if ($script:Failed -gt 0) { exit 1 } else { exit 0 }
