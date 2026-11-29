<#
.SYNOPSIS
    One-click installer for the Windows PC Doctor AI Agent Skill.
.DESCRIPTION
    Copies skills\windows-pc-doctor into the selected AI coding agent skill directory
    (Antigravity, Claude Code, Cursor, Codex/Shared, or current project .agents\skills).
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
$src = Join-Path $PSScriptRoot 'skills\windows-pc-doctor'
if (-not (Test-Path (Join-Path $src 'SKILL.md'))) {
    throw "Skill source not found at: $src"
}

$targetsMap = [ordered]@{
    antigravity = Join-Path $env:USERPROFILE '.gemini\config\skills\windows-pc-doctor'
    claude      = Join-Path $env:USERPROFILE '.claude\skills\windows-pc-doctor'
    cursor      = Join-Path $env:USERPROFILE '.cursor\skills\windows-pc-doctor'
    codex       = Join-Path $env:USERPROFILE '.agents\skills\windows-pc-doctor'
    project     = Join-Path (Get-Location).Path '.agents\skills\windows-pc-doctor'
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

Write-Host "Installing Windows PC Doctor Skill..." -ForegroundColor Cyan
foreach ($key in $selected) {
    $dest = $targetsMap[$key]
    $parent = Split-Path -Parent $dest
    if (-not (Test-Path $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    if (Test-Path $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
    Copy-Item -Path $src -Destination $dest -Recurse -Force
    Write-Host ("  [OK] {0,-12} -> {1}" -f $key, $dest) -ForegroundColor Green
}

Write-Host "`nDone! Restart or open your AI agent and ask: 'Run a full Windows PC Doctor audit on my PC.'" -ForegroundColor Green
