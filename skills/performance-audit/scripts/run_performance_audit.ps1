<#
.SYNOPSIS
    Independent Skill 3 - Strictly Read-Only Performance & Reliability Audit (Structured JSON, v2.1.0).
#>
[CmdletBinding()]
param(
    [int]$Days = 14,
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\..\reports\performance-audit.json')
)

$ErrorActionPreference = 'SilentlyContinue'
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$os = Get-CimInstance Win32_OperatingSystem
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
$since = (Get-Date).AddDays(-$Days)
$boot = $os.LastBootUpTime

$toolsUsed = @()
$findings = @()
$limitations = @()
$skippedAdmin = @()

# 1. Lightweight CPU sample via psutil (preferred) or CIM fallback
$cpuPct = $null
$py = Get-Command python -ErrorAction SilentlyContinue
if ($py) {
    $pyCode = "import psutil, json; pct=psutil.cpu_percent(interval=0.5); print(json.dumps({'version':psutil.__version__,'cpu_pct':pct}))"
    $pyOut = & python -c $pyCode 2>$null
    if ($LASTEXITCODE -eq 0 -and $pyOut) {
        $psData = $pyOut | ConvertFrom-Json
        $cpuPct = $psData.cpu_pct
        $toolsUsed += [ordered]@{
            name = 'psutil (Python)'; source = 'giampaolo/psutil'; available = $true
            version = [string]$psData.version; command_executed = 'psutil.cpu_percent(interval=0.5)'
        }
    }
}
if ($null -eq $cpuPct) {
    $cpuPct = [double]$cpu.LoadPercentage
    $toolsUsed += [ordered]@{
        name = 'Win32_Processor'; source = 'Native Windows'; available = $true
        version = [string]$os.BuildNumber; command_executed = 'Get-CimInstance Win32_Processor'
    }
}

# 2. Power plan, PCIe ASPM & USB Selective Suspend
$scheme = ((powercfg /getactivescheme) -join '').Trim()
$aspmLines = @(powercfg /query SCHEME_CURRENT SUB_PCIEXPRESS ASPM | Select-String 'Current AC|Current DC' | ForEach-Object { $_.Line.Trim() })
$usbLines  = @(powercfg /query SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 | Select-String 'Current AC|Current DC' | ForEach-Object { $_.Line.Trim() })
$aspmAcOff = ($aspmLines -join ' ') -match 'Current AC Power Setting Index:\s*0x00000000'
$usbAcOff  = ($usbLines -join ' ') -match 'Current AC Power Setting Index:\s*0x00000000'
$gdvr = (Get-ItemProperty 'HKCU:\System\GameConfigStore' -Name GameDVR_Enabled -ErrorAction SilentlyContinue).GameDVR_Enabled
$gm   = (Get-ItemProperty 'HKCU:\Software\Microsoft\GameBar' -Name AutoGameModeEnabled -ErrorAction SilentlyContinue).AutoGameModeEnabled

$toolsUsed += [ordered]@{
    name = 'powercfg & Event Logs'; source = 'Native Windows'; available = $true
    version = [string]$os.BuildNumber; command_executed = "powercfg /query; Get-WinEvent (last ${Days}d)"
}

# 3. Reliability Event Logs (with accurate current-boot WHEA-17 filtering & USB disk attribution!)
$usbDiskNums = @(Get-Disk | Where-Object { $_.BusType -eq 'USB' } | ForEach-Object { [int]$_.Number })

$sysEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Id = @(17,41,51,129,153,1001,2004,4101); StartTime = $since } -ErrorAction SilentlyContinue)
$evOom     = @($sysEvents | Where-Object { $_.Id -eq 2004 }).Count
$evBsod    = @($sysEvents | Where-Object { $_.Id -eq 1001 }).Count
$evKp41    = @($sysEvents | Where-Object { $_.Id -eq 41 }).Count
$evTdr     = @($sysEvents | Where-Object { $_.Id -eq 4101 }).Count
$evDisk51  = @($sysEvents | Where-Object { $_.Id -eq 51 }).Count
$evDisk129 = @($sysEvents | Where-Object { $_.Id -eq 129 }).Count
$evDisk153 = @($sysEvents | Where-Object { $_.Id -eq 153 }).Count

# Attribute disk events specifically to USB disks (UASPStor / USBSTOR / Harddisk<N>)
$usbAttributedDiskEvents = 0
foreach ($de in ($sysEvents | Where-Object { $_.Id -in @(51,129,153) })) {
    $isUsbEv = ($de.ProviderName -match 'UASPStor|USBSTOR')
    if (-not $isUsbEv -and $de.Message -match 'Harddisk(\d+)') {
        $dn = [int]$Matches[1]
        if ($usbDiskNums -contains $dn) { $isUsbEv = $true }
    }
    if ($isUsbEv) { $usbAttributedDiskEvents++ }
}

# Fix WHEA-17 bug: only count events AFTER current boot+45s as current-session mid-session!
$evWheaAll = @($sysEvents | Where-Object { $_.Id -eq 17 }).Count
$evWheaCurrentBootMid = @($sysEvents | Where-Object { $_.Id -eq 17 -and $_.TimeCreated -ge $boot -and $_.TimeCreated -gt $boot.AddSeconds(45) }).Count
$evWheaCurrentBootInit = @($sysEvents | Where-Object { $_.Id -eq 17 -and $_.TimeCreated -ge $boot -and $_.TimeCreated -le $boot.AddSeconds(45) }).Count

$werEvents = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1001; StartTime = $since } -ErrorAction SilentlyContinue | Where-Object { $_.Message -match 'LiveKernelEvent' })
$wer193 = @($werEvents | Where-Object { $_.Message -match 'P1:\s*193\b' }).Count
$wer141 = @($werEvents | Where-Object { $_.Message -match 'P1:\s*141\b' }).Count
$appCrash = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = @(1000,1002); StartTime = $since } -ErrorAction SilentlyContinue)

if ($evOom -gt 0) {
    $findings += [ordered]@{
        id = 'PERF-001'; severity = 'high'; category = 'memory-exhaustion'
        title = "$evOom Out-of-Memory (Event 2004) events in last $Days days"
        evidence = "System Event 2004 count=$evOom"
        impact = 'Silent app/game exits and desktop window manager instability.'
        signals = @('oom_2004')
    }
}
if ($evWheaCurrentBootMid -gt 0) {
    $findings += [ordered]@{
        id = 'PERF-002'; severity = 'high'; category = 'pcie-stability'
        title = "$evWheaCurrentBootMid mid-session WHEA-17 PCIe errors since last boot"
        evidence = "WHEA-17 current-boot mid-session=$evWheaCurrentBootMid (init<=45s=$evWheaCurrentBootInit); ASPM_AC_Off=$aspmAcOff"
        impact = 'GPU/PCIe bus link renegotiation faults cause freezes and micro-stutters.'
        signals = @('whea_17_mid_session')
    }
}
if (($wer193 + $wer141) -ge 10) {
    $findings += [ordered]@{
        id = 'PERF-003'; severity = 'medium'; category = 'gpu-watchdog'
        title = "Elevated DirectX/GPU LiveKernelEvents ($wer193 x 0x193, $wer141 x 0x141 in ${Days}d)"
        evidence = "WER LiveKernelEvent 0x193=$wer193; 0x141=$wer141; AppCrashTotal=$($appCrash.Count)"
        impact = 'Indicates intermittent GPU watchdog timeouts under heavy 3D/VRAM load or overlay contention.'
        signals = @('wer_gpu_watchdog')
    }
}
if (($evDisk51 + $evDisk129 + $evDisk153) -gt 0) {
    $findings += [ordered]@{
        id = 'PERF-004'; severity = 'high'; category = 'storage-io-resets'
        title = "Storage I/O resets detected in last ${Days}d (51:$evDisk51, 129:$evDisk129, 153:$evDisk153; USB-attributed:$usbAttributedDiskEvents)"
        evidence = "Event 51=$evDisk51; Event 129=$evDisk129; Event 153=$evDisk153; USB_Attributed=$usbAttributedDiskEvents; USB_Suspend_AC_Off=$usbAcOff"
        impact = 'Causes sudden hangs or 0xc0000006/0xc0000005 crashes for apps/games hosted on affected drive.'
        signals = @('storage_io_resets')
    }
}

# 4. Passive LibreHardwareMonitor WMI check (read-only if already running)
$lhmSensors = @(Get-CimInstance -Namespace 'root\LibreHardwareMonitor' -ClassName 'Sensor' -ErrorAction SilentlyContinue)
$toolsUsed += [ordered]@{
    name = 'LibreHardwareMonitor WMI'; source = 'LibreHardwareMonitor/LibreHardwareMonitor'
    available = ($lhmSensors.Count -gt 0); version = ''
    command_executed = 'Get-CimInstance -Namespace root\LibreHardwareMonitor -ClassName Sensor'
}
if ($lhmSensors.Count -eq 0) {
    $limitations += 'LibreHardwareMonitor is not running; live CPU/GPU thermal sensors unavailable (not auto-installed to avoid kernel drivers).'
}

$status = 'healthy'
if (@($findings | Where-Object { $_.severity -eq 'critical' }).Count -gt 0) { $status = 'critical' }
elseif (@($findings | Where-Object { $_.severity -in @('high','medium') }).Count -gt 0) { $status = 'warning' }
elseif ($findings.Count -gt 0) { $status = 'info' }

$payload = [ordered]@{
    module = 'performance-audit'
    schema_version = '1.0.0'
    timestamp_utc = (Get-Date).ToUniversalTime().ToString('o')
    host = [ordered]@{ os = $os.Caption; os_build = [string]$os.BuildNumber; is_admin = $isAdmin }
    mode = 'read-only-light'
    tools_used = $toolsUsed
    permissions = [ordered]@{ ran_elevated = $isAdmin; elevated_only_checks_skipped = $skippedAdmin }
    status = $status
    metrics = [ordered]@{
        cpu_name = $cpu.Name.Trim()
        cpu_cores = $cpu.NumberOfCores
        cpu_threads = $cpu.NumberOfLogicalProcessors
        cpu_usage_pct = $cpuPct
        power_scheme = $scheme
        pcie_aspm_ac_off = $aspmAcOff
        usb_selective_suspend_ac_off = $usbAcOff
        gamedvr_enabled = $gdvr
        game_mode_enabled = $gm
        event_counts_last_days = [ordered]@{
            window_days = $Days
            oom_2004 = $evOom
            bsod_1001 = $evBsod
            kernel_power_41 = $evKp41
            gpu_tdr_4101 = $evTdr
            whea_17_total = $evWheaAll
            whea_17_mid_session = $evWheaCurrentBootMid
            whea_17_boot_init = $evWheaCurrentBootInit
            disk_51 = $evDisk51
            disk_129 = $evDisk129
            disk_153 = $evDisk153
            usb_attributed_disk_events = $usbAttributedDiskEvents
            wer_0x193 = $wer193
            wer_0x141 = $wer141
            app_crash_hang_1000_1002 = $appCrash.Count
        }
    }
    findings = $findings
    limitations = $limitations
}

$outDir = Split-Path -Parent $OutputPath
if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
[IO.File]::WriteAllText($OutputPath, ($payload | ConvertTo-Json -Depth 8), (New-Object Text.UTF8Encoding($false)))
Write-Output $OutputPath
