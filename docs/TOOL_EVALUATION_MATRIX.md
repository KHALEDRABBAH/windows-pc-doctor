# Tool Evaluation & Selection Matrix (12 Inspected Repositories)

Every candidate repository was inspected directly against its official GitHub metadata, latest release, license, OS support, CLI/JSON capabilities, permissions, resource footprint, and side-effect profile before selection. **Nothing is blindly cloned or installed.**

---

## Summary Decision Table

| Domain | Repository | Latest Release | License | OS Support | CLI / JSON Capability | Decision | Rationale |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Security** | [osquery/osquery](https://github.com/osquery/osquery) | `5.24.1` (2026-10) | Dual Apache-2.0 / GPL-2.0 | Win / macOS / Linux | `osqueryi --json "<SQL>"` | **Selected (Optional)** | Ideal read-only SQL interface over OS state; paired with native PowerShell/Defender fallback so zero install is required. |
| **Security** | [wazuh/wazuh](https://github.com/wazuh/wazuh) | `v5.0.0` (2026-12) | Dual GPL-2.0 / AGPL-3.0 (engine) | Win / macOS / Linux (Agent) + Linux Server | Manager/Agent SIEM architecture | **Rejected** | Enterprise SIEM/XDR requiring persistent agent daemon + server stack; far too heavy and intrusive for local on-demand PC diagnostics. |
| **Storage** | [dundee/gdu](https://github.com/dundee/gdu) | `v6.0.0` (2026-12) | MIT | Linux / macOS / Win | `gdu -n -o - <path>` (non-interactive JSON) | **Selected (Optional Deep)** | Ultra-fast parallel Go disk analyzer; used only when user opts into deep tree analysis (`-DeepScan`), with native PS volume/folder audit by default. |
| **Storage** | [qarmin/czkawka](https://github.com/qarmin/czkawka) | `12.0.2` (2026-09) | MIT (code) / CC-BY-4.0 (icons) | Win / macOS / Linux | `czkawka_cli dup` / `big` (`--compact-file-to-save`) | **Selected (Optional Deep)** | Fast Rust duplicate & large-file scanner; strictly opt-in (`-DeepScan`) to avoid heavy disk I/O during routine checks. |
| **Storage** | [bleachbit/bleachbit](https://github.com/bleachbit/bleachbit) | `v6.0.6` (2026-10) | GPL-3.0 | Win / Linux | `bleachbit_console --preview` / `--clean` | **Rejected** | Primarily a destructive cleaner, not a diagnostic tool; violates strict read-only-first design and risks accidental deletion of app caches. |
| **Performance** | [giampaolo/psutil](https://github.com/giampaolo/psutil) | `v7.2.2` | BSD-3-Clause | Win / macOS / Linux | Python library (direct JSON via stdlib `json`) | **Selected (Primary)** | Lightweight, zero-daemon, already installed locally (`7.2.2`); provides accurate CPU, memory, disk I/O, and per-process stats. |
| **Performance** | [nicolargo/glances](https://github.com/nicolargo/glances) | `v5.0.0` (2026-12) | LGPL-3.0 | Win / macOS / Linux | `glances --stdout-json` / `--export json` | **Selected (Optional)** | Useful optional wrapper over `psutil`, but unnecessary overhead when `psutil` + native Windows counters are already available. |
| **Performance** | [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) | `v0.9.6` (2026-02) | MPL-2.0 | Windows | WMI namespace `root\LibreHardwareMonitor` | **Selected (Read-Only If Running)** | Only queried passively if already running; **never auto-installed** because kernel sensor drivers require Admin and can trigger anti-cheat/Defender alerts. |
| **Performance** | [phoronix-test-suite](https://github.com/phoronix-test-suite/phoronix-test-suite) | `v10.8.4` (2022-07) | GPL-3.0 | Linux-first (partial Win) | `phoronix-test-suite batch-run` | **Rejected** | Heavy active stress-benchmarking suite requiring PHP runtime; high CPU/GPU/disk load violates low-resource read-only diagnostics. |
| **RAM** | [giampaolo/psutil](https://github.com/giampaolo/psutil) | `v7.2.2` | BSD-3-Clause | Win / macOS / Linux | Python `psutil.virtual_memory()`, `swap_memory()` | **Selected (Primary)** | Paired with Windows CIM (`Win32_PhysicalMemory`, `Win32_PageFileUsage`, `Win32_OperatingSystem`) for true Commit Charge, DIMM channel, and Pagefile auditing. |
| **Updates** | [microsoft/winget-cli](https://github.com/microsoft/winget-cli) | `v1.30.320` (2026-12) | MIT | Windows 10/11 | `winget upgrade` (read-only list) | **Selected (Primary)** | Official Microsoft Windows Package Manager; pre-installed on Windows 11; strictly read-only when called without `install`/`upgrade <id>`. |
| **Updates** | [topgrade-rs/topgrade](https://github.com/topgrade-rs/topgrade) | `v18.0.0` (2026-12) | GPL-3.0 | Win / macOS / Linux | `topgrade --dry-run` | **Rejected (Default) / Opt-In Dry-Run** | Designed to mutate multiple package managers at once; unnecessary when `winget upgrade` covers Windows apps cleanly in read-only mode. |
| **Hardware** | [smartmontools/smartmontools](https://github.com/smartmontools/smartmontools) | `RELEASE_7_5` (2025-05) | GPL-2.0 | Win / macOS / Linux | `smartctl --scan -j` & `smartctl -a -j <dev>` | **Selected (Optional Deep SMART)** | Industry-standard NVMe/SATA/USB-bridge SMART diagnostics (`-j` JSON output); paired with native `Get-PhysicalDisk` + `Get-StorageReliabilityCounter` fallback. |

---

## Tool Commands, Permissions, Limitations & Side Effects

| Tool | Exact Read-Only Command Used | Permission Requirement | Known Limitations | Potential Side Effects |
| :--- | :--- | :--- | :--- | :--- |
| **Windows Defender / CIM / NetTCP** | `Get-MpComputerStatus`, `Get-NetTCPConnection`, `Get-AuthenticodeSignature` | Standard User (some Defender/Service details richer as Admin) | Non-elevated runs cannot inspect `fsutil dirty query C:` or certain protected system processes. | None (strictly read-only). |
| **osqueryi** *(optional)* | `osqueryi --json "SELECT name,path,status FROM startup_items;"` | Standard User (Admin for full kernel/driver tables) | Not installed by default on Windows. | None (read-only SQLite virtual tables). |
| **psutil (Python)** | `python -c "import psutil, json; ..."` | Standard User | Cannot read `exe()`/`memory_info()` of elevated `SYSTEM` processes without Admin (gracefully skipped). | Negligible (~20 MB transient Python process for <1s). |
| **winget** | `winget upgrade --accept-source-agreements` | Standard User | Only tracks apps registered in winget/ARP; apps with `Unknown` version cannot be reliably diffed; requires internet for catalog refresh. | Refreshes local winget source cache (~few MB) if stale; does NOT install or upgrade anything. |
| **smartctl** *(optional)* | `smartctl --scan -j` / `smartctl -H -A -j <dev>` | **Administrator** required on Windows to issue raw ATA/NVMe/SAT pass-through IOCTLs | Some cheap USB-to-SATA/NVMe bridges block SAT pass-through (`-d sat` needed or unsupported). | None (read-only SMART log read; waking sleeping HDDs may spin them up). |
| **LibreHardwareMonitor WMI** *(optional)* | `Get-CimInstance -Namespace root\LibreHardwareMonitor -ClassName Sensor` | Standard User to read WMI (Admin was required to start LHM app) | Returns nothing unless user already launched LibreHardwareMonitor. | None when queried passively. |
| **gdu / czkawka_cli** *(optional deep)* | `gdu -n -o - <dir>` / `czkawka_cli dup -d <dir>` | Standard User | Deep recursive scans increase disk I/O & CPU briefly — disabled by default unless `-DeepScan` is explicitly passed. | Temporary read I/O spike during opt-in deep scan only. |
