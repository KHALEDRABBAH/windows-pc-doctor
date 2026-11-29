# Crash, Hang & Gaming Forensics Manual

Every pattern below comes from real Windows 10/11 forensic investigations and applies universally across laptops and desktops.

---

## 1. Silent Game / App Crashes & `Event 2004` (Commit Limit Exhaustion)

### Symptoms
- Games exit silently to desktop with no error dialog.
- Browser tabs crash with `0xe0000008` (Chromium OOM) or `dwm.exe` crashes with `0xc00001ad`.
- Multiple Windows services crash in the same second with `0xc00000fd`.
- System Event Log shows **`Resource-Exhaustion-Detector` (Event ID 2004)**.

### Hidden Root Cause: The USB Pagefile Trap
- Users often try to free `C:` space by moving Virtual Memory (`pagefile.sys`) to an external USB HDD/SSD.
- **Windows silently ignores pagefiles on external USB disks!** Always verify `Win32_PageFileUsage` (actual allocated) against Registry `PagingFiles` (configured).
- Also watch for **over-provisioned Max sizes**: never set `Maximum` close to a drive's remaining free space (keep at least **10 GB safety buffer** above `Max`).

### Hardware-Adaptive Fix Formula
| Physical RAM | Recommended `C:` Pagefile (for Minidumps) | Secondary Internal NVMe/SATA Pagefile (if `C:` is tight) |
| :--- | :--- | :--- |
| **8 GB** | `2048–8192 MB` (or System Managed if `C:` has >40 GB free) | `8192–24576 MB` (ensure >10 GB free buffer above Max) |
| **16 GB** | `2048–6000 MB` (enables kernel Minidumps on BSOD) | `8192–24576 MB` (or up to `32768 MB` if >45 GB free) |
| **32 GB+** | `System Managed` on `C:` (usually `4–8 GB`) | Usually unnecessary unless running heavy ML/VMs |

- Remove all external USB drive pagefile entries (`No paging file`).
- Reboot to apply, then verify `Win32_PageFileUsage` shows the new active pagefile(s).

---

## 2. GPU / PCIe Hangs (`WHEA-Logger Event 17` & `LiveKernelEvent 0x193`)

### Symptoms
- Periodic freezes, micro-stutters, or black screens on laptops/desktops with discrete GPUs (NVIDIA RTX / AMD Radeon).
- System Event Log shows dozens/hundreds of **`WHEA-Logger Event 17`** (PCIe Corrected Hardware Error / AER).
- Application WER (`Event 1001`) shows **`LiveKernelEvent 0x193`** (DirectX Graphics Kernel Watchdog).

### Root Cause
Windows `Balanced` power plans frequently default **PCIe Link State Power Management (ASPM)** to `Maximum Power Savings (2)` even on AC power, causing PCIe link renegotiation faults under GPU load. Dual GPU overlays (`NVIDIA Overlay` + `Xbox GameDVR` + Discord/MSI Afterburner) compound `0x193` watchdog timeouts.

### Safe Fix
```powershell
# Turn PCIe ASPM OFF on AC power (0), keep Moderate on battery (1)
powercfg /setacvalueindex SCHEME_CURRENT SUB_PCIEXPRESS ASPM 0
powercfg /setdcvalueindex SCHEME_CURRENT SUB_PCIEXPRESS ASPM 1
powercfg /setactive SCHEME_CURRENT

# Disable Xbox GameDVR while keeping Windows Game Mode ON
Set-ItemProperty -Path 'HKCU:\System\GameConfigStore' -Name 'GameDVR_Enabled' -Value 0 -Type DWord
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\GameBar' -Name 'AutoGameModeEnabled' -Value 1 -Type DWord
```
- Instruct the user to disable **NVIDIA App Overlay** (or AMD/Discord overlapping overlays) if they don't actively record gameplay.
- **Post-reboot nuance:** 1–3 `WHEA-17` ticks within the first 45 seconds of cold boot are often harmless BIOS/driver initialization; **zero mid-session errors** confirms the fix worked!

---

## 3. External USB Game Drive Disconnects (`Event 51 / 129 / 153` & `0xc0000006`)

### Symptoms
- Games installed on an external USB SSD/HDD freeze mid-level or crash with `0xc0000006` (`STATUS_IN_PAGE_ERROR`).
- System Event Log shows **`Disk Event 51`**, **`UASPStor Event 129`**, or **`Disk Event 153`**.

### Fix
1. Disable **USB Selective Suspend** on AC power:
   ```powershell
   powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 0
   powercfg /setactive SCHEME_CURRENT
   ```
2. Check if the external volume dirty bit is set (`fsutil dirty query X:`). If dirty, run `chkdsk X: /f` (requires Admin; close apps using `X:` first).
3. Recommend plugging external game drives directly into a rear/high-power USB 3.x port (avoiding unpowered USB hubs).

---

## 4. Live Game Crash / Hang Triage Playbook

When a specific game crashes or hangs **right now**:
1. Check `Get-Process` for an unresponsive (`Responding = False`) hung process; ask before terminating it.
2. Check the last 15 minutes of Application `1000`/`1002` + System `4101`/`2004`.
3. Match the signature:
   - **VRAM Exhaustion (`0x0000087a` / `DXGI_ERROR_DEVICE_HUNG` on 4–6 GB GPUs):**
     - Back up the game's `.ini` (e.g., `config.ini` → `config.ini.bak`).
     - Step `TextureQuality` down 1 notch (e.g., `VERY HIGH` → `HIGH`) and disable `ShadowCache` (which buffers multi-GB shadows directly in VRAM).
   - **Exclusive Fullscreen + ReShade / Third-Party DLL Deadlock (`d3d11.dll` / `dxgi.dll`):**
     - Back up `ReShade.ini` and game config to `.bak`.
     - Switch game from `ExclusiveFullscreen=1` to Borderless Windowed (`ExclusiveFullscreen=0`).
     - In `ReShade.ini`, set `PerformanceMode=1` and `DepthCopyBeforeClears=0`.
     - If a third-party mod DLL (`d3d11.dll` / `dxgi.dll` HUD fix) is colliding with ReShade or modern drivers, rename it safely to `d3d11.dll.bak` for A/B testing so the user can restore it in 1 second.

---

## 5. Clearing Stuck WER Queues & Watchdog Dumps (Admin Only)

After fixing root causes, stale crash artifacts can keep triggering false reliability warnings or hog space:
- Delete stale folders inside `C:\ProgramData\Microsoft\Windows\WER\ReportQueue\Kernel_*` (once already analyzed).
- Delete old watchdog dumps (`C:\Windows\LiveKernelReports\WATCHDOG\*.dmp`) and old `%LOCALAPPDATA%\CrashDumps\*.dmp` **only after** capturing root cause evidence!
