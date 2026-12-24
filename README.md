# 🩺 Windows PC Doctor `v2.1.0` — Modular AI Agent Diagnostic Suite

[![CI](https://github.com/KHALEDRABBAH/windows-pc-doctor/actions/workflows/ci.yml/badge.svg)](https://github.com/KHALEDRABBAH/windows-pc-doctor/actions/workflows/ci.yml)
[![Release: v2.1.0](https://img.shields.io/badge/Release-v2.1.0-2563EB.svg)](./CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6.svg)](#)
[![Agent Skills Standard](https://img.shields.io/badge/Agent%20Skill-Antigravity%20%7C%20Claude%20%7C%20Cursor%20%7C%20Codex-7C3AED.svg)](#installation--quick-run)
[![Read-Only First](https://img.shields.io/badge/Safety-AST%20Verified%20Read--Only%20First-16A34A.svg)](#iron-safety-laws)

> **Turn any AI coding agent into a Senior Windows Systems & Reliability Engineer.**  
> Production-hardened **`v2.1.0`**: combines our **7-phase guided `windows-pc-doctor` runbook** with **6 independent read-only JSON diagnostic skills**, a **false-positive-hardened Cross-Module Root-Cause Correlation Engine** (with `confirmed` / `likely` / `inconclusive` confidence tiers), **GitHub Actions CI regression tests**, a **12-repository tool evaluation matrix**, and **4-week longitudinal real-world proof**.

🌐 **[اقرأ الدليل الكامل بالعربية (README.ar.md)](./README.ar.md)** | 🤖 **[AI Index (`llms.txt`)](./llms.txt)** | 📦 **[Verifiable JSON Sample](./examples/anonymized-audit-archive/unified_health_report.sample.json)** | ⭐ **[Leave a Review!](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**

---

## 🆕 Production Hardening in `v2.1.0`

- **P0 Worst-Case Overall Status:** `overall_status` computes the worst severity across **all 6 modules, all standalone critical/high findings, and all correlations** — disabled Defender (`SEC-001`) or failing disks (`HW-001`) can never be masked as `healthy`.
- **Anti-False-Positive Correlation & `inconclusive` Confidence:** Says *"insufficient evidence"* instead of inventing root causes (requires exact vendor/product match for `CORR-005`, USB disk attribution for `CORR-002`, current-boot `WHEA-17` windowing for `CORR-003`, and honest 3-state RAM channel detection `dual_or_multi_channel_likely` / `single_channel_likely` / `unknown`).
- **Real Optional CLI Wiring:** Actually executes `osqueryi --json`, `gdu -n -o -` / `czkawka_cli big` (`-DeepScan`), and elevated `smartctl -H -A -j` when present — with zero-install native fallbacks when absent.
- **Safe Backup Installer + Standalone Shared Runtime:** `install.ps1` backs up previous skills to `.backups\<timestamp>\` and deploys `%USERPROFILE%\.windows-pc-doctor-runtime` so `pc-health-orchestrator` runs standalone without the repo.
- **GitHub Actions CI + Synthetic Regression Fixtures:** Automated `windows-latest` CI validates AST read-only safety, real JSON Schema conformance, P0 standalone-critical guard, anti-false-positive guard, live smoke execution, and zero-PII leaks on every commit.

---

## 📊 Longitudinal Real-World Results (Before → Day 1 → Week 2 → Week 4)

Full anonymized case study in [`examples/sample-audit-walkthrough.md`](./skills/windows-pc-doctor/examples/sample-audit-walkthrough.md):

| Metric | Before Audit | After Day 1 | Week 2 Check | Week 4 Check (`v2.0.0`) |
| :--- | :---: | :---: | :---: | :---: |
| **`C:` Free Space** | `7.38 GB` | **`49.50 GB`** (`+42.1 GB`) | `23.48 GB` *(projects added)* | **`17.43 GB`** (`+5.46 GB` safe clean) |
| **OOM Crashes (`Event 2004`)** | `41` | **`0`** | **`0`** | **`0`** *(4 weeks clean!)* |
| **Mid-Session `WHEA-17`** | `155` | **`0`** | **`0`** | **`0`** *(4 weeks clean!)* |
| **BSOD (`1001`) / Hard Reset (`41`)** | Present | **`0`** | **`0`** | **`0`** |
| **Chrome `OptGuideOnDeviceModel`** | `3.98 GB` | **`0 GB`** | **`0 GB`** | **`0 GB`** |
| **Delivery Optimization / Month** | `10–15 GB` | Metered ON | **`0.73 GB`** | **`2.11 GB`** *(caught new Wi-Fi)* |
| **Unintended Data Loss** | — | **`0`** | **`0`** | **`0`** |

---

## 🧭 Modular Architecture

```mermaid
flowchart TD
    O["pc-health-orchestrator\n(correlate_and_report.ps1)"] --> S1["1. security-audit\n(Defender, Ports, Signatures, osqueryi*)"]
    O --> S2["2. disk-space-audit\n(Volumes, Temp/Dumps, gdu*/czkawka*)"]
    O --> S3["3. performance-audit\n(psutil, ASPM/USB, Event Logs, WER)"]
    O --> S4["4. ram-audit\n(psutil, Commit, DIMMs, Pagefile Trap)"]
    O --> S5["5. software-updates-audit\n(Read-Only winget upgrade)"]
    O --> S6["6. hardware-health-audit\n(SMART/PhysicalDisk, GPU, Battery, smartctl*)"]
    S1 & S2 & S3 & S4 & S5 & S6 --> J["Structured JSON\n(module-output.schema.json)"]
    J --> C["Cross-Module Root-Cause\nCorrelation Engine"]
    C --> R["Unified PC_HEALTH_REPORT.md\n+ Prioritized 6-Field Fix Contracts"]
```
*\*Optional CLI tools are used only if already installed or explicitly opted-in (`-DeepScan`); zero blind installs!*

---

## 🚀 Installation & Quick Run

Works with **Antigravity**, **Claude Code**, **Cursor**, **Codex CLI**, **Gemini CLI**, and any `SKILL.md`-compatible agent!

### Option 1 — Universal One-Command Installer (PowerShell)
```powershell
git clone https://github.com/KHALEDRABBAH/windows-pc-doctor.git
cd windows-pc-doctor
.\install.ps1            # Installs windows-pc-doctor + orchestrator + 6 modular skills
.\install.ps1 -Target all
```

### Option 2 — Run the Modular Read-Only Diagnostic Engine Directly
```powershell
# Runs all 6 independent read-only modules + cross-module correlation -> reports/PC_HEALTH_REPORT.md
.\scripts\correlate_and_report.ps1 -RunAllModules

# Run automated safety, AST, JSON schema & zero-PII validation suite:
.\tests\validate-skill.ps1
```

### Option 3 — Skills CLI (`npx skills`)
```bash
npx skills add KHALEDRABBAH/windows-pc-doctor
```

---

## 🛡️ Iron Safety Laws

- **AST-Verified Read-Only Scripts:** Automated tests inspect every PowerShell AST command node to guarantee zero mutating cmdlets exist in any diagnostic script.
- **No Fake Optimizations:** Zero arbitrary registry tweaks, zero forced RAM cleaners, zero blind Windows service disabling, zero unknown-file deletion.
- **Protected Zones Always Guarded:** Never auto-touches `.ssh`, `.cache`, `.docker`, `.ollama`, `.anaconda-desktop`, `.gemini`, browser logins/cookies, `Prefetch`, or personal project folders.
- **Companion Portable Cleaner:** Pair with [KHALEDRABBAH/universal-windows-cleanup](https://github.com/KHALEDRABBAH/universal-windows-cleanup) for safe recurring maintenance.

---

## ❓ Frequently Asked Questions (FAQ)

- **How is Windows PC Doctor different from generic Windows PC cleaners or debloaters?**  
  Generic cleaners blindly delete `Prefetch`, `.cache`, or disable Windows services. Windows PC Doctor is a **read-only-first forensic diagnostic suite**: it proves root causes via Event Logs, CIM, `psutil`, and `winget` first, declares `inconclusive` when evidence is insufficient, and requires explicit user approval + rollback instructions for every remediation.
- **Does Windows PC Doctor modify, delete, or install anything automatically?**  
  No. All diagnostic scripts are verified **100% read-only** via PowerShell AST inspection in GitHub Actions CI. Optional tools (`osqueryi`, `gdu`, `czkawka_cli`, `smartctl`) are never auto-installed.
- **Which AI coding agents and Windows versions are supported?**  
  Works on Windows 10 and Windows 11 (PowerShell 5.1+) with **Antigravity**, **Claude Code**, **Cursor**, **Codex CLI**, **Gemini CLI**, or standalone via PowerShell.

---

## ⭐ Share Your Review & Contribute!

- 📝 **[Leave a Review & Post Your Before/After Results](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**
- 💡 **[Submit a New Real-World Windows Pitfall / Fix](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=pitfall-submission.yml)**
- 🐛 **[Report a Bug or False Positive](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml)**

## 📜 License

MIT © 2026 [Khaled Rabbah](https://github.com/KHALEDRABBAH)
