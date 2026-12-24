<#
.SYNOPSIS
    Independent Skill 1 - Strictly Read-Only Security Audit (Structured JSON, v2.1.0).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\security-audit.json')
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()

# 1. Windows Defender status
$mp = Get-MpComputerStatus
$toolsUsed += [ordered]@{
    name = 'Windows Defender (Get-MpComputerStatus)'
    source = 'Native Windows'
    available = [bool]$mp
    version = if ($mp) { [string]$mp.AMProductVersion } else { 'unavailable' }
    command_executed = 'Get-MpComputerStatus'
}

$sigAgeDays = $null
if ($mp) {
    if ($mp.AntivirusSignatureLastUpdated) {
        $sigAgeDays = [math]::Round(((Get-Date) - $mp.AntivirusSignatureLastUpdated).TotalDays, 1)
    }
    if (-not $mp.RealTimeProtectionEnabled) {
        $findings += [ordered]@{
            id = 'SEC-001'; severity = 'critical'; category = 'antivirus'
            title = 'Windows Defender Real-Time Protection is disabled'
            evidence = "RealTimeProtectionEnabled=$($mp.RealTimeProtectionEnabled)"
            impact = 'System is exposed to active malware execution.'
            signals = @('defender_realtime_off')
        }
    }
    if ($null -ne $sigAgeDays -and $sigAgeDays -gt 7) {
        $findings += [ordered]@{
            id = 'SEC-002'; severity = 'medium'; category = 'antivirus'
            title = "Windows Defender signatures are stale ($sigAgeDays days old)"
            evidence = "AntivirusSignatureLastUpdated=$($mp.AntivirusSignatureLastUpdated.ToString('yyyy-MM-dd HH:mm'))"
            impact = 'Reduced detection coverage against recently discovered threats.'
            signals = @('defender_stale_signatures')
        }
    }
} else {
    $limitations += 'Get-MpComputerStatus unavailable (third-party AV or policy restriction).'
}

# 2. Public listening TCP ports (0.0.0.0 / ::)
$stdWinProcs = @('System','svchost','lsass','wininit','spoolsv','services')
$publicListeners = @()
Get-NetTCPConnection -State Listen | Where-Object { $_.LocalAddress -in @('0.0.0.0','::') } | Sort-Object LocalPort -Unique | ForEach-Object {
    $p = Get-Process -Id $_.OwningProcess -ErrorAction SilentlyContinue
    $pName = if ($p) { $p.ProcessName } else { "PID_$($_.OwningProcess)" }
    $publicListeners += [ordered]@{
        port = $_.LocalPort
        address = $_.LocalAddress
        process = $pName
        is_standard_windows = ($stdWinProcs -contains $pName)
    }
}
$toolsUsed += [ordered]@{
    name = 'NetTCPIP (Get-NetTCPConnection)'
    source = 'Native Windows'
    available = $true
    version = [string]$os.BuildNumber
    command_executed = 'Get-NetTCPConnection -State Listen'
}

$nonStdPorts = @($publicListeners | Where-Object { -not $_.is_standard_windows })
if ($nonStdPorts.Count -gt 0) {
    $portSummary = ($nonStdPorts | ForEach-Object { "$($_.process):$($_.port)" }) -join ', '
    $findings += [ordered]@{
        id = 'SEC-003'; severity = 'info'; category = 'network-exposure'
        title = "$($nonStdPorts.Count) non-Windows application(s) listening on non-localhost ports"
        evidence = $portSummary
        impact = 'Review whether these apps need LAN/public listeners; normal for active tools like Spotify or PacketTracer.'
        signals = @('non_std_listening_ports')
    }
}

# 3. Startup Run keys signature & orphan inspection (with product metadata for accurate correlation)
$runKeys = @(
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run'
)
$startupEntries = @()
foreach ($rk in $runKeys) {
    if (-not (Test-Path $rk)) { continue }
    $props = (Get-Item $rk).Property
    foreach ($name in $props) {
        $val = [string](Get-ItemProperty -Path $rk -Name $name).$name
        $exe = $null
        if ($val -match '^"([^"]+\.exe)"') { $exe = $Matches[1] }
        elseif ($val -match '^(\S+\.exe)') { $exe = $Matches[1] }
        $sigStatus = 'NotChecked'
        $exists = $null
        $product = ''
        $company = ''
        if ($exe) {
            $exists = Test-Path -LiteralPath $exe
            if ($exists) {
                $sig = Get-AuthenticodeSignature -LiteralPath $exe
                $sigStatus = [string]$sig.Status
                $vi = (Get-Item -LiteralPath $exe -ErrorAction SilentlyContinue).VersionInfo
                if ($vi) {
                    $product = [string]$vi.ProductName
                    $company = [string]$vi.CompanyName
                }
            } else {
                $sigStatus = 'OrphanTargetMissing'
            }
        }
        $startupEntries += [ordered]@{
            hive = ($rk -replace ':.*','')
            name = $name
            exe = $exe
            product = $product
            company = $company
            exists = $exists
            signature_status = $sigStatus
        }
    }
}

$hashMismatch = @($startupEntries | Where-Object { $_.signature_status -eq 'HashMismatch' })
if ($hashMismatch.Count -gt 0) {
    $findings += [ordered]@{
        id = 'SEC-004'; severity = 'high'; category = 'binary-integrity'
        title = "$($hashMismatch.Count) startup executable(s) failed Authenticode hash verification (HashMismatch)"
        evidence = ($hashMismatch | ForEach-Object { "$($_.name) ($($_.exe))" }) -join '; '
        impact = 'File contents differ from its digital signature (corrupted update, tamper, or patched binary).'
        signals = @('startup_hash_mismatch')
    }
}

$orphans = @($startupEntries | Where-Object { $_.signature_status -eq 'OrphanTargetMissing' })
if ($orphans.Count -gt 0) {
    $findings += [ordered]@{
        id = 'SEC-005'; severity = 'low'; category = 'startup-hygiene'
        title = "$($orphans.Count) orphaned Startup Run key(s) point to missing executables"
        evidence = ($orphans | ForEach-Object { "$($_.hive)\$($_.name) -> $($_.exe)" }) -join '; '
        impact = 'Benign leftover from uninstalled software; minor logon noise.'
        signals = @('startup_orphans')
    }
}

# 4. Real optional osqueryi execution + deduplicated cross-check into findings
$osqItems = @()
$osqExtraMissing = @()
$osq = Get-Command osqueryi -ErrorAction SilentlyContinue
if ($osq) {
    $osqVer = ((& osqueryi --version 2>&1) -join ' ').Trim()
    $osqSql = 'SELECT name, path, status FROM startup_items LIMIT 50;'
    $osqRaw = (& osqueryi --json $osqSql 2>$null) -join "`n"
    if ($LASTEXITCODE -eq 0 -and $osqRaw) {
        try {
            $osqItems = @($osqRaw | ConvertFrom-Json)
            $knownExes = @($startupEntries | Where-Object { $_.exe } | ForEach-Object { $_.exe.ToLowerInvariant() })
            foreach ($oi in $osqItems) {
                if ($oi.path -and ($oi.path -match '^"?([^"]+\.exe)')) {
                    $oExe = $Matches[1]
                    if (($knownExes -notcontains $oExe.ToLowerInvariant()) -and (-not (Test-Path -LiteralPath $oExe))) {
                        $osqExtraMissing += "$($oi.name) -> $oExe"
                    }
                }
            }
            if ($osqExtraMissing.Count -gt 0) {
                $findings += [ordered]@{
                    id = 'SEC-OSQ-001'; severity = 'low'; category = 'startup-hygiene'
                    title = "osqueryi detected $($osqExtraMissing.Count) additional startup item(s) with missing targets"
                    evidence = ($osqExtraMissing -join '; ')
                    impact = 'Leftover startup references outside standard Run keys (e.g., Startup folders).'
                    signals = @('osquery_startup_orphans')
                }
            }
        } catch {}
    }
    $toolsUsed += [ordered]@{
        name = 'osqueryi'; source = 'osquery/osquery'; available = $true
        version = $osqVer; command_executed = "osqueryi --json `"$osqSql`""
    }
} else {
    $toolsUsed += [ordered]@{
        name = 'osqueryi'; source = 'osquery/osquery'; available = $false
        version = ''; command_executed = 'not installed (native PowerShell fallback used)'
    }
    $limitations += 'Optional osqueryi CLI not installed; used native Windows Defender, NetTCPIP, and Authenticode APIs.'
}

if (-not $isAdmin) {
    $skippedAdmin += 'Elevated process executable path lookup for SYSTEM-owned listeners'
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $status = 'critical' }
elseif (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$payload = [ordered]@{
    module = 'security-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = 'read-only-light'
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        defender_realtime_enabled = if ($mp) { [bool]$mp.RealTimeProtectionEnabled } else { $null }
        defender_signature_age_days = $sigAgeDays
        public_listening_ports_total = $publicListeners.Count
        non_windows_listening_ports = $nonStdPorts
        startup_run_entries_total = $startupEntries.Count
        startup_hash_mismatch_count = $hashMismatch.Count
        startup_hash_mismatch_items = $hashMismatch
        startup_orphan_count = $orphans.Count
        osquery_startup_items_count = $osqItems.Count
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
