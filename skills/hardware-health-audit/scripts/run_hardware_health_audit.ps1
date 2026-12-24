<#
.SYNOPSIS
    Independent Skill 6 - Strictly Read-Only Hardware Health Audit (Structured JSON, v2.1.1).
#>
[CmdletBinding()]
param(
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\hardware-health-audit.json')
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()

# 1. Physical Disks + Reliability Counters (strict Healthy / Warning / Unhealthy / Unknown separation!)
$disks = @()
$hasUsbDisk = $false
Get-PhysicalDisk | ForEach-Object {
    $rel = $_ | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
    $bus = [string]$_.BusType
    if ($bus -eq 'USB') { $hasUsbDisk = $true }
    $hs = [string]$_.HealthStatus
    if ([string]::IsNullOrWhiteSpace($hs)) { $hs = 'Unknown' }
    $dObj = [ordered]@{
        friendly_name = [string]$_.FriendlyName
        bus_type = $bus
        media_type = [string]$_.MediaType
        size_gb = [math]::Round($_.Size / 1GB, 0)
        health_status = $hs
        operational_status = [string]$_.OperationalStatus
        temperature_c = if ($rel -and $rel.Temperature -gt 0) { $rel.Temperature } else { $null }
        wear_pct = if ($rel -and $null -ne $rel.Wear) { $rel.Wear } else { $null }
        read_errors_uncorrected = if ($rel) { $rel.ReadErrorsUncorrected } else { $null }
        write_errors_uncorrected = if ($rel) { $rel.WriteErrorsUncorrected } else { $null }
    }
    $disks += $dObj

    if ($hs -in @('Unhealthy', 'Failed')) {
        $findings += [ordered]@{
            id = 'HW-001'; severity = 'critical'; category = 'disk-smart-health'
            title = "Physical disk '$($dObj.friendly_name)' reports $hs"
            evidence = "HealthStatus=$hs; OperationalStatus=$($dObj.operational_status)"
            impact = 'Confirmed drive health failure; back up data immediately.'
            signals = @('disk_unhealthy')
        }
    } elseif ($hs -eq 'Warning') {
        $findings += [ordered]@{
            id = 'HW-003'; severity = 'medium'; category = 'disk-smart-health'
            title = "Physical disk '$($dObj.friendly_name)' reports Warning"
            evidence = "HealthStatus=$hs; OperationalStatus=$($dObj.operational_status)"
            impact = 'Early drive health warning; inspect SMART attributes and verify backups.'
            signals = @('disk_warning')
        }
    } elseif ($hs -ne 'Healthy') {
        $findings += [ordered]@{
            id = 'HW-004'; severity = 'info'; category = 'disk-smart-health'
            title = "Physical disk '$($dObj.friendly_name)' health status is Unknown"
            evidence = "HealthStatus=$hs (controller or USB bridge may not expose Windows Storage SMART)"
            impact = 'Insufficient telemetry to confirm health; NOT a confirmed failure. Run smartctl as Admin if supported.'
            signals = @('disk_health_unknown')
        }
    }

    if ($null -ne $dObj.wear_pct -and $dObj.wear_pct -ge 80) {
        $findings += [ordered]@{
            id = 'HW-002'; severity = 'medium'; category = 'ssd-wear'
            title = "SSD '$($dObj.friendly_name)' wear level is $($dObj.wear_pct)%"
            evidence = "StorageReliabilityCounter.Wear=$($dObj.wear_pct)%"
            impact = 'SSD is approaching rated endurance; maintain regular backups.'
            signals = @('high_ssd_wear')
        }
    }
}

$toolsUsed += [ordered]@{
    name = 'Windows Storage SMART (Get-PhysicalDisk)'; source = 'Native Windows'; available = $true
    version = [string]$os.BuildNumber; command_executed = 'Get-PhysicalDisk | Get-StorageReliabilityCounter'
}

# 2. GPU Inventory
$gpus = @(Get-CimInstance Win32_VideoController | ForEach-Object {
    [ordered]@{
        name = [string]$_.Name
        driver_version = [string]$_.DriverVersion
        driver_date = if ($_.DriverDate) { $_.DriverDate.ToString('yyyy-MM-dd') } else { $null }
        status = [string]$_.Status
    }
})
$hasDiscreteGpu = (@($gpus | Where-Object { $_.name -match 'NVIDIA|RTX|GTX|Radeon RX' }).Count -gt 0)

# 3. Battery Status (laptops)
$bats = @(Get-CimInstance Win32_Battery | ForEach-Object {
    [ordered]@{
        name = [string]$_.Name
        status = [string]$_.Status
        charge_pct = $_.EstimatedChargeRemaining
        on_ac_power = ($_.BatteryStatus -in @(2,6,7,8,9))
    }
})

# 4. Real optional smartctl execution + smart_passed=false Finding generation
$smartDevices = @()
$smart = Get-Command smartctl -ErrorAction SilentlyContinue
if ($smart) {
    $sVer = ((& smartctl --version 2>&1) | Select-Object -First 1)
    if ($isAdmin) {
        $scanRaw = (& smartctl --scan -j 2>$null) -join "`n"
        if ($LASTEXITCODE -eq 0 -and $scanRaw) {
            try {
                $scanObj = $scanRaw | ConvertFrom-Json
                foreach ($dev in $scanObj.devices) {
                    $detRaw = (& smartctl -H -A -j $dev.name 2>$null) -join "`n"
                    if ($detRaw) {
                        $det = $detRaw | ConvertFrom-Json
                        $passed = if ($det.smart_status) { [bool]$det.smart_status.passed } else { $null }
                        $smartDevices += [ordered]@{
                            device = [string]$dev.name
                            type = [string]$dev.type
                            smart_passed = $passed
                            temperature_c = if ($det.temperature) { $det.temperature.current } else { $null }
                        }
                        if ($passed -eq $false) {
                            $findings += [ordered]@{
                                id = 'HW-SMART-FAIL'; severity = 'critical'; category = 'disk-smart-health'
                                title = "smartctl SMART self-assessment FAILED for device '$($dev.name)'"
                                evidence = "smartctl -H -j $($dev.name) -> smart_status.passed=false"
                                impact = 'Hardware SMART threshold exceeded; back up immediately and plan drive replacement.'
                                signals = @('smart_failed')
                            }
                        }
                    }
                }
            } catch {}
        }
        $toolsUsed += [ordered]@{
            name = 'smartctl'; source = 'smartmontools/smartmontools'; available = $true
            version = [string]$sVer; command_executed = 'smartctl --scan -j; smartctl -H -A -j <device>'
        }
    } else {
        $toolsUsed += [ordered]@{
            name = 'smartctl'; source = 'smartmontools/smartmontools'; available = $true
            version = [string]$sVer; command_executed = 'skipped (requires Administrator on Windows)'
        }
        $skippedAdmin += 'smartctl raw SMART attribute query (requires Administrator on Windows)'
    }
} else {
    $toolsUsed += [ordered]@{
        name = 'smartctl'; source = 'smartmontools/smartmontools'; available = $false
        version = ''; command_executed = 'not installed (native Get-PhysicalDisk fallback used)'
    }
    $limitations += 'Optional smartctl (smartmontools) not installed; used native Get-PhysicalDisk.'
}
if (-not $isAdmin) {
    $skippedAdmin += 'Full SMART wear/temperature counters via Get-StorageReliabilityCounter may require Administrator'
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $status = 'critical' }
elseif (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$payload = [ordered]@{
    module = 'hardware-health-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = 'read-only-light'
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        physical_disks = $disks
        has_external_usb_disk = $hasUsbDisk
        smartctl_devices = $smartDevices
        gpus = $gpus
        has_discrete_gpu = $hasDiscreteGpu
        batteries = $bats
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
