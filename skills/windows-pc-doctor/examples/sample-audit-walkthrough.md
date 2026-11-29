# Real-World Anonymized Walkthrough (7-Phase Transformation)

This anonymized case study demonstrates how **Windows PC Doctor** diagnosed and resolved a real Windows 11 gaming + AI developer laptop (`16 GB DDR5 Single-Channel`, `6 GB RTX GPU`, `512 GB NVMe`, `1 TB External USB Game Drive`, metered Wi-Fi).

---

## Starting State (Before Audit)
- `C:` Free Space: **`7.38 GB`** (critically low!)
- Free Physical RAM: **`1.37 GB / 15.69 GB`** (`77%` Commit Charge)
- **41× `Event 2004` (OOM)** — AAA games silently crashing, `dwm.exe` crashing (`0xc00001ad`), browser crashing (`0xe0000008`)
- **155× `WHEA-Logger Event 17`** & **23× `LiveKernelEvent 0x193`** (DirectX Watchdog hangs)
- Chrome `User Data` bloated by **`3.98 GB`** hidden `OptGuideOnDeviceModel` + P2P proxy VPN extension + unrestricted Wi-Fi burning **10–15 GB/month** via Windows Delivery Optimization

---

## What Each Phase Uncovered & Fixed

1. **Phase 1 (Snapshot):** Exposed the **USB Pagefile Trap** — custom pagefiles were assigned to external USB partitions, which Windows silently ignored, capping Commit Limit at `30.3 GB`.
   - **Fix:** Removed USB pagefile entries, set `C:` (`6000 MB` for minidumps) + internal NVMe `D:` (`14000–35000 MB`).
2. **Phase 2 (Crash Forensics):** Linked `155× WHEA-17` + `23× 0x193` to `PCIe ASPM = Maximum Power Savings` on AC + dual `NVIDIA Overlay` / `GameDVR`, and external USB drops (`Event 51`/`129`) to `USB Selective Suspend`.
   - **Fix:** `ASPM = Off` on AC (`Moderate` on battery), `USB Selective Suspend = Disabled` on AC, `GameDVR = Off`, `Game Mode = On`.
3. **Phase 3 (Network & Browser Diet):** Found `3.98 GB` Chrome 158 `OptGuideOnDeviceModel` (whose old `chrome://flags` flag no longer exists!), P2P VPN extension, `Preload = On`, and `Unrestricted` Wi-Fi profiles.
   - **Fix:** Toggled OFF **On-device AI** in Chrome Settings (Chrome auto-deleted `3.98 GB`), switched to Standard Safe Browsing + Maximum Memory Saver + No Preloading, removed P2P VPN via `chrome://extensions`, and enabled **Metered Wi-Fi** (`cost=Fixed`).
4. **Phase 4 (`C:\` Security & Bloat Sweep):** Verified `0` malware / `0` rogue ports; checked `AppxManifest.xml` (`DisplayName`) before debloat so Messenger (`FACEBOOK.317180B0BB486`) was NOT mistaken for duplicate Facebook; added `.wslconfig` (`memory=4GB`, `autoMemoryReclaim=gradual`); cleaned `6.19 GB` leftover `C:\ProgramData\IObit` from an uninstalled driver updater + orphaned Startup keys.
5. **Phase 6 (Live Game Triage):** Tuned `config.ini` (`.bak` backup first) for 6 GB VRAM OOM (`0x0000087a`) and resolved Exclusive Fullscreen + ReShade deadlock (`ExclusiveFullscreen=0`, `PerformanceMode=1`, `.bak` backups).

---

## Final Verified Scorecard (Phase 7)

| Metric | Before | After | Result |
| :--- | :---: | :---: | :---: |
| **`C:` Free Space** | `7.38 GB` | **`49.50 GB`** | **`+42.12 GB` freed!** |
| **Free Physical RAM** | `1.37 GB` | **`4.93–7.14 GB`** | **3.5×–5× more headroom** |
| **Commit Charge** | `77%` | **`33%`** | **Zero memory pressure** |
| **`Event 2004` (OOM)** | `41` | **`0`** | **100% eliminated** |
| **Mid-Session `WHEA-17`** | `155` | **`0`** | **100% eliminated** |
| **Active Threats / Data Loss** | `0` | **`0`** | **100% safe** |
