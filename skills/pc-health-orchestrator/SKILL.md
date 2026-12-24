---
name: pc-health-orchestrator
description: >-
  Main orchestrator and cross-module root-cause correlation skill for the Modular
  PC Health Diagnostic Agent (v2.1.0). Runs the 6 independent read-only audit
  skills (Security, Disk Space, Performance, RAM, Software Updates, Hardware
  Health), computes worst-case overall health status across all modules and
  correlations, correlates findings with explicit confidence tiers (confirmed /
  likely / inconclusive), and emits a unified prioritized PC Health Report with
  evidence, impact, risks, prerequisites, approval gates, and rollback plans.
---

# PC Health Diagnostic Orchestrator (`v2.1.0`)

## Operating Laws
1. **Strictly Read-Only First:** Run all 6 independent skills in read-only light mode before proposing any change. Never delete, modify, disable, or install anything automatically.
2. **Never Hide Standalone Criticals (P0):** `overall_status` is ALWAYS the worst severity across all 6 module statuses, all standalone findings, and all correlations.
3. **Honest Confidence Tiers:** Declare `confirmed`, `likely`, or `inconclusive` ("insufficient evidence") rather than inventing a root cause from two unrelated signals.
4. **Mandatory Remediation Contract:** Every proposed fix MUST specify `evidence`, `expected_impact`, `risks`, `prerequisites`, `user_approval_required`, and `rollback_instructions`.
5. **Zero Fake Optimizations:** Never propose arbitrary registry hacks, forced RAM cleaners, blind Windows service disabling, or unknown-file deletion.

## Execution (Repo or Standalone Shared Runtime)
```powershell
# From cloned repo:
.\scripts\correlate_and_report.ps1 -RunAllModules

# Or from standalone installed Shared Runtime:
& "$env:USERPROFILE\.windows-pc-doctor-runtime\scripts\correlate_and_report.ps1" -RunAllModules
```

## Outputs
- `reports/<module>.json` (6 independent structured JSON reports)
- `reports/unified_health_report.json` (correlated root causes, standalone critical/high alerts, and 6-field remediation contracts)
- `reports/PC_HEALTH_REPORT.md` (executive Markdown report with severity levels & rollback plans)
