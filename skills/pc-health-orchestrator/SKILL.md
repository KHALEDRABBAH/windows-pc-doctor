---
name: pc-health-orchestrator
description: >-
  Main orchestrator and cross-module root-cause correlation skill for the Modular
  PC Health Diagnostic Agent. Runs the 6 independent read-only audit skills
  (Security, Disk Space, Performance, RAM, Software Updates, Hardware Health),
  correlates their structured JSON outputs to identify true root causes, and
  produces a unified prioritized PC Health Report with evidence, impact, risks,
  prerequisites, user approval gates, and rollback instructions.
---

# PC Health Diagnostic Orchestrator

## Operating Laws
1. **Strictly Read-Only First:** Run all 6 independent skills in read-only light mode before proposing any change. Never delete, modify, disable, or install anything automatically.
2. **Correlate Before Fixing:** Never treat isolated metrics as root causes. Cross-reference all 6 JSON outputs using `docs/CORRELATION_RULES.md`.
3. **Mandatory Remediation Contract:** Every proposed fix MUST specify:
   - `evidence`
   - `expected_impact`
   - `risks`
   - `prerequisites`
   - `user_approval_required`
   - `rollback_instructions`
4. **Zero Fake Optimizations:** Never propose arbitrary registry hacks, forced RAM cleaners, blind Windows service disabling, or unknown-file deletion.
5. **Low Resource Consumption:** Keep default scans light; heavy benchmarks and deep duplicate crawls remain strictly opt-in.

## Execution
```powershell
.\scripts\correlate_and_report.ps1 -RunAllModules
```

## Outputs
- `reports/<module>.json` (6 independent structured JSON reports)
- `reports/unified_health_report.json` (correlated root causes + prioritized remediation contracts)
- `reports/PC_HEALTH_REPORT.md` (executive Markdown report with severity levels & rollback plans)
