<#
.SYNOPSIS
    One-click installer for the Windows PC Doctor v2.0.0 Modular AI Agent Skill Suite.
.DESCRIPTION
    Installs windows-pc-doctor, pc-health-orchestrator, and all 6 independent read-only
    diagnostic skills into the selected AI coding agent skill directory.
.EXAMPLE
    .\install.ps1
    .\install.ps1 -Target all
    .\install.ps1 -Target claude
#>
[CmdletBinding()]
param(
    [ValidateSet('auto', 'all', 'antigravity', 'claude', 'cursor', 'codex', 'project')]
    [string]$Target = 'auto'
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

Write-Host "Installing Windows PC Doctor v2.0.0 ($($skillDirs.Count) skills)..." -ForegroundColor Cyan
foreach ($key in $selected) {
    $destBase = $targetsMap[$key]
    if (-not (Test-Path $destBase)) { New-Item -ItemType Directory -Path $destBase -Force | Out-Null }
    foreach ($sd in $skillDirs) {
        $dest = Join-Path $destBase $sd.Name
        if (Test-Path $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
        Copy-Item -Path $sd.FullName -Destination $dest -Recurse -Force
    }
    Write-Host ("  [OK] {0,-12} -> {1} ({2} skills)" -f $key, $destBase, $skillDirs.Count) -ForegroundColor Green
}

Write-Host "`nDone! Restart or open your AI agent and ask: 'Run a full Windows PC Doctor audit on my PC.'" -ForegroundColor Green
