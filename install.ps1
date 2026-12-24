<#
.SYNOPSIS
    Safe Installer for Windows PC Doctor v2.1.0 (Timestamped Backups + Standalone Shared Runtime).
.DESCRIPTION
    1. Backs up any existing installed skill folders to <dest>\.backups\<timestamp>\ before updating.
    2. Installs all 8 Agent Skills into the selected agent skill directory.
    3. Installs a standalone Shared Runtime (%USERPROFILE%\.windows-pc-doctor-runtime) containing
       scripts/correlate_and_report.ps1, schemas/, docs/, and skills/ so pc-health-orchestrator
       works even without keeping the cloned repository folder.
.EXAMPLE
    .\install.ps1
    .\install.ps1 -Target all
    .\install.ps1 -Target claude
#>
[CmdletBinding()]
param(
    [ValidateSet('auto', 'all', 'antigravity', 'claude', 'cursor', 'codex', 'project')]
    [string]$Target = 'auto',
    [string]$RuntimeDir = (Join-Path $env:USERPROFILE '.windows-pc-doctor-runtime')
)

$ErrorActionPreference = 'Stop'
$skillsSrcRoot = Join-Path $PSScriptRoot 'skills'
$skillDirs = @(Get-ChildItem $skillsSrcRoot -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'SKILL.md') })
if ($skillDirs.Count -eq 0) {
    throw "No skills found under: $skillsSrcRoot"
}

$targetsMap = [ordered]@{
    antigravity = Join-Path $env:USERPROFILE '.gemini\config\skills'
    claude      = Join-Path $env:USERPROFILE '.claude\skills'
    cursor      = Join-Path $env:USERPROFILE '.cursor\skills'
    codex       = Join-Path $env:USERPROFILE '.agents\skills'
    project     = Join-Path (Get-Location).Path '.agents\skills'
}

$selected = @()
switch ($Target) {
    'all' {
        $selected = @('antigravity', 'claude', 'cursor', 'codex')
    }
    'auto' {
        if (Test-Path (Join-Path $env:USERPROFILE '.gemini')) { $selected += 'antigravity' }
        if (Test-Path (Join-Path $env:USERPROFILE '.claude')) { $selected += 'claude' }
        if (Test-Path (Join-Path $env:USERPROFILE '.cursor')) { $selected += 'cursor' }
        if (Test-Path (Join-Path $env:USERPROFILE '.agents')) { $selected += 'codex' }
        if ($selected.Count -eq 0) { $selected = @('antigravity', 'codex') }
    }
    default {
        $selected = @($Target)
    }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'

Write-Host "Installing Windows PC Doctor v2.1.0 ($($skillDirs.Count) skills + Shared Runtime)..." -ForegroundColor Cyan

# 1. Install Standalone Shared Runtime with Timestamped Backup (never blind delete!)
if (-not (Test-Path $RuntimeDir)) { New-Item -ItemType Directory -Path $RuntimeDir -Force | Out-Null }
$rtBackup = Join-Path $RuntimeDir ".backups\$stamp"
$rtBackedUp = 0
foreach ($sub in @('scripts', 'schemas', 'docs', 'skills')) {
    $srcSub = Join-Path $PSScriptRoot $sub
    $dstSub = Join-Path $RuntimeDir $sub
    if (Test-Path $srcSub) {
        if (Test-Path $dstSub) {
            if (-not (Test-Path $rtBackup)) { New-Item -ItemType Directory -Path $rtBackup -Force | Out-Null }
            Move-Item -LiteralPath $dstSub -Destination (Join-Path $rtBackup $sub) -Force
            $rtBackedUp++
        }
        Copy-Item -Path $srcSub -Destination $dstSub -Recurse -Force
    }
}
$rtNote = if ($rtBackedUp -gt 0) { " (backed up previous runtime to .backups\$stamp)" } else { "" }
Write-Host ("  [OK] shared-runtime -> {0}{1}" -f $RuntimeDir, $rtNote) -ForegroundColor Green

# 2. Install Skills with Safe Timestamped Backups (never blind delete!)
foreach ($key in $selected) {
    $destBase = $targetsMap[$key]
    if (-not (Test-Path $destBase)) { New-Item -ItemType Directory -Path $destBase -Force | Out-Null }
    $backupRoot = Join-Path $destBase ".backups\$stamp"
    $backedUp = 0
    foreach ($sd in $skillDirs) {
        $dest = Join-Path $destBase $sd.Name
        if (Test-Path $dest) {
            if (-not (Test-Path $backupRoot)) { New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null }
            Move-Item -LiteralPath $dest -Destination (Join-Path $backupRoot $sd.Name) -Force
            $backedUp++
        }
        Copy-Item -Path $sd.FullName -Destination $dest -Recurse -Force
    }
    $bkNote = if ($backedUp -gt 0) { " (backed up $backedUp previous skill(s) to .backups\$stamp)" } else { "" }
    Write-Host ("  [OK] {0,-12} -> {1} ({2} skills){3}" -f $key, $destBase, $skillDirs.Count, $bkNote) -ForegroundColor Green
}

Write-Host "`nDone! Run standalone orchestrator anytime:" -ForegroundColor Green
Write-Host "  powershell -File `"$RuntimeDir\scripts\correlate_and_report.ps1`" -RunAllModules" -ForegroundColor DarkCyan
