<#
.SYNOPSIS
    Automated quality, safety, encoding, and zero-PII validation suite for Windows PC Doctor.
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

Write-Host "==================================================================" -ForegroundColor Cyan
Write-Host "  WINDOWS PC DOCTOR - AUTOMATED VALIDATION TEST SUITE" -ForegroundColor Cyan
Write-Host "==================================================================" -ForegroundColor Cyan

# 1. SKILL.md YAML frontmatter validation
$skillMdPath = Join-Path $skillRoot 'SKILL.md'
Assert-Check "SKILL.md exists" (Test-Path $skillMdPath)
$skillText = Get-Content $skillMdPath -Raw -Encoding UTF8
Assert-Check "SKILL.md has valid YAML frontmatter (name + description)" ($skillText -match '(?s)^---\r?\nname:\s*windows-pc-doctor\r?\ndescription:.*?\r?\n---')

# 2. Verify every relative markdown link in SKILL.md resolves to an existing file
$links = [regex]::Matches($skillText, '\]\(\./([^)]+)\)')
Assert-Check "SKILL.md links to scripts/references/resources" ($links.Count -ge 10)
foreach ($m in $links) {
    $rel = $m.Groups[1].Value -replace '/', '\'
    $full = Join-Path $skillRoot $rel
    Assert-Check ("Relative link exists: ./{0}" -f $m.Groups[1].Value) (Test-Path $full)
}

# 3. PowerShell AST syntax check on ALL .ps1 files in repo
$psFiles = Get-ChildItem $root -Recurse -Filter '*.ps1'
foreach ($f in $psFiles) {
    $tok = $null; $errs = $null
    $code = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
    [System.Management.Automation.Language.Parser]::ParseInput($code, [ref]$tok, [ref]$errs) | Out-Null
    Assert-Check ("PS AST parse clean: {0}" -f $f.Name) ($errs.Count -eq 0) (($errs | ForEach-Object { $_.Message }) -join '; ')
}

# 4. Verify all 5 diagnostic scripts are strictly READ-ONLY (zero Remove-Item/Set-ItemProperty/Stop-Process/Uninstall)
$auditScripts = Get-ChildItem (Join-Path $skillRoot 'scripts') -Filter '*.ps1'
Assert-Check "Exactly 5 read-only diagnostic scripts exist" ($auditScripts.Count -eq 5)
$mutatingPattern = '\b(Remove-Item|Set-ItemProperty|Remove-ItemProperty|Stop-Process|Stop-Service|Set-Service|Remove-AppxPackage|Format-Volume|Clear-Content|Set-Content)\b'
foreach ($s in $auditScripts) {
    $txt = Get-Content $s.FullName -Raw -Encoding UTF8
    Assert-Check ("Strictly read-only (no mutating cmdlets): {0}" -f $s.Name) ($txt -notmatch $mutatingPattern)
}

# 5. Validate .bat template: UTF-8 WITHOUT BOM, CRLF line endings, LastIndexOf marker, valid embedded PS AST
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

# 6. Zero-PII / Zero-Personal-Data Leak Audit across entire repo
$piiPatterns = @(
    'C:\\Users\\khaled',
    'khaledrabbah22',
    'Vodafone__2\.4G',
    '\bBelal\b',
    'iPhone 14',
    'Dell G15 5530',
    'PM9C1a',
    'Shenzhen YongzhenWeiye'
)
$allTextFiles = Get-ChildItem $root -Recurse -File | Where-Object {
    $_.FullName -notmatch '\\\.git\\' -and $_.Name -ne 'validate-skill.ps1'
}
$piiHits = @()
foreach ($tf in $allTextFiles) {
    $content = Get-Content $tf.FullName -Raw -Encoding UTF8 -ErrorAction SilentlyContinue
    if (-not $content) { continue }
    foreach ($pat in $piiPatterns) {
        if ($content -match $pat) {
            $piiHits += "$($tf.Name) matched '$pat'"
        }
    }
    # Inside skills/, disallow even author name so the skill stays 100% generic
    if ($tf.FullName -like "$skillRoot*" -and $content -match 'khaled') {
        $piiHits += "skills/$($tf.Name) matched 'khaled'"
    }
}
Assert-Check "Zero personal data / hardcoded machine PII leaks" ($piiHits.Count -eq 0) ($piiHits -join ' | ')

# 7. Smoke-run read-only audit scripts to verify live execution succeeds cleanly
foreach ($smoke in @('01_health_snapshot.ps1', '03_network_browser_audit.ps1', '05_post_fix_verify.ps1')) {
    & (Join-Path $skillRoot "scripts\$smoke") *>$null
    Assert-Check ("Live smoke-test execution: {0}" -f $smoke) ($LASTEXITCODE -eq 0 -or $null -eq $LASTEXITCODE)
}

Write-Host "`n==================================================================" -ForegroundColor Cyan
Write-Host ("  SUMMARY: {0} PASSED | {1} FAILED" -f $script:Passed, $script:Failed) -ForegroundColor $(if ($script:Failed -eq 0) { 'Green' } else { 'Red' })
Write-Host "==================================================================" -ForegroundColor Cyan

if ($script:Failed -gt 0) { exit 1 } else { exit 0 }
