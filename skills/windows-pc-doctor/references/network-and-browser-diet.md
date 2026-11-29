# Network Bandwidth & Chromium Browser Diet Manual

Ideal for users on **limited/metered Wi-Fi**, mobile hotspots, or anyone whose browser burns excessive RAM and background data.

---

## 1. Stop Silent Windows Background Downloads (`10–15 GB/month`)

### Root Cause
Windows Delivery Optimization and Windows Update aggressively pre-download feature updates, Store app updates, and peer-to-peer update chunks whenever Wi-Fi cost is set to `Unrestricted`.

### Safe Fix (Per Wi-Fi Profile)
```powershell
# Set specific Wi-Fi profile(s) to Metered (Cost = Fixed)
netsh wlan set profileparameter name="<SSID>" cost=Fixed
```
- **What this does:** Stops automatic background mega-downloads and P2P uploads while still allowing critical security updates and manual Windows Update clicks whenever the user chooses.
- Always list the user's Wi-Fi profiles first and confirm which SSIDs they want set to Metered!

---

## 2. Chrome 158+ `OptGuideOnDeviceModel` (`~4 GB` Hidden Model!)

### The Outdated Advice Trap
Older guides tell users to disable `#optimization-guide-on-device-model` in `chrome://flags`. **Chrome 158+ removed that flag!** Editing Chrome's `Preferences` or `Local State` JSON while `chrome.exe` is running also fails because Chrome overwrites those files on exit.

### The Exact Working Fix (Chrome 158+)
1. Open Chrome → **Settings → Privacy and security → Security**:
   - Switch from **Enhanced protection** to **Standard protection**.
2. Open **Settings → AI innovations** (or search `On-device AI` in Chrome Settings):
   - Toggle **OFF** On-device AI / Scam Detection model.
3. Restart Chrome — Chrome automatically deletes the **`~4 GB`** `OptGuideOnDeviceModel` folder cleanly without breaking profiles!

---

## 3. High-Impact Chromium RAM & Data Settings

Apply via browser Settings UI (or while the browser is completely closed):
- **Performance → Memory Saver:** Turn **ON** (`Maximum` mode for 8–16 GB RAM PCs) → puts inactive tabs to sleep automatically.
- **Performance → Preload pages:** Set to **No preloading** (`network_prediction_options = 2`) → stops Chrome from pre-fetching pages you never click!
- **System → Continue running background apps when browser is closed:** Turn **OFF** (`background_mode = false`).

---

## 4. Extension Hygiene (Watch for P2P Proxy VPNs!)

- **Never edit `Secure Preferences`** manually to remove extensions (Chrome validates HMAC hashes and may reset settings).
- Always instruct the user to open `chrome://extensions` (or `edge://extensions` / `brave://extensions`) and remove:
  - **Free P2P proxy VPN extensions** (e.g., `Urban VPN`, `Hola`) — these can route third-party traffic through the user's connection and spike background bandwidth!
  - **Disabled/unused extensions** — Chrome still silently downloads updates for disabled extensions in the background.
- Also check `chrome://settings/content/notifications` and revoke spammy notification permissions.
