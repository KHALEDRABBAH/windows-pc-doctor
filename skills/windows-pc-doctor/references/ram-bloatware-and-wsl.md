# RAM Optimization, Safe Debloat & WSL2 Guide

---

## 1. The Store Appx Manifest Truth-Check (NEVER Guess From Package Name!)

### The Trap
Many Microsoft Store packages have opaque numeric or misleading internal names. For example:
- `FACEBOOK.FACEBOOK` → **Facebook**
- `FACEBOOK.317180B0BB486` → **Messenger** (NOT a duplicate Facebook app!)

### Mandatory Rule
Before recommending removal of ANY `AppxPackage`, ALWAYS inspect `AppxManifest.xml` → `Package.Properties.DisplayName` (already automated in `04_deep_c_security_scan.ps1`). Never remove social/communication apps, media codecs, GPU control panels, or Microsoft Store itself unless the user explicitly approves each item by its **real DisplayName**.

---

## 2. Services Optimization: Prefer `Manual` Over `Disabled`

- Setting third-party updater/telemetry services (OEM assistants, printer/scanner background monitors, update helpers for rarely used apps) to **`Manual`** instead of `Disabled` stops them from eating RAM at boot while still allowing the parent app to start them cleanly on demand.
- **Exception:** Confirmed broken/orphaned push services whose parent app was uninstalled can be disabled or removed after user confirmation.
- **Never disable** core Windows services (`wuauserv`, `BITS`, `CryptSvc`, `WinDefend`, `Dhcp`, `Dnscache`, `RpcSs`, `EventLog`, `AudioSrv`).

---

## 3. Startup Programs & Hidden Scheduled Tasks

Windows Task Manager's Startup tab only shows part of what launches at login! Always check ALL 4 sources:
1. `HKCU:\Software\Microsoft\Windows\CurrentVersion\Run` & `HKLM:\...\Run` (+ `WOW6432Node`)
2. Startup folders (`shell:startup` & `shell:common startup`)
3. UWP Startup Tasks (`HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData\*\*\StartupId`)
4. Non-Microsoft Scheduled Tasks with `AtLogon` or `AtStartup` triggers (`Get-ScheduledTask`)

Clean **orphaned Run keys** (pointing to `.exe` files that no longer exist on disk) first — zero risk, faster logon.

---

## 4. Adaptive `.wslconfig` Calculator (For Docker Desktop / WSL2 Users)

By default, WSL2 (`vmmemWSL`) can claim up to **50% of host RAM** and hold onto cached memory even after containers stop. Creating `%USERPROFILE%\.wslconfig` prevents RAM starvation without breaking Docker or Linux dev workflows!

| Host Physical RAM | Recommended `memory=` | `processors=` | `swap=` | `autoMemoryReclaim=` |
| :--- | :--- | :--- | :--- | :--- |
| **8 GB** | `2GB` | `2` | `2GB` | `gradual` |
| **16 GB** | `4GB` (or `6GB` for heavy Docker) | `4` | `2GB` | `gradual` |
| **32 GB** | `8GB`–`12GB` | `6`–`8` | `4GB` | `gradual` |
| **64 GB+** | `16GB`–`24GB` | `8`–`12` | `4GB` | `gradual` |

Use [resources/wslconfig.template](../resources/wslconfig.template) and run `wsl --shutdown` (only when user confirms no active WSL/Docker work is running) for changes to take effect.

---

## 5. Single-Channel RAM Upgrade Advisory

If `01_health_snapshot.ps1` detects **1 populated DIMM slot** (e.g., `1×16 GB DDR5` or `1×8 GB DDR4`):
- Inform the user gently that their CPU/iGPU and modern games are running in **Single-Channel** memory mode.
- Adding a matching second stick later gives both double capacity AND Dual-Channel bandwidth (noticeable FPS 1%-low uplift in CPU-heavy games and smoother multitasking).
