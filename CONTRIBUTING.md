# Contributing to Windows PC Doctor

Thank you for helping make Windows troubleshooting safer, smarter, and accessible to everyone!

## Ways to Contribute

1. **Leave a Review & Share Your Results:** Tried the skill on your PC? Open a [Review & Feedback](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=review-feedback.yml) issue with your Before/After metrics and honest suggestions!
2. **Submit a Real-World Windows Pitfall:** Hit a tricky Windows 10/11 bug, false positive, or hardware-specific fix? Use our [Pitfall Submission](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=pitfall-submission.yml) template.
3. **Report a Bug or False Positive:** Open a [Bug Report](https://github.com/KHALEDRABBAH/windows-pc-doctor/issues/new?template=bug-report.yml).
4. **Open a Pull Request:**
   - Keep all scripts in `skills/windows-pc-doctor/scripts/` **strictly read-only**.
   - Never hardcode personal paths, usernames, SSIDs, or hardware-locked constants.
   - Ensure `.bat` files are saved as **UTF-8 without BOM** and **CRLF**.
   - Run `.\tests\validate-skill.ps1` before opening your PR — all checks must pass (`0` failures).
