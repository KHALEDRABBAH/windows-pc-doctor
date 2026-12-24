---
name: disk-space-audit
description: >-
  Independent, strictly read-only disk space & storage-pressure diagnostic skill.
  Audits all fixed & external volumes (bus type, free GB, free %), targeted safe
  reclaimable caches (Temp, CrashDumps, Recycle Bin), and optionally runs gdu or
  czkawka_cli ONLY when -DeepScan is explicitly requested. Emits structured JSON.
---

# Disk Space Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary (Low-Resource Default):** Native Windows `Get-Volume`, `Get-Partition`, `Get-Disk`, plus targeted size checks on safe diagnostic folders (`Temp`, `CrashDumps`, `SoftwareDistribution`) — completes in <2 seconds with minimal I/O.
- **Optional Deep Scan (`-DeepScan`):** `gdu` (`dundee/gdu`, MIT) for fast tree sizing and `czkawka_cli` (`qarmin/czkawka`, MIT) for duplicate/large-file discovery. Strictly opt-in to prevent routine disk thrashing.
- **Rejected:** `bleachbit/bleachbit` (destructive cleaner by design; violates read-only diagnostic separation).

## Execution
```powershell
.\scripts\run_disk_space_audit.ps1 -OutputPath ..\..\reports\disk-space-audit.json
```

## Permissions, Limitations & Side Effects
- **Permissions:** Standard User (Admin required only if querying `C:` dirty bit).
- **Limitations:** Default light mode inspects volumes and known cache paths rather than walking every file on `C:`. Pass `-DeepScan` only when deeper directory breakdowns are needed.
- **Side Effects:** None (100% read-only; never deletes or modifies files).
