# Changelog

All notable changes to **Windows PC Doctor** will be documented in this file.

## [2.1.1] - 2026-12-24

### Fixed (Diagnostic Correctness & Reliability)
- **P0 — Disk Health `Unknown` Separation & `smartctl` SMART Findings (`run_hardware_health_audit.ps1`):** Separates `Healthy`, `Warning` (`HW-003` medium), `Unhealthy/Failed` (`HW-001` critical), and `Unknown` (`HW-004` info — never misreports an unreadable USB bridge as a critical disk failure!). Also wires `smartctl` `smart_status.passed = false` directly into `HW-SMART-FAIL` (`critical`) + `FIX-HW-SMART-FAIL`.
- **P0 — Stale Diagnostic Report Prevention (`correlate_and_report.ps1`):** Introduces per-run `run_id` and atomic run-scoped `.tmp.json` verification (checks exit code `0` + `timestamp_utc >= $runStartUtc` before replacing final module JSONs; refuses to silently reuse stale reports on module failure) plus `MaxAgeHours` freshness warnings.
- **P1 — Shared Runtime Backup (`install.ps1`):** Backs up previous `%USERPROFILE%\.windows-pc-doctor-runtime` contents to `.backups\<timestamp>\` before upgrading (zero blind deletions).
- **P1 — Full JSON Schema Validation & All-6 Live Module Smoke Tests (`validate-skill.ps1` + `ci.yml`):** Validates all 6 live module JSON outputs against `schemas/module-output.schema.json` (structural + Python `jsonschema.Draft202012Validator` in CI) and adds P0 regression tests for Disk `Unknown`, `smartctl` failure, and stale JSON detection.
- **P1/P2 — Real Tool Output Merging & Scope Honesty:** Streams `czkawka_cli big` stdout directly into `deep_scan.czkawka_largest_files` (zero leftover temp files), cross-checks `osqueryi` startup items into deduplicated `SEC-OSQ-001` findings, tightens `CORR-002`/`CORR-003` causal confidence to `likely`, and documents `winget` user-space vs OS/driver/BIOS update boundaries.

## [2.1.0] - 2026-12-24

### Fixed (Production-Readiness Hardening)
- **P0 — Unified `overall_status` Fix (`scripts/correlate_and_report.ps1`):** `overall_status` now computes the worst severity across **all 6 module statuses, all standalone findings, and all correlations** — ensuring standalone critical alerts (e.g., disabled Windows Defender `SEC-001` or failing SMART disk `HW-001`) can NEVER be masked as `healthy`.
- **P1 — Real Optional CLI Execution:** Wired actual read-only execution for `osqueryi --json` (`security-audit`), `gdu -n -o -` & `czkawka_cli big` under `-DeepScan` (`disk-space-audit`), and elevated `smartctl --scan -j` / `-H -A -j` (`hardware-health-audit`), with clean native fallbacks when absent.
- **P1 — Anti-False-Positive Correlation Rules (`CORR-001`–`CORR-006`) + Confidence Tiers (`confirmed` / `likely` / `inconclusive`):**
  - `CORR-001`: Distinguishes proven pagefile/commit failure (`confirmed`) from historical OOM with healthy current pagefile (`inconclusive`).
  - `CORR-002`: Attributes `Disk 51/129/153` events specifically to USB disks (`UASPStor`/`USBSTOR`/USB disk number) instead of blaming USB blindly.
  - `CORR-003`: Fixes `WHEA-17` mid-session filter to count strictly events since current boot (`>= $boot` and `> $boot + 45s`).
  - `CORR-004`: Enforces `CrashDumps >= 500 MB` / `Temp >= 1024 MB` distinction and checks whether a secondary internal drive with `>= 20 GB` free actually exists before suggesting archiving.
  - `CORR-005`: Only correlates `HashMismatch` with `winget` when product/company/name tokens match a pending package.
  - `CORR-006` + **RAM Channel Accuracy:** Replaced naive 1-DIMM assumption with honest 3-state `channel_mode` (`dual_or_multi_channel_likely`, `single_channel_likely`, `unknown` for soldered/LPDDR/single-slot boards) and enforces `>= 5` heavy suites (`>= 300 MB`).
- **P1 — Safe Installer & Standalone Shared Runtime (`install.ps1`):** Adds timestamped `.backups\<timestamp>\` before replacing existing skills and installs a standalone Shared Runtime (`%USERPROFILE%\.windows-pc-doctor-runtime`) so `pc-health-orchestrator` works without the cloned repo.

### Added (Testing, CI & GEO/SEO)
- **GitHub Actions CI (`.github/workflows/ci.yml`):** Runs full AST read-only safety, JSON schema conformance, synthetic fixture regression tests (P0 critical guard, anti-false-positive guard, multi-module correlation guard), live smoke execution, and zero-PII audit on `windows-latest`.
- **Verifiable Anonymized JSON Archive (`examples/anonymized-audit-archive/unified_health_report.sample.json`).**
- **GEO & SEO Trust Assets:** `llms.txt` (AI search/crawler index), `CITATION.cff`, `.github/SECURITY.md`, and structured FAQ in `README.md` / `README.ar.md`.

## [2.0.0] - 2026-12-24
- Introduced modular 6-skill read-only JSON architecture, `pc-health-orchestrator`, `schemas/module-output.schema.json`, 12-repo `TOOL_EVALUATION_MATRIX.md`, `CORRELATION_RULES.md`, and 4-week longitudinal walkthrough.

## [1.0.0] - 2026-11-29
- Initial release of `windows-pc-doctor` 7-phase diagnostic skill, 5 read-only PowerShell scripts, 5 forensic reference guides, templates, bilingual docs, and GitHub issue templates.
