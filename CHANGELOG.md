# Changelog

All notable changes to **Windows PC Doctor** will be documented in this file.

## [2.0.0] - 2026-12-24

### Added
- **Modular 6-Skill + Orchestrator Architecture (`skills/`):**
  - `security-audit`: Read-only Defender, public TCP ports, Authenticode startup signature/orphan checks, optional `osqueryi`.
  - `disk-space-audit`: Read-only volume & bus-type inventory, safe cache sizing, opt-in `-DeepScan` (`gdu`/`czkawka_cli`).
  - `performance-audit`: Lightweight `psutil` CPU telemetry, `powercfg` ASPM/USB checks, 14-day reliability Event Logs (`2004`, `WHEA-17`, `51/129/153`, `4101`, `WER 0x193/0x141`), passive `LibreHardwareMonitor` WMI check.
  - `ram-audit`: `psutil` + Windows CIM Commit Charge, DIMM Single/Dual-Channel topology, Pagefile truth check (USB trap detector).
  - `software-updates-audit`: Strictly read-only `winget upgrade` inventory.
  - `hardware-health-audit`: `Get-PhysicalDisk` / `Get-StorageReliabilityCounter`, GPU/Battery inventory, optional `smartctl -j`.
  - `pc-health-orchestrator` + `scripts/correlate_and_report.ps1`: Cross-module root-cause correlation engine (`CORR-001`–`CORR-006`) emitting `unified_health_report.json` and `PC_HEALTH_REPORT.md` with mandatory 6-field remediation contracts (`evidence`, `expected_impact`, `risks`, `prerequisites`, `user_approval_required`, `rollback_instructions`).
- **Shared JSON Contract (`schemas/module-output.schema.json`)** for all 6 independent diagnostic skills.
- **12-Repository Tool Evaluation Matrix (`docs/TOOL_EVALUATION_MATRIX.md`)** and **Correlation Rules (`docs/CORRELATION_RULES.md`)**.
- **Longitudinal 2-Week & 4-Week Verified Results** documented in `README.md`, `README.ar.md`, and `examples/sample-audit-walkthrough.md`.

### Improved
- Upgraded `install.ps1` to install all 8 skills (`windows-pc-doctor`, `pc-health-orchestrator`, and the 6 independent audit skills).
- Upgraded `tests/validate-skill.ps1` with AST-level strictly read-only command inspection across all diagnostic scripts and full zero-PII enforcement.

## [1.0.0] - 2026-11-29

### Added
- Initial release of `windows-pc-doctor` 7-phase diagnostic skill, 5 read-only PowerShell audit scripts, 5 forensic reference manuals, reusable templates, bilingual documentation, and GitHub review templates.
