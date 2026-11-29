## Summary
Describe the improvement, new diagnostic check, or reference guide update.

## Safety Checklist
- [ ] All scripts in `skills/windows-pc-doctor/scripts/` remain **100% read-only**.
- [ ] Zero hardcoded personal paths, usernames, SSIDs, or machine-specific constants.
- [ ] Any `.bat` files use **UTF-8 without BOM** + **CRLF**.
- [ ] Ran `.\tests\validate-skill.ps1` and all checks pass (`0` failures).
