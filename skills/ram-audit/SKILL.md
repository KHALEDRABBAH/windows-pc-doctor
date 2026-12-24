---
name: ram-audit
description: >-
  Independent, strictly read-only RAM & Virtual Memory diagnostic skill powered
  by psutil (giampaolo/psutil) and Windows CIM. Audits Used vs Available vs
  Commit Charge, Non-Paged Pool, DIMM Single/Dual-Channel topology, Pagefile
  Registry vs Active allocation (exposing silently ignored USB pagefiles), and
  top memory-consuming process suites. Emits structured JSON.
---

# RAM Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary:** `psutil` (`giampaolo/psutil`, BSD-3-Clause) + Windows CIM (`Win32_OperatingSystem`, `Win32_PhysicalMemory`, `Win32_PageFileUsage`).
- **Philosophy:** Never assumes "more Free RAM = faster PC" and never recommends fake RAM cleaners or disabling Memory Compression / Pagefile.

## Execution
```powershell
.\scripts\run_ram_audit.ps1 -OutputPath ..\..\reports\ram-audit.json
```

## Permissions, Limitations & Side Effects
- **Permissions:** Standard User.
- **Limitations:** Cannot inspect private memory of elevated `SYSTEM` processes without Admin.
- **Side Effects:** None (100% read-only).
