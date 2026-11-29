# Safe Cleanup & Single-File `.bat` Engineering Manual

Use these engineering standards whenever generating a one-off elevated helper script OR building reusable Windows cleanup utilities.

---

## 1. Anti-Patterns to NEVER Repeat

Legacy "PC Cleaner" batch scripts frequently damage user systems. **NEVER do any of the following:**
- ❌ Blindly deleting `%USERPROFILE%\.cache` (wipes HuggingFace/PyTorch models, `uv`/`pip`/`playwright` runtimes, AI CLI caches).
- ❌ Deleting `C:\Windows\Prefetch` (Windows immediately rebuilds it, making subsequent boots slower).
- ❌ Deleting `%TEMP%` with `0`-day retention (can break pending Windows/installer restarts; default to **3+ days retention**).
- ❌ Silently wiping `%LOCALAPPDATA%\CrashDumps` or `C:\Windows\Minidump` before forensic analysis (keep opt-in only!).
- ❌ Running `net stop wuauserv` without restoring its prior state in a `finally` block.
- ❌ Deleting browser folders blindly instead of targeting ONLY cache subfolders (`Cache`, `Code Cache`, `GPUCache`, `Service Worker\CacheStorage`) — NEVER touch `Cookies`, `Login Data`, `Bookmarks`, or `Extensions`.
- ❌ Auto-deleting Docker images/VHDs or AI models (`.ollama`, `.docker`, `.anaconda-desktop`, `.cache\huggingface`) — ALWAYS keep them **Report-Only** unless explicitly chosen!

---

## 2. Mandatory SafeRoot Protection Blocklist

Any script that deletes directories recursively MUST verify the target is NOT inside protected roots:
- System roots: `C:\`, `C:\Windows`, `C:\Windows\System32`, `C:\Windows\WinSxS`, `C:\Windows\Installer`, `C:\Windows\System32\DriverStore`, `C:\Program Files`, `C:\Program Files (x86)`, `C:\Users`
- Personal/Credential roots: `%USERPROFILE%`, `Desktop`, `Documents`, `Downloads`, `Pictures`, `Videos`, `Music`, `.ssh`, `.gnupg`, `.aws`, `.kube`, `.config`, `.cache`, `.docker`, `.ollama`, `.anaconda-desktop`, `.gemini`, `.claude`

---

## 3. Single-File `.bat` + Embedded PowerShell Polyglot Rules

When generating a double-click self-elevating `.bat` script for Admin-only approved actions (see [resources/safe-admin-bat.template.bat](../resources/safe-admin-bat.template.bat)):

1. **Encoding MUST be UTF-8 WITHOUT BOM:** A UTF-8 BOM (`EF BB BF`) corrupts line 1 (`@echo off`) in `cmd.exe`!
2. **Line Endings MUST be `CRLF` (`\r\n`):** Unix `LF` breaks `cmd.exe` labels (`goto :run`) and multi-line batch jumps!
3. **Never Self-Match the Marker String:**
   - ❌ BAD: `$c.IndexOf('::===PS_START===')` → matches the launcher line itself!
   - ✅ GOOD: Split the marker in the launcher (`$m='::===PS_'+'START==='`) AND use `$c.LastIndexOf($m)`!
4. **AST Syntax Check Before Handing to User:**
   Always run PowerShell's parser on the extracted script block before telling the user to double-click it:
   ```powershell
   $raw = [IO.File]::ReadAllText($batPath, [Text.UTF8Encoding]::new($false))
   $m = '::===PS_' + 'START==='
   $ps = $raw.Substring($raw.LastIndexOf($m) + $m.Length)
   $tok = $null; $err = $null
   [System.Management.Automation.Language.Parser]::ParseInput($ps, [ref]$tok, [ref]$err) | Out-Null
   if ($err.Count -gt 0) { throw "Syntax errors found!" }
   ```
5. **Headless Test Guard:** Guard `pause` with `if not "%NO_PAUSE%"=="1" pause` so automated tests never hang.
6. **Always Show Before/After Proof:** Print `C: Free BEFORE`, each item's `DEL`/`SKIP`/`FAIL` result, and `C: Free AFTER (+X.XX GB freed)`.
