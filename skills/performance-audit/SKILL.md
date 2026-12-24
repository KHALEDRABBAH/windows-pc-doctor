---
name: performance-audit
description: >-
  Independent, strictly read-only performance & reliability diagnostic skill.
  Collects CPU utilization, active power plan (PCIe ASPM & USB Selective Suspend),
  GameDVR/Game Mode state, last 14-day reliability Event Logs (OOM 2004, WHEA-17
  cold-boot vs mid-session, Disk 51/129/153, GPU TDR 4101, WER 0x193/0x141), and
  optional passive LibreHardwareMonitor WMI sensors. Emits structured JSON.
---

# Performance Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary:** `psutil` (`giampaolo/psutil`, BSD-3-Clause) + Native Windows `powercfg`, `Get-WinEvent`, and CIM. Lightweight (<1s CPU sample), zero daemon.
- **Optional Passive Sensor Read:** `LibreHardwareMonitor` WMI (`root\LibreHardwareMonitor`) ONLY if already running — never auto-installed due to kernel driver requirements.
- **Optional Wrapper:** `glances` (`nicolargo/glances`, LGPL-3.0) noted if present, not required.
- **Rejected:** `phoronix-test-suite` (heavy active stress benchmarking; violates low-resource read-only diagnostics).

## Execution
```powershell
.\scripts\run_performance_audit.ps1 -Days 14 -OutputPath ..\..\reports\performance-audit.json
```

## Permissions, Limitations & Side Effects
- **Permissions:** Standard User.
- **Limitations:** Temperature telemetry requires an existing sensor provider (e.g., LibreHardwareMonitor running); native Windows WMI thermal zones are often unpopulated on consumer laptops.
- **Side Effects:** None (100% read-only; no power plan or registry changes).
