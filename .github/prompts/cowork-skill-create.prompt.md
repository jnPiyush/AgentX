---
name: "Create Cowork Skill Package"
agent: "Frontier E2E SDLC"
description: "Create an upload-ready Microsoft 365 Copilot Cowork skill zip with tailored instructions, assets, references, and scripts."
argument-hint: "name=... workflow=... [sources=...] [outputDir=artifacts/cowork-skills]"
inputs:
  name:
    description: "Short name for the Cowork skill"
    required: true
    default: ""
  workflow:
    description: "Repeatable workflow the Cowork skill must perform"
    required: true
    default: ""
  sources:
    description: "Authorized source types or attached materials the skill may use"
    required: false
    default: "user-provided and explicitly authorized materials"
  outputDir:
    description: "Directory where the package source and zip will be created"
    required: false
    default: "artifacts/cowork-skills"
---

# Create Cowork Skill Package

Build skill `{{name}}` for workflow `{{workflow}}` using only `{{sources}}`, under `{{outputDir}}`.

1. Read `.github/skills/development/cowork-skill-creator/SKILL.md` in full before authoring files.
2. Turn the request into purpose, trigger, inputs, ordered process, fixed output format, boundaries and quality checks.
3. Create `{{outputDir}}/<skill-name>/SKILL.md` with valid `name` and `description` frontmatter, within the maximum of 20000 characters.
4. Populate every companion directory with workflow-specific content:
   * `assets/` with the exact reusable output template or sample structure
   * `references/` with normal, missing-input, conflicting-input, non-trigger, and consequential-action test cases
   * `scripts/` with a deterministic validator or helper for the output contract
5. No TODOs, placeholders, secrets, credentials, personal or customer-sensitive data, or unsupported claims.
6. Require human review before sending, publishing, deleting, approving, or taking another consequential action.
7. Run `.github/skills/development/cowork-skill-creator/scripts/New-CoworkSkillPackage.ps1` on the source directory.
8. Verify the zip has `SKILL.md` at its root and populated `assets/`, `references/` and `scripts/`.
9. Return the `<skill-name>.zip` path, packaged files and PASS/FAIL for package validation, SKILL.md size, sensitive-content review and the human-review boundary. The final deliverable must be the zip file, not only a Markdown response or source directory.
