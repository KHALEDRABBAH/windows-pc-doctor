<#
.SYNOPSIS
    Independent Skill 2 - Strictly Read-Only Disk Space Audit (Structured JSON, v2.1.0).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\disk-space-audit.json'),
    [switch]$DeepScan,
    [string]$DeepScanPath = $env:USERPROFILE
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()

# 1. Volume inventory with bus type & physical disk number
$volumes = @()
Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' } | Sort-Object DriveLetter | ForEach-Object {
    $dl = [string]$_.DriveLetter
    $part = Get-Partition -DriveLetter $dl -ErrorAction SilentlyContinue
    $disk = if ($part) { Get-Disk -Number $part.DiskNumber -ErrorAction SilentlyContinue } else { $null }
    $bus = if ($disk) { [string]$disk.BusType } else { 'Unknown' }
    $diskNum = if ($disk) { [int]$disk.Number } else { -1 }
    $sizeGB = [math]::Round($_.Size / 1GB, 2)
    $freeGB = [math]::Round($_.SizeRemaining / 1GB, 2)
    $freePct = if ($_.Size -gt 0) { [math]::Round(($_.SizeRemaining / $_.Size) * 100, 1) } else { 0 }
    $volumes += [ordered]@{
        drive = "${dl}:"
        label = [string]$_.FileSystemLabel
        filesystem = [string]$_.FileSystem
        bus_type = $bus
        disk_number = $diskNum
        size_gb = $sizeGB
        free_gb = $freeGB
        free_pct = $freePct
    }
    if ($dl -eq 'C' -and ($freeGB -lt 20 -or $freePct -lt 10)) {
        $sev = if ($freeGB -lt 12 -or $freePct -lt 5) { 'high' } else { 'medium' }
        $findings += [ordered]@{
            id = 'DISK-001'; severity = $sev; category = 'system-volume-pressure'
            title = "System drive C: has low free space ($freeGB GB / $freePct%)"
            evidence = "C: free=$freeGB GB of $sizeGB GB ($freePct%, bus=$bus)"
            impact = 'Low C: headroom degrades SSD wear leveling, Windows Update staging, and pagefile expansion.'
            signals = @('low_c_space')
        }
    } elseif ($dl -ne 'C' -and ($freePct -lt 5 -or $freeGB -lt 5)) {
        $findings += [ordered]@{
            id = "DISK-LOW-$dl"; severity = 'medium'; category = 'volume-pressure'
            title = "Volume ${dl}: ($bus) is nearly full ($freeGB GB / $freePct%)"
            evidence = "${dl}: free=$freeGB GB of $sizeGB GB ($freePct%, bus=$bus)"
            impact = 'Severely full NTFS volumes suffer fragmentation and app/game write failures.'
            signals = @('low_secondary_volume', $(if ($bus -eq 'USB') { 'low_usb_volume' } else { 'low_internal_volume' }))
        }
    }
}

$toolsUsed += [ordered]@{
    name = 'Windows Storage Cmdlets (Get-Volume/Get-Disk)'
    source = 'Native Windows'; available = $true; version = [string]$os.BuildNumber
    command_executed = 'Get-Volume; Get-Partition; Get-Disk'
}

# 2. Targeted lightweight cache measurements
function Get-FolderSizeMB([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return 0 }
    $sum = (Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    return [math]::Round(($sum / 1MB), 1)
}

$userTempMB   = Get-FolderSizeMB "$env:LOCALAPPDATA\Temp"
$crashDumpsMB = Get-FolderSizeMB "$env:LOCALAPPDATA\CrashDumps"
$winTempMB    = Get-FolderSizeMB 'C:\Windows\Temp'
$swDistMB     = Get-FolderSizeMB 'C:\Windows\SoftwareDistribution\Download'

if ($crashDumpsMB -ge 500) {
    $findings += [ordered]@{
        id = 'DISK-002'; severity = 'low'; category = 'reclaimable-dumps'
        title = "CrashDumps folder holds $crashDumpsMB MB of old dump files"
        evidence = "Path=$env:LOCALAPPDATA\CrashDumps; Size=${crashDumpsMB} MB"
        impact = 'Consumes C: space after crashes; safe to clean once root cause is recorded.'
        signals = @('large_crash_dumps')
    }
}
if ($userTempMB -ge 1024) {
    $findings += [ordered]@{
        id = 'DISK-003'; severity = 'low'; category = 'reclaimable-temp'
        title = "User Temp folder holds $userTempMB MB"
        evidence = "Path=$env:LOCALAPPDATA\Temp; Size=${userTempMB} MB"
        impact = 'Accumulated temporary files (>3 days old) can be safely pruned.'
        signals = @('large_user_temp')
    }
}

# 3. Optional DeepScan REAL execution (gdu / czkawka_cli when installed + -DeepScan requested)
$deepResults = [ordered]@{ ran = [bool]$DeepScan; engine = 'none'; target = $DeepScanPath; top_entries = @() }
$gduCmd = Get-Command gdu -ErrorAction SilentlyContinue
$czkCmd = Get-Command czkawka_cli -ErrorAction SilentlyContinue

if ($DeepScan) {
    if ($gduCmd) {
        $gduVer = ((& gdu --version 2>&1) -join ' ').Trim()
        $gduJson = (& gdu -n -o - $DeepScanPath 2>$null) -join "`n"
        $toolsUsed += [ordered]@{
            name = 'gdu'; source = 'dundee/gdu'; available = $true; version = $gduVer
            command_executed = "gdu -n -o - `"$DeepScanPath`""
        }
        $deepResults.engine = 'gdu'
        if ($LASTEXITCODE -eq 0 -and $gduJson) {
            try {
                $parsed = $gduJson | ConvertFrom-Json
                $deepResults.top_entries = @($parsed | Select-Object -First 15)
            } catch {}
        }
    } else {
        $toolsUsed += [ordered]@{
            name = 'gdu'; source = 'dundee/gdu'; available = $false; version = ''
            command_executed = 'not installed (bounded PowerShell deep fallback used)'
        }
        $deepResults.engine = 'powershell-fallback'
        $deepResults.top_entries = @(Get-ChildItem -LiteralPath $DeepScanPath -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object {
            $b = (Get-ChildItem -LiteralPath $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
            [ordered]@{ name = $_.Name; size_gb = [math]::Round($b / 1GB, 2) }
        } | Sort-Object { $_.size_gb } -Descending | Select-Object -First 15)
    }

    if ($czkCmd) {
        $czkVer = ((& czkawka_cli --version 2>&1) -join ' ').Trim()
        # Stream read-only stdout directly (zero temp files left behind!)
        $czkOut = @(& czkawka_cli big -d $DeepScanPath -n 10 2>$null)
        $czkEntries = @($czkOut | Where-Object { $_ -match '\S' -and $_ -notmatch '^(Found|Biggest|---)' } | Select-Object -First 10)
        $deepResults['czkawka_largest_files'] = $czkEntries
        $toolsUsed += [ordered]@{
            name = 'czkawka_cli'; source = 'qarmin/czkawka'; available = $true; version = $czkVer
            command_executed = "czkawka_cli big -d `"$DeepScanPath`" -n 10"
        }
    } else {
        $toolsUsed += [ordered]@{
            name = 'czkawka_cli'; source = 'qarmin/czkawka'; available = $false; version = ''
            command_executed = 'not installed'
        }
    }
} else {
    $toolsUsed += [ordered]@{
        name = 'gdu'; source = 'dundee/gdu'; available = [bool]$gduCmd; version = ''
        command_executed = 'skipped in light mode (opt-in -DeepScan only)'
    }
    $toolsUsed += [ordered]@{
        name = 'czkawka_cli'; source = 'qarmin/czkawka'; available = [bool]$czkCmd; version = ''
        command_executed = 'skipped in light mode (opt-in -DeepScan only)'
    }
    $limitations += 'Light mode avoids full-disk recursive crawls to keep I/O low; pass -DeepScan for gdu/czkawka tree & large-file analysis.'
}

if (-not $isAdmin) {
    $skippedAdmin += 'C:\Windows\Temp full read access & fsutil dirty query on system volume C:'
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $status = 'critical' }
elseif (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$cVol = $volumes | Where-Object { $_.drive -eq 'C:' } | Select-Object -First 1
$payload = [ordered]@{
    module = 'disk-space-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = if ($DeepScan) { 'read-only-deep' } else { 'read-only-light' }
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        c_free_gb = if ($cVol) { $cVol.free_gb } else { $null }
        c_free_pct = if ($cVol) { $cVol.free_pct } else { $null }
        volumes = $volumes
        reclaimable_candidates_mb = [ordered]@{
            user_temp_mb = $userTempMB
            crash_dumps_mb = $crashDumpsMB
            windows_temp_mb = $winTempMB
            software_distribution_download_mb = $swDistMB
        }
        deep_scan = $deepResults
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
