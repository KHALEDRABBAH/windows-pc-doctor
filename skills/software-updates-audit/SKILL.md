---
name: software-updates-audit
description: >-
  Independent, strictly read-only software & OS update inventory skill powered
  by Microsoft winget-cli (winget upgrade). Lists outdated installed packages
  without installing, upgrading, or modifying anything. Emits structured JSON.
---

# Software Updates Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary:** `winget` (`microsoft/winget-cli`, MIT) — pre-installed on Windows 11; `winget upgrade` (with no package ID) is strictly a read-only inventory query.
- **Rejected (Default):** `topgrade-rs/topgrade` (designed for mutating multi-package-manager upgrades; unnecessary for read-only Windows inventory).

## Execution
```powershell
.\scripts\run_software_updates_audit.ps1 -OutputPath ..\..\reports\software-updates-audit.json
```

## Permissions, Limitations & Scope Boundaries
- **Permissions:** Standard User.
- **Scope Boundary:** Audits **user-space application updates** registered in `winget`/ARP only. Does **NOT** cover Windows OS Cumulative Updates (Windows Update), Microsoft Store auto-updates, GPU/chipset device drivers, BIOS/UEFI firmware, or OEM updaters (e.g., Dell Command Update / Lenovo Vantage).
- **Limitations:** Requires network connectivity to refresh the winget catalog; apps reporting `Unknown` version cannot be diffed automatically.
- **Side Effects:** Refreshes local winget index cache if expired; installs/modifies ZERO packages.
