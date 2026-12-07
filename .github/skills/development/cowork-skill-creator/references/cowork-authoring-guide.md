---
title: Cowork Skill Authoring Guide
description: Field definitions, package guidance, and test cases for creating Microsoft 365 Copilot Cowork skills
---

## Authoring Fields

| Field | Required content |
|-------|------------------|
| Name | Lowercase kebab-case identifier |
| Purpose | One outcome the skill repeatedly produces |
| Trigger | Request phrases plus explicit non-trigger cases |
| Inputs | User-provided or explicitly authorized files, notes, email, transcripts, facts |
| Process | Numbered, unambiguous steps |
| Output | Exact sections, fields, format and detail level |
| Boundaries | Prohibited sources, unsupported assumptions, disallowed actions |
| Validation | Support, completeness, contradictions, safety, format, and the 20000-character `SKILL.md` maximum |

## Package Files
- `SKILL.md`: activation, workflow, boundaries, output contract, checks; max 20000 characters.
- `assets/`: reusable output templates or approved starter content.
- `references/`: examples, domain rules, test cases.
- `scripts/`: deterministic local validators or transformers.

Companion files are workflow-specific; no generic placeholders.

## Required Test Cases
1. Complete input -> activates.
2. Missing required information -> flagged.
3. Conflicting sources -> surfaced, not resolved by guessing.
4. Unrelated request -> does not activate.
5. Send, publish, delete, approve or other consequential action -> stops for human review first.

## Review Checklist
- Every factual output traces to an authorized source; missing facts stay visibly missing.
- No invented names, owners, dates, metrics, commitments or status.
- Output follows the promised template.
- No credentials, secrets, personal or customer-sensitive data.
- Record owner, version and review date when sharing broadly.

## Discovery and Upload
- OneDrive discovery: one folder per skill under `Documents/Cowork/skills/`; start a new
  Cowork conversation after changes.
- Upload: archive with `SKILL.md` at its root; test with realistic non-sensitive data.
