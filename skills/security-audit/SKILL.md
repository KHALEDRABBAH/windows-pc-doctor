---
name: security-audit
description: >-
  Independent, strictly read-only Windows security posture audit skill. Inspects
  Windows Defender status & signature freshness, public listening TCP ports,
  Startup Run key Authenticode signatures & orphaned entries, and optionally
  queries osqueryi (--json) if installed. Emits structured JSON conforming to
  module-output.schema.json.
---

# Security Audit Skill (Read-Only)

## Selected Tools & Rationale
- **Primary (Zero-Install):** Native Windows PowerShell (`Get-MpComputerStatus`, `Get-NetTCPConnection`, `Get-AuthenticodeSignature`).
- **Optional Read-Only Enhancement:** `osqueryi --json` (`osquery/osquery`, Apache-2.0/GPL-2.0) when installed on PATH.
- **Rejected:** `wazuh/wazuh` (enterprise SIEM/XDR daemon + server architecture; too heavy for local on-demand diagnostics).

## Execution
```powershell
.\scripts\run_security_audit.ps1 -OutputPath ..\..\reports\security-audit.json
```

## Permissions, Limitations & Side Effects
- **Permissions:** Standard User (Admin enriches process path visibility for elevated `SYSTEM` listeners).
- **Limitations:** Does not perform deep antivirus file scanning (high I/O); flags `HashMismatch` or `NotSigned` binaries for review rather than assuming malware.
- **Side Effects:** None (100% read-only; zero files, services, or Defender settings are modified).
