# 🩺 Windows PC Doctor `v2.0.0` — Modular AI Agent Diagnostic Suite

[![Release: v2.0.0](https://img.shields.io/badge/Release-v2.0.0-2563EB.svg)](./CHANGELOG.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6.svg)](#)
[![Agent Skills Standard](https://img.shields.io/badge/Agent%20Skill-Antigravity%20%7C%20Claude%20%7C%20Cursor%20%7C%20Codex-7C3AED.svg)](#installation)
[![Read-Only First](https://img.shields.io/badge/Safety-AST%20Verified%20Read--Only%20First-16A34A.svg)](#iron-safety-laws)

> **Turn any AI coding agent into a Senior Windows Systems & Reliability Engineer.**  
> Now upgraded to **`v2.0.0`**: combines our **7-phase guided `windows-pc-doctor` runbook** with a **modular 6-skill read-only JSON diagnostic architecture + Cross-Module Root-Cause Correlation Engine**, backed by a **12-repository tool evaluation matrix** and **4-week longitudinal real-world proof**.

🌐 **[اقرأ الدليل الكامل بالعربية (README.ar.md)](./README.ar.md)** | ⭐ **[Leave a Review & Share Your Results!](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**

---

## 🆕 What's New in `v2.0.0`

1. **6 Independent Read-Only JSON Audit Skills (`skills/`):**
   - `security-audit` · `disk-space-audit` · `performance-audit` · `ram-audit` · `software-updates-audit` · `hardware-health-audit`
   - Every skill emits structured JSON conforming to [`schemas/module-output.schema.json`](./schemas/module-output.schema.json) and finishes in seconds with minimal CPU/disk load.
2. **Cross-Module Root-Cause Correlation Engine (`scripts/correlate_and_report.ps1`):**
   - Stops treating metrics in isolation! Correlates signals across all 6 modules ([`docs/CORRELATION_RULES.md`](./docs/CORRELATION_RULES.md)) to detect real root causes (e.g., correlating `Acrotray.exe HashMismatch` with a pending `winget` Acrobat update, or correlating USB `Disk 51/129/153` resets with near-full external partitions!).
   - Every proposed fix enforces a **6-field contract**: `evidence`, `expected_impact`, `risks`, `prerequisites`, `user_approval_required`, and `rollback_instructions`.
3. **12-Repository Tool Evaluation Matrix ([`docs/TOOL_EVALUATION_MATRIX.md`](./docs/TOOL_EVALUATION_MATRIX.md)):**
   - Audited `osquery`, `wazuh`, `czkawka`, `gdu`, `bleachbit`, `glances`, `LibreHardwareMonitor`, `phoronix-test-suite`, `psutil`, `winget-cli`, `topgrade`, and `smartmontools` — selecting only lightweight read-only tools and documenting why heavy/destructive tools were rejected.
4. **4-Week Longitudinal Proof:** Verified zero OOM/BSOD/mid-session WHEA regressions across 4 full weeks of daily gaming + AI development!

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

## ⭐ Share Your Review & Contribute!

- 📝 **[Leave a Review & Post Your Before/After Results](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**
- 💡 **[Submit a New Real-World Windows Pitfall / Fix](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=pitfall-submission.yml)**
- 🐛 **[Report a Bug or False Positive](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml)**

## 📜 License

MIT © 2026 [Khaled Rabbah](https://github.com/KHALEDRABBAH)
