# Security Policy

## Read-Only Safety Guarantee

All diagnostic scripts in `skills/*/scripts/*.ps1` and `scripts/correlate_and_report.ps1` are engineered to be **100% read-only**. This invariant is enforced automatically on every push and pull request via PowerShell AST (`CommandAst`) inspection in `.github/workflows/ci.yml` (`tests/validate-skill.ps1`).

- No diagnostic script deletes files, modifies the Windows Registry, stops services/processes, or installs/upgrades packages.
- Optional third-party CLI tools (`osqueryi`, `gdu`, `czkawka_cli`, `smartctl`) are **never** downloaded or installed automatically.
- `LibreHardwareMonitor` is **never** installed automatically to avoid introducing third-party kernel sensor drivers.

## Reporting a Vulnerability or False Positive

If you discover a security concern, unsafe command pattern, PII leak, or diagnostic false positive:
1. Open a [Bug Report](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml) for non-sensitive issues.
2. For sensitive security reports, use GitHub's **Private Vulnerability Reporting** under the **Security** tab of this repository.
