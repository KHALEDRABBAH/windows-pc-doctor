# Cross-Module Root-Cause Correlation Rules

Isolated metrics often mislead (e.g., "RAM is 80% used" is NOT a problem by itself; "Free RAM = better" is a myth). The **PC Health Orchestrator** correlates signals across all 6 JSON module outputs to detect true root causes before proposing any remediation.

---

## Implemented Correlation Rules

| Rule ID | Correlated Modules | Trigger Condition | True Root Cause Identified | Why Isolated Metrics Miss It |
| :--- | :--- | :--- | :--- | :--- |
| **CORR-001** | `ram-audit` + `disk-space-audit` + `performance-audit` | Pagefile configured on a USB drive OR (`Commit % >= 75%` + `C:` free `< 20 GB`) + `Event 2004 (OOM)` | **Virtual Memory / Commit Ceiling Exhaustion** | RAM alone looks "normal" when cached; Disk alone just looks "low"; together they prove Windows cannot expand commit space. |
| **CORR-002** | `hardware-health-audit` + `disk-space-audit` + `performance-audit` | External USB disk present + (`Event 51/129/153 > 0`) + USB volume free space `< 5%` or `USB Selective Suspend` enabled | **External USB Bus / Storage Instability** | App crashes (`0xc0000005` / `0xc0000006`) look like software bugs until correlated with `UASPStor 129` / `Disk 153` resets on the USB drive! |
| **CORR-003** | `performance-audit` + `hardware-health-audit` | (`WHEA-17 mid-session > 0` OR `WER 0x141/0x193 >= 10`) + discrete GPU present | **GPU / PCIe Watchdog & VRAM Pressure** | Distinguishes benign cold-boot `WHEA-17` ticks (`<=45s`) from active mid-session PCIe ASPM faults or GPU hardware timeouts (`0x141` / `0x193`). |
| **CORR-004** | `disk-space-audit` + `performance-audit` | `C:` free `< 15%` (or `< 20 GB`) + (`CrashDumps >= 500 MB` OR `Temp >= 1 GB`) | **Crash-Induced Disk Exhaustion Loop** | Repeated app crashes dump gigabytes into `%LOCALAPPDATA%\CrashDumps`, shrinking `C:` and worsening virtual memory/SSD write amplification. |
| **CORR-005** | `security-audit` + `software-updates-audit` | Outdated Defender signatures (`> 7 days`) OR unsigned/hash-mismatched startup binary + pending `winget` upgrades | **Patch & Integrity Drift** | Connects a `HashMismatch` or stale AV signature directly to actionable, official vendor updates/repairs rather than blind deletion. |
| **CORR-006** | `ram-audit` + `performance-audit` | Single-Channel RAM (`1 DIMM` populated) + `RAM used >= 75%` + heavy multitasking (`>= 5` browser/IDE suites > 300 MB) | **Single-Channel Memory Bandwidth & Capacity Bottleneck** | Prevents fake "RAM cleaner" recommendations; explains that real relief comes from closing unused browser profiles or adding a matching second DIMM. |
