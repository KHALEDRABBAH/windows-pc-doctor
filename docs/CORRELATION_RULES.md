# Cross-Module Root-Cause Correlation Rules (`v2.1.0`)

Isolated metrics often mislead (e.g., "RAM is 80% used" is NOT a problem by itself; "Free RAM = better" is a myth). Equally dangerous is **over-correlating** two unrelated symptoms into a fake root cause.

## Core Correlation Principles
1. **Worst-Case Overall Status (P0 Safety):** `overall_status` is ALWAYS the worst severity across **all 6 module statuses, all standalone findings, and all correlations**. A disabled Windows Defender (`SEC-001`) or unhealthy disk (`HW-001`) ALWAYS yields `overall_status = critical`, even if 0 correlation rules match.
2. **Explicit Confidence Levels:** Every correlated finding declares `confidence`:
   - `confirmed`: Direct causal evidence links the modules.
   - `likely`: Strong multi-signal alignment; verify before hardware/config action.
   - `inconclusive`: Symptoms exist, but evidence is insufficient to assign a single root cause (never invent one!).

---

## Implemented Correlation Rules

| Rule ID | Correlated Modules | Strict Trigger Condition | Confidence & Behavior |
| :--- | :--- | :--- | :--- |
| **CORR-001** | `ram-audit` + `disk-space-audit` + `performance-audit` | `usb_pagefile_trap` OR `active_pagefiles == 0` OR (`oom_2004 > 0` AND (`commit_pct >= 75%` OR `c_free_gb < 15`)) | `confirmed` when pagefile/commit failure is proven; `inconclusive` if only historical `oom_2004` exists while current pagefile/commit is healthy. |
| **CORR-002** | `hardware-health-audit` + `disk-space-audit` + `performance-audit` | `has_external_usb_disk` AND `usb_attributed_disk_events > 0` (`UASPStor`/`USBSTOR`/USB disk number match) | `confirmed` only when Event Log events actually map to a USB disk; `inconclusive` if Disk `51/129/153` occurred without USB attribution. |
| **CORR-003** | `performance-audit` + `hardware-health-audit` | `has_discrete_gpu` AND (`whea_17_mid_session > 0` strictly `>= last_boot` and `> last_boot + 45s` OR `WER 0x193 + 0x141 >= 10`) | Separates benign cold-boot `WHEA-17` ticks (`<=45s`) and ignores prior-boot sessions. |
| **CORR-004** | `disk-space-audit` + `ram-audit` | `c_free_gb < 20` OR `c_free_pct < 10` | Distinguishes **Crash/Temp-Induced Pressure** (`CrashDumps >= 500 MB` or `Temp >= 1024 MB`) from general data growth; only suggests archiving to a secondary internal drive if one with `>= 20 GB` free is actually detected! |
| **CORR-005** | `security-audit` + `software-updates-audit` | A `HashMismatch` startup binary's product/company/name token **directly matches** a pending `winget` package | Zero false linking! Unrelated `HashMismatch` and unrelated `winget` updates remain separate findings. |
| **CORR-006** | `ram-audit` + `performance-audit` | `channel_mode == "single_channel_likely"` (1 DIMM in `>= 2` SMBIOS slots, non-soldered) AND `used_ram_pct >= 75%` AND `heavy_memory_suites_count >= 5` (`>= 300 MB` each) | Never guesses single-channel on soldered/LPDDR or single-slot systems (`channel_mode = "unknown"`). |
