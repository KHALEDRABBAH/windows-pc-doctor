<#
.SYNOPSIS
    Automated quality, AST read-only safety, JSON schema, encoding, and zero-PII validation suite (v2.0.0).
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
Write-Host "  WINDOWS PC DOCTOR v2.0.0 - AUTOMATED VALIDATION TEST SUITE" -ForegroundColor Cyan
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

# 2. Verify docs & JSON schema exist and parse cleanly
Assert-Check "docs/TOOL_EVALUATION_MATRIX.md exists" (Test-Path (Join-Path $root 'docs\TOOL_EVALUATION_MATRIX.md'))
Assert-Check "docs/CORRELATION_RULES.md exists" (Test-Path (Join-Path $root 'docs\CORRELATION_RULES.md'))
$schemaPath = Join-Path $root 'schemas\module-output.schema.json'
$schemaValid = $false
if (Test-Path $schemaPath) {
    try { $null = Get-Content $schemaPath -Raw -Encoding UTF8 | ConvertFrom-Json; $schemaValid = $true } catch {}
}
Assert-Check "schemas/module-output.schema.json valid JSON" $schemaValid

# 3. Verify every relative markdown link in windows-pc-doctor/SKILL.md resolves
$skillText = Get-Content (Join-Path $skillRoot 'SKILL.md') -Raw -Encoding UTF8
$links = [regex]::Matches($skillText, '\]\(\./([^)]+)\)')
Assert-Check "windows-pc-doctor/SKILL.md links to scripts/references/resources" ($links.Count -ge 10)
foreach ($m in $links) {
    $rel = $m.Groups[1].Value -replace '/', '\'
    Assert-Check ("Relative link exists: ./{0}" -f $m.Groups[1].Value) (Test-Path (Join-Path $skillRoot $rel))
}

# 4. PowerShell AST syntax check on ALL .ps1 files in repo
$psFiles = Get-ChildItem $root -Recurse -Filter '*.ps1'
foreach ($f in $psFiles) {
    $tok = $null; $errs = $null
    $code = [IO.File]::ReadAllText($f.FullName, [Text.Encoding]::UTF8)
    [System.Management.Automation.Language.Parser]::ParseInput($code, [ref]$tok, [ref]$errs) | Out-Null
    Assert-Check ("PS AST parse clean: {0}" -f $f.Name) ($errs.Count -eq 0) (($errs | ForEach-Object { $_.Message }) -join '; ')
}

# 5. AST-level strictly READ-ONLY verification across ALL diagnostic scripts & correlator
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

# 6. Validate .bat template: UTF-8 WITHOUT BOM, CRLF line endings, LastIndexOf marker, valid embedded PS AST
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

# 7. Zero-PII / Zero-Personal-Data Leak Audit across entire repo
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
        if ($content -match $pat) {
            $piiHits += "$($tf.Name) matched '$pat'"
        }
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
