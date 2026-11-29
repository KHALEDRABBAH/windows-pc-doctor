# 🩺 Windows PC Doctor — Universal AI Agent Skill

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](./LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%20%7C%2011-0078D6.svg)](#)
[![Agent Skills Standard](https://img.shields.io/badge/Agent%20Skill-Antigravity%20%7C%20Claude%20%7C%20Cursor%20%7C%20Codex-7C3AED.svg)](#installation)
[![Read-Only First](https://img.shields.io/badge/Safety-Read--Only%20First%20%26%20Zero%20Auto--Delete-16A34A.svg)](#iron-safety-laws)

> **Turn any AI coding agent into a Senior Windows Systems & Reliability Engineer.**  
> A complete, battle-tested, **hardware-adaptive** 7-phase diagnostic, crash-forensics, RAM/disk/network optimization, and security-audit skill built for **all Windows 10/11 users** — gamers, developers, AI builders, creators, students, and office PCs.

🌐 **[اقرأ الدليل الكامل بالعربية (README.ar.md)](./README.ar.md)** | ⭐ **[Leave a Review & Share Your Before/After Results!](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**

---

## ✨ Why This Skill Exists

Most generic "PC speedup" prompts or old `.bat` cleaners give outdated advice (`#optimization-guide-on-device-model` was removed in Chrome 158!), delete `C:\Windows\Prefetch` (slowing boot), or wipe `%USERPROFILE%\.cache` (destroying gigabytes of developer/AI environments).

**Windows PC Doctor** encodes real-world forensic engineering:
- **Strictly Read-Only First:** Runs 5 lightweight PowerShell diagnostic scripts with **zero changes** to your PC before explaining every root cause with exact Windows Event IDs.
- **Hardware & Profile Adaptive:** Automatically adapts Pagefile, `.wslconfig`, VRAM, and cleanup advice to *your* exact RAM (`8 / 16 / 32 / 64 GB`), GPU, NVMe/USB drives, and user profile (**Gamer**, **Developer/AI**, **Creator**, **Office/Student**, **Metered Wi-Fi**).
- **Zero Ambiguity Consent:** Separates every recommendation into **Group A (Safe Leftovers)**, **Group B (Optional Apps — pick individually)**, and **Group C (Protected — never touched)**, with `.bak` backups before any config tweak.

---

## 📊 Proven Real-World Results (Anonymized Benchmark)

See the full 7-phase case study in [`examples/sample-audit-walkthrough.md`](./skills/windows-pc-doctor/examples/sample-audit-walkthrough.md):

| Metric | Before | After | Impact |
| :--- | :---: | :---: | :--- |
| **`C:` Free Space** | `7.38 GB` | **`49.50 GB`** | **`+42.12 GB` reclaimed safely** |
| **Free Physical RAM** | `1.37 GB` | **`4.93–7.14 GB`** | **3.5×–5× more headroom** |
| **Commit Charge** | `77%` | **`33%`** | **Zero OOM throttling** |
| **OOM Crashes (`Event 2004`)** | `41` | **`0`** | **100% eliminated** |
| **Mid-Session GPU `WHEA-17`** | `155` | **`0`** | **100% eliminated** |
| **Unintended Data Loss** | — | **`0`** | **100% safe** |

---

## 🧭 The 7-Phase Guided Journey

```mermaid
flowchart LR
    P0["Phase 0\nUser Profile Intake"] --> P1["Phase 1\nRead-Only Health Snapshot"]
    P1 --> P2["Phase 2\nCrash & Gaming Forensics"]
    P2 --> P3["Phase 3\nNetwork & Browser Diet"]
    P3 --> P4["Phase 4\nFull C:\\ Security & Bloat Scan"]
    P4 --> P5["Phase 5\nItemized Consent & Safe Fixes"]
    P5 --> P6["Phase 6\nLive Game/App Triage"]
    P6 --> P7["Phase 7\nPost-Reboot Verification"]
```

### Real Windows Pitfalls Built Into This Skill
1. **The USB Pagefile Trap:** Windows *silently ignores* pagefiles assigned to external USB drives — causing silent game/browser OOM crashes (`Event 2004`). Detected automatically!
2. **PCIe ASPM & DirectX Watchdog (`WHEA-17` + `0x193`):** Fixes GPU hangs caused by aggressive `Balanced` power-plan PCIe power savings and dual GPU overlays (`NVIDIA Overlay` + `Xbox GameDVR`).
3. **External USB Game Drive Drops (`Event 51 / 129 / 153`):** Disables AC `USB Selective Suspend` and detects dirty NTFS volumes (`chkdsk /f`).
4. **Chrome 158+ `4 GB` On-Device AI Model:** Skips deprecated `chrome://flags` and guides the exact Settings UI toggle that makes Chrome cleanly auto-delete `OptGuideOnDeviceModel`.
5. **Metered Wi-Fi & Delivery Optimization:** Stops Windows from silently burning `10–15 GB/month` on limited Wi-Fi/hotspots (`netsh ... cost=Fixed`).
6. **Store Appx Manifest Truth-Check:** Reads `AppxManifest.xml` (`DisplayName`) so you never mistake Messenger (`FACEBOOK.317180B0BB486`) for a duplicate Facebook app!
7. **Adaptive `.wslconfig` & Safe `.bat` Polyglot Engineering:** Caps WSL2/Docker RAM by host tier and prevents UTF-8 BOM / `IndexOf` self-match bugs in self-elevating `.bat` scripts.

---

## 🚀 Installation

Works with **Antigravity**, **Claude Code**, **Cursor**, **Codex CLI**, **Gemini CLI**, and any tool supporting the open `SKILL.md` standard!

### Option 1 — One-Command Universal Installer (PowerShell)
```powershell
git clone https://github.com/KHALEDRABBAH/windows-pc-doctor.git
cd windows-pc-doctor
.\install.ps1
```
Run `.\install.ps1 -Target all` to install for every detected agent on your PC, or specify `-Target antigravity | claude | cursor | codex | project`.

### Option 2 — Skills CLI (`npx skills`)
```bash
npx skills add KHALEDRABBAH/windows-pc-doctor
```

### Option 3 — Manual Copy
Copy the folder [`skills/windows-pc-doctor`](./skills/windows-pc-doctor) into your agent's skills directory:
- **Antigravity:** `%USERPROFILE%\.gemini\config\skills\windows-pc-doctor`
- **Claude Code:** `%USERPROFILE%\.claude\skills\windows-pc-doctor`
- **Codex / Shared:** `%USERPROFILE%\.agents\skills\windows-pc-doctor`
- **Cursor:** `%USERPROFILE%\.cursor\skills\windows-pc-doctor`

---

## 💬 Example Prompts After Installing

Just talk to your AI agent naturally (in **English or Arabic**):
- *"Run a full Windows PC Doctor health audit on my machine."*
- *"My games keep crashing and my RAM is always full — find the real root cause."*
- *"Do a deep security and forgotten-files scan across my entire C: drive."*
- *"Chrome and Windows are burning through my Wi-Fi quota — audit and fix it safely."*
- *"اعمل فحص شامل للجهاز بالكامل وشوف سبب التهنيج والكراش ومساحة الـ C القليلة."*

---

## 🛡️ Iron Safety Laws

- **0 Auto-Deletions:** Every script in `scripts/` is 100% read-only.
- **0 Hardcoded Machine Data:** Verified by automated CI/local tests (`tests/validate-skill.ps1`).
- **Protected Roots Always Guarded:** Never auto-touches `.ssh`, `.cache`, `.docker`, `.ollama`, `.anaconda-desktop`, `.gemini`, browser logins/cookies, `Prefetch`, or personal folders.
- **Companion Portable Cleaner:** For repeatable one-click junk maintenance, pair this skill with [KHALEDRABBAH/universal-windows-cleanup](https://github.com/KHALEDRABBAH/universal-windows-cleanup).

---

## 📂 Repository Structure

```text
windows-pc-doctor/
├── skills/windows-pc-doctor/
│   ├── SKILL.md                           # Master 7-phase skill instructions
│   ├── scripts/                           # 5 strictly read-only PowerShell audit scripts
│   ├── references/                        # 5 deep forensic & safety engineering manuals
│   ├── resources/                         # Adaptive .wslconfig, safe .bat & report templates
│   └── examples/                          # Real-world anonymized before/after walkthrough
├── tests/validate-skill.ps1               # Automated AST, encoding, link & zero-PII test suite
├── install.ps1                            # Multi-agent PowerShell installer
├── README.md / README.ar.md               # Bilingual English & Arabic docs
└── .github/ISSUE_TEMPLATE/                # Review, Bug & Pitfall contribution forms
```

---

## ⭐ Share Your Review & Contribute!

Did **Windows PC Doctor** save your PC, fix a stubborn crash, or free up tens of gigabytes?
- 📝 **[Leave a Review & Post Your Before/After Results](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml)**
- 💡 **[Submit a New Real-World Windows Pitfall / Fix](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=pitfall-submission.yml)**
- 🐛 **[Report a Bug or False Positive](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml)**
- ⭐ Star this repo if it helped you so others can find it!

---

## 📜 License

MIT © 2026 [Khaled Rabbah](https://github.com/KHALEDRABBAH)
