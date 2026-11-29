# Windows PC Health Audit Report

**Date:** YYYY-MM-DD  
**Profile:** Gamer / Developer / Creator / Office / Metered Data  
**Hardware:** CPU | RAM (Single/Dual Channel) | GPU | Storage (`C:` / Secondary / External USB)

---

## 1. Critical Root Causes (Proven by Evidence)

| Issue | Evidence (Event ID / Metric) | Root Cause | Exact Safe Fix |
| :--- | :--- | :--- | :--- |
| Example: Silent Game Exits | `41× Event 2004 (OOM)` | Pagefile configured on external USB drive (silently ignored by Windows) | Move Pagefile to internal NVMe `C:` + `D:` with 10 GB safety buffer |
| Example: GPU Micro-Hangs | `155× WHEA-17`, `23× WER 0x193` | Aggressive PCIe ASPM on AC + dual GPU overlays | Set PCIe ASPM `Off` on AC, disable GameDVR & unused overlay |

---

## 2. Approval Menu (Zero Action Taken Until You Confirm)

### Group A — Safe Fixes & Uninstalled Leftovers (Zero Risk to Your Apps/Data)
- [ ] **A1:** Fix power plan (`PCIe ASPM = Off` on AC, `USB Selective Suspend = Disabled` on AC)
- [ ] **A2:** Enable Metered Wi-Fi on selected SSIDs (`cost=Fixed`)
- [ ] **A3:** Add adaptive `.wslconfig` (`memory=4GB`, `autoMemoryReclaim=gradual`)
- [ ] **A4:** Delete verified leftovers of already-uninstalled apps (`+X.XX GB`)
- [ ] **A5:** Remove orphaned Startup Run keys pointing to deleted `.exe` files

### Group B — Optional Apps & Large Caches (Pick Individually!)
- [ ] **B1:** Unused app / Store Appx (verified via `AppxManifest.xml` DisplayName)
- [ ] **B2:** Large cache / installer file (`X.XX GB`)

### Group C — Protected (Will NOT Be Touched)
- All personal folders (`Desktop`, `Documents`, `Downloads`, `Pictures`, `Videos`)
- Dev & AI environments (`.ssh`, `.cache`, `.ollama`, `.docker`, `.anaconda-desktop`, `.gemini`)
- User-installed games, editors, VPNs, and productivity tools

---

## 3. Post-Fix Verification Scorecard

| Metric | Before | After | Delta |
| :--- | :---: | :---: | :---: |
| **`C:` Free Space** | `X.XX GB` | `Y.YY GB` | **`+Z.ZZ GB`** |
| **Free Physical RAM** | `X.XX GB` | `Y.YY GB` | **`+Z.ZZ GB`** |
| **Commit Charge %** | `XX%` | `YY%` | **`-ZZ%`** |
| **OOM Crashes (`Event 2004`)** | `NN` | `0` | **Resolved** |
| **Mid-Session `WHEA-17`** | `NNN` | `0` | **Resolved** |
| **Active Security Threats** | `0` | `0` | **Clean** |
