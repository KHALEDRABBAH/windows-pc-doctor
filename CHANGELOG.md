# Changelog

All notable changes to **Windows PC Doctor** will be documented in this file.

## [1.0.0] - 2026-11-29

### Added
- **Core Universal Agent Skill (`skills/windows-pc-doctor/SKILL.md`):** 7-phase, hardware-adaptive Windows 10/11 diagnostic, forensic crash-solving, optimization, and security-audit workflow for all user profiles (Gamers, Developers/AI, Creators, Students/Office, Metered Wi-Fi).
- **5 Strictly Read-Only PowerShell Audit Scripts:**
  - `01_health_snapshot.ps1` (Hardware, RAM/Commit, Pagefile USB trap detection, SMART, Power Plan, Services)
  - `02_crash_forensics.ps1` (30-day Event Logs: `2004`, `WHEA-17`, `41`, `51/129/153`, `4101`, `1000/1002`, WER `0x193`, hung processes, dirty volumes)
  - `03_network_browser_audit.ps1` (Metered Wi-Fi, Delivery Optimization GB, Chrome/Edge/Brave `OptGuideOnDeviceModel`, extensions & performance flags)
  - `04_deep_c_security_scan.ps1` (Defender, public listening ports, unsigned/orphaned Startup Run keys, root `C:\*`, `ProgramData` leftovers, Appx Manifest true DisplayName)
  - `05_post_fix_verify.ps1` (Before/After post-reboot verification scorecard)
- **5 Deep Forensic & Safety Reference Guides:** Crash/Gaming Forensics, RAM/Bloatware/WSL2, Network & Browser Diet, Safe Cleanup Engineering, and Consent & Fast Recovery Protocol.
- **3 Reusable Templates & 1 Real-World Walkthrough:** Adaptive `.wslconfig`, hardened self-elevating `.bat`+PowerShell polyglot template (UTF-8 no-BOM + CRLF + `LastIndexOf` safe marker), Executive Audit Report template, and anonymized benchmark case study (`+42.12 GB`, OOM `41 → 0`, WHEA-17 `155 → 0`).
- **Community & Automation Infrastructure:** Bilingual `README.md` / `README.ar.md`, multi-agent `install.ps1`, automated `tests/validate-skill.ps1` suite, and GitHub Issue templates for user reviews, pitfall submissions, and bug reports.
