# Consent Disambiguation & Fast Recovery Protocol

This protocol exists because **one ambiguous message can cause an unintended uninstall** — and a great engineer both prevents ambiguity AND knows how to recover cleanly if anything ever goes wrong.

---

## 1. The Zero-Ambiguity Consent Rule

When presenting cleanup recommendations, **NEVER lump safe leftovers and optional user apps under the same top-level number without explicit confirmation**:

- ✅ Use distinct top-level letters or crystal-clear labels:
  - **Group A (Safe Leftovers — 0 risk to working apps):** e.g., `C:\ProgramData\IObit` (leftover from uninstalled app), empty `C:\Temp`, orphaned Run keys.
  - **Group B (Optional Apps / Large Caches — User Must Pick Individually):** e.g., unused AI tools, old downloads, Docker models.
  - **Group C (Protected — Will NOT Touch):** user projects, dev environments, games, credentials.

- **Disambiguation Trigger:** If a user replies vaguely — for example:
  - *"Delete everything in 2 except X"* when Section 2 has both `2(a)` and `2(b)`!
  - *"Yeah go ahead and clean it all"* when Optional Apps are on the list!
  **MANDATORY ACTION:** Stop and ask ONE 1-line confirmation BEFORE executing:
  > *"Just to be 100% sure: do you want me to clean ONLY **Group A (safe leftovers)**, or also **Group B (optional apps)**?"*

---

## 2. Clean Recovery Playbook (If an App or Model Is Ever Removed by Mistake)

If an app shell was uninstalled while its user data folder survived (very common for Electron & CLI apps):

1. **STOP IMMEDIATELY** if the user says "stop" — terminate the running background task right away and audit exactly what was removed vs what survived intact.
2. **Check Surviving Data Folders First:**
   - `Ollama` → `%USERPROFILE%\.ollama` (models & keys stay intact!) → Reinstall via `winget install --id Ollama.Ollama -e --silent`.
   - `Electron / Desktop Apps` (e.g., Anaconda Desktop, VS Code, Cursor) → `%APPDATA%\<app>\logs\main*.log` often logs the exact `autoupdate` server URL & version (`latest.yml`), allowing silent reinstallation (`/S`) that automatically reconnects to surviving `%USERPROFILE%\.<app>` environments!
   - `Docker Models` → Inspect `%LOCALAPPDATA%\Docker\log\host\electron-*.log` for `initiating model creation for ref:` and `inference.log` to find the exact model reference and verify whether it even ran successfully before spending GBs of user bandwidth re-pulling it!
3. **PowerShell 5.1 Download Tips:**
   - Never use raw `Invoke-WebRequest` without `$ProgressPreference = 'SilentlyContinue'` (PS 5.1 progress bars crawl on large files).
   - Prefer native `curl.exe -sS -L --fail -C - -o <dest> <url>` (note: `-sS` prevents PowerShell `NativeCommandError` from stderr progress bars, and `-C -` supports instant resume!).
4. **Always Check Metered Bandwidth Before Large Re-Downloads:** If a restore download exceeds ~1 GB on a metered Wi-Fi connection, inform the user of the exact GB size and confirm before pulling.
