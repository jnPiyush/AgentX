# Learning: Manual VSIX Preparation

- 2026-10-19: Source version, local VSIX identity and Marketplace availability
  are separate facts. State publication status explicitly in both READMEs.
- Use the existing version stamper and rebuild the extension bundle after
  documentation edits. Regenerate the install manifest before strict delivery
  validation; byte-level inventory can detect line-ending changes.
- Inspect the actual VSIX, not only the source tree. Verify identity, runtime
  scripts and dependencies, and exclude development-only entry points.
- Pair the final archive with its SHA-256 and distinguish static/package checks
  from unexecuted runtime tests and manual smoke checks.
- Evidence: [9.9.0 package verification](../reviews/RELEASE-9.9.0.md).
