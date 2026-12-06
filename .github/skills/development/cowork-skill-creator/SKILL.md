---
name: "cowork-skill-creator"
description: 'Create upload-ready Microsoft 365 Copilot Cowork skill zips containing SKILL.md plus assets, references and scripts. Use when authoring, reviewing or packaging a Cowork skill.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-08-16"
  updated: "2026-08-16"
compatibility:
  frameworks: ["microsoft-365-copilot-cowork"]
  platforms: ["windows", "linux", "macos"]
prerequisites: ["PowerShell 7+"]
allowed-tools: "read_file apply_patch run_in_terminal"
---

# Cowork Skill Creator

## When to Use

- Turn a repeatable workflow into a Cowork (co-work, coworker) skill, or repair one.
- Produce an upload-ready `.zip` with companion templates, test cases or validators.
- Not for one-time answers. For manifest, icons or connectors use
  [Cowork Plugin Creator](../cowork-plugin-creator/SKILL.md).

## Why This Is a Skill

Encodes the Cowork skill package contract and bundles a packager that enforces it.

## Prerequisites

- PowerShell 7+ for the packager.
- A defined workflow and realistic non-sensitive test inputs.

## Decision Guide

- One-time task, no stable method -> answer normally; no skill.
- Missing purpose, trigger or output -> ask only for those.
- Existing package -> review, repair, repackage.
- Otherwise -> author, then package.

## Core Rules

- Archive root holds `SKILL.md`, `assets/`, `references/`, `scripts/`; no wrapper folder.
- Frontmatter has exactly one top-level `name` (lowercase kebab-case) and one
  `description` with real trigger phrases.
- `SKILL.md` must not exceed the maximum of 20000 characters; templates go to
  `assets/`, tests and depth to `references/`, deterministic checks to `scripts/`.
- Each companion folder needs a non-empty, workflow-specific file. `.gitkeep` is
  excluded, so a placeholder-only folder fails. No TODO markers.
- No symbolic links or junctions; the output zip must sit outside the skill folder.
- Never invent owners, dates, metrics, status, commitments or sources; no
  secrets or personal data.
- Require user review before sending, publishing, deleting, approving or other
  consequential actions.

## Workflow

1. Capture the fields in the [authoring guide](references/cowork-authoring-guide.md).
2. Start from the [skill template](assets/SKILL.template.md); replace every placeholder.
3. Add an output template under `assets/` that matches the promised result.
4. Add normal, missing-input, conflicting-input, non-trigger and
   consequential-action cases under `references/`.
5. Add a deterministic validator or helper under `scripts/` (no external calls).
6. Package:
   `./.github/skills/development/cowork-skill-creator/scripts/New-CoworkSkillPackage.ps1 -SkillPath <dir> -OutputPath <name>.zip`
7. Return the zip path, not just the file contents.

## Checklist

- Name is kebab-case; description says when to activate.
- `SKILL.md` is at most 20000 characters.
- `assets/`, `references/` and `scripts/` hold tailored files.
- Consequential actions stop for human review.
- Packager succeeded; the final response links the `.zip`.

## Pitfalls

- Returning a Markdown draft instead of the archive.
- Vague activation text that triggers unrelated requests.

## Troubleshooting

- `SKILL.md` over 20000 characters -> move examples and templates to companions.
- Empty companion folder -> add a real file.
- Link or junction found -> replace it with real files.
- Packaging failure -> report the exact error; keep the source.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "SKILL.md alone is enough." | The package requires populated companion folders. |
| "The user can zip it later." | The request is done only when the archive exists. |
| "Missing details can be inferred." | Flag gaps; never invent facts. |
| "The skill can publish automatically." | Consequential actions need human review. |

## References

- [Cowork authoring guide](references/cowork-authoring-guide.md)
- [Cowork skill template](assets/SKILL.template.md)
- [New-CoworkSkillPackage.ps1](scripts/New-CoworkSkillPackage.ps1)
