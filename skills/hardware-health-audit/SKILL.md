---
name: hardware-health-audit
description: >-
  Independent, strictly read-only hardware health diagnostic skill. Audits
  physical disks (bus type, SMART HealthStatus, StorageReliabilityCounter wear/
  temperature/errors), GPU adapters & drivers, laptop battery health, and
  optionally queries smartctl (--scan -j / -H -A -j) when installed and elevated.
  Emits structured JSON conforming to module-output.schema.json.
---

# Hardware Health Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary (Zero-Install):** Native Windows Storage Management (`Get-PhysicalDisk`, `Get-StorageReliabilityCounter`), `Win32_VideoController`, `Win32_Battery`.
- **Optional Deep SMART:** `smartctl` (`smartmontools/smartmontools`, GPL-2.0) with `-j` JSON output when installed and running as Administrator.

## Execution
```powershell
.\scripts\run_hardware_health_audit.ps1 -OutputPath ..\..\reports\hardware-health-audit.json
```

## Permissions, Limitations & Side Effects
- **Permissions:** Standard User for `Get-PhysicalDisk` / GPU / Battery; **Administrator** required for raw SMART wear/temperature counters (`Get-StorageReliabilityCounter` / `smartctl`).
- **Limitations:** Some USB-to-SATA/NVMe bridge chips block SMART pass-through even with Admin.
- **Side Effects:** None (100% read-only; querying SMART may briefly wake a sleeping HDD).
