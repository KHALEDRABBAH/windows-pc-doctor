<#
.SYNOPSIS
    Independent Skill 5 - Strictly Read-Only Software Updates Audit (Structured JSON).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\software-updates-audit.json')
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()
$upgrades = @()

$wg = Get-Command winget -ErrorAction SilentlyContinue
if ($wg) {
    $wgVer = ((& winget --version 2>&1) -join '').Trim()
    $rawOut = @(& winget upgrade --accept-source-agreements --disable-interactivity 2>&1)
    $toolsUsed += [ordered]@{
        name = 'winget'; source = 'microsoft/winget-cli'; available = $true
        version = $wgVer; command_executed = 'winget upgrade --accept-source-agreements --disable-interactivity'
    }
    $inTable = $false
    foreach ($line in $rawOut) {
        $s = [string]$line
        if ($s -match '^-{10,}') { $inTable = $true; continue }
        if (-not $inTable) { continue }
        if ($s -match '^\d+\s+upgrades?\s+available' -or $s -match '^\s*$') { break }
        if ($s -match 'explicit targeting|pinning|Unknown') { continue }
        # Parse whitespace-separated columns from right: Source, Available, Version, Id, Name
        if ($s -match '^(?<name>.+?)\s{2,}(?<id>\S+)\s+(?<ver>\S+)\s+(?<avail>\S+)\s+(?<src>\S+)\s*$') {
            $upgrades += [ordered]@{
                name = $Matches['name'].Trim()
                id = $Matches['id'].Trim()
                installed_version = $Matches['ver'].Trim()
                available_version = $Matches['avail'].Trim()
                source = $Matches['src'].Trim()
            }
        }
    }
} else {
    $toolsUsed += [ordered]@{
        name = 'winget'; source = 'microsoft/winget-cli'; available = $false
        version = ''; command_executed = 'winget not found on PATH'
    }
    $limitations += 'winget CLI not found; software update inventory skipped.'
}

if ($upgrades.Count -gt 0) {
    $sev = if ($upgrades.Count -ge 10) { 'medium' } else { 'info' }
    $sample = ($upgrades | Select-Object -First 6 | ForEach-Object { "$($_.name) ($($_.installed_version)->$($_.available_version))" }) -join '; '
    $findings += [ordered]@{
        id = 'UPD-001'; severity = $sev; category = 'outdated-software'
        title = "$($upgrades.Count) installed application(s) have winget updates available"
        evidence = $sample
        impact = 'Outdated browsers, runtimes, or utilities may miss security patches and stability fixes.'
        signals = @('pending_software_updates')
    }
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$payload = [ordered]@{
    module = 'software-updates-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = 'read-only-light'
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        pending_upgrades_count = $upgrades.Count
        pending_upgrades = $upgrades
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
