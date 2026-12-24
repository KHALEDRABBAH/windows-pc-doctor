# Real-World Anonymized Walkthrough (Day 1 → Week 2 → Week 4 Longitudinal Proof)

This anonymized case study tracks a real Windows 11 gaming + AI developer laptop (`16 GB DDR5 Single-Channel`, `6 GB RTX GPU`, `512 GB NVMe`, `1 TB External USB Game Drive`, metered Wi-Fi) from initial triage through **2-week and 4-week follow-up audits**.

---

## Starting State (Before Day 1 Audit)
- `C:` Free Space: **`7.38 GB`** (critically low!)
- Free Physical RAM: **`1.37 GB / 15.69 GB`** (`77%` Commit Charge)
- **41× `Event 2004` (OOM)** — AAA games silently crashing, `dwm.exe` crashing (`0xc00001ad`), browser crashing (`0xe0000008`)
- **155× `WHEA-Logger Event 17`** & **23× `LiveKernelEvent 0x193`** (DirectX Watchdog hangs)
- Chrome `User Data` bloated by **`3.98 GB`** hidden `OptGuideOnDeviceModel` + P2P proxy VPN extension + unrestricted Wi-Fi burning **10–15 GB/month** via Windows Delivery Optimization

---

## Day 1 — 7-Phase Initial Remediation
1. **USB Pagefile Trap Fixed:** Removed silently ignored USB pagefiles; configured internal NVMe `C:` (`6000 MB` for Minidumps) + `D:` (`14000–25000 MB`).
2. **Power & GPU Stability:** Set `PCIe ASPM = Off` on AC (`Moderate` on battery), `USB Selective Suspend = Disabled` on AC, `GameDVR = Off`, `Game Mode = On`.
3. **Browser & Network Diet:** Disabled Chrome 158+ **On-device AI** (auto-deleted `3.98 GB`), set Maximum Memory Saver + No Preloading + Standard Safe Browsing, enabled Metered Wi-Fi (`cost=Fixed`), and added adaptive `.wslconfig` (`memory=4GB`, `autoMemoryReclaim=gradual`).
4. **Safe Leftover Cleanup:** Cleaned `6.19 GB` uninstalled driver-updater leftovers (`C:\ProgramData\IObit`) + orphaned Run keys while preserving all projects, dev environments, and Messenger (`AppxManifest.xml` verified).

---

## Week 2 Follow-Up Audit (Catching Real-World Drift Early)
Two weeks later, running the read-only audit proved the core fixes held **100%**, while catching normal usage drift early:
- **Zero Regressions:** `Event 2004 (OOM) = 0`, `BSOD = 0`, `WHEA-17 mid-session = 0`, Chrome `OptGuideOnDeviceModel = 0 GB`, Delivery Optimization dropped to **`0.73 GB/month`**.
- **Drift Caught & Fixed Safely:**
  - Disabled 8 unnecessary Startup apps (with JSON backup) + cleaned `1.13 GB` new `CrashDumps` + updated 11-day-old Defender signatures.
  - Caught an orphaned VPN Startup Run key (app already uninstalled) and a `HashMismatch` on `Acrotray.exe` flagged for official vendor update/repair.

---

## Week 4 Follow-Up Audit (Modular 6-Skill + Correlation Engine `v2.0.0`)
At the 4-week mark, the new **6-Skill JSON + Cross-Module Correlation Engine** ran in **22 seconds** (read-only) and proved long-term stability while surfacing correlated root causes:
- **4-Week Unbroken Stability:** `Event 2004 (OOM) = 0`, `BSOD = 0`, `Kernel-Power 41 = 0`, `GPU TDR 4101 = 0`, `WHEA-17 mid-session = 0`, Defender signatures fresh (`1.8d`).
- **Correlated Findings Caught & Resolved:**
  1. **`CORR-002` (USB Bus + Partition Congestion):** Correlated `47` Disk/USB resets (`51/129/153`) with near-full external partitions (`1.5%` and `1.8%` free) — pointing to physical cable/port & USB free-space headroom rather than OS software.
  2. **`CORR-005` (Security + Updates):** Correlated the `Acrotray.exe HashMismatch` directly with an available official `Adobe Acrobat` update inside `winget` (`39` pending updates); selectively upgraded 7 lightweight security/runtime packages (`7-Zip`, `Git`, `Windows Terminal`, `WSL`, `.NET 8/10`, `Chrome`) to `UP_TO_DATE`!
  3. **New Unrestricted Wi-Fi + Temp Regrowth:** Caught a newly joined Wi-Fi router set to `Unrestricted` (set to `cost=Fixed`), plus `+5.46 GB` safe recovery (`1.37 GB` game replay temp + `2.12 GB` CrashDumps + `0.93 GB` old Temp + `1.04 GB` sandbox archive) without touching any user project folders!

---

## Longitudinal Verified Scorecard (Before → Day 1 → Week 2 → Week 4)

| Metric | Before Audit | After Day 1 | Week 2 Check | Week 4 Check (`v2.0.0`) |
| :--- | :---: | :---: | :---: | :---: |
| **`C:` Free Space** | `7.38 GB` | **`49.50 GB`** | `23.48 GB` *(active projects)* | **`17.43 GB`** (`+5.46 GB` reclaimed safely) |
| **OOM Crashes (`Event 2004`)** | `41` | **`0`** | **`0`** | **`0`** *(4 full weeks clean!)* |
| **Mid-Session `WHEA-17`** | `155` | **`0`** | **`0`** | **`0`** *(4 full weeks clean!)* |
| **BSOD (`1001`) / Hard Reset (`41`)** | Present | **`0`** | **`0`** | **`0`** |
| **Chrome `OptGuideOnDeviceModel`** | `3.98 GB` | **`0 GB`** | **`0 GB`** | **`0 GB`** |
| **Delivery Optimization / Month** | `10–15 GB` | Metered ON | **`0.73 GB`** | **`2.11 GB`** *(caught new Wi-Fi → fixed)* |
| **Unintended Data Loss** | — | **`0`** | **`0`** | **`0`** |
