---
name: "documentation"
description: 'Write READMEs, API docs, ADRs, doc comments and code comments. Use when writing README files, documenting APIs, recording architecture decisions or adding inline documentation.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
---

# Documentation

## When to Use

- Writing or updating a README, OpenAPI spec, ADR, docstrings or code comments.
- Setting up documentation tooling or drafting a README from project metadata.

## Why This Is a Skill

Adds Frontier placement rules (ADRs under `docs/artifacts/adr/`, docs in the repo
next to code) and a README generator script.

## Prerequisites

No prerequisites beyond Python 3 for the README generator.

## Decision Guide

- New project -> README.md (setup, usage, contributing).
- REST API -> OpenAPI spec generated from code annotations.
- Library -> doc comments on every public member.
- Architecture decision -> `docs/artifacts/adr/ADR-NNN.md` plus a matching `COUNCIL-*.md`.
- Comment explains WHY (business rule, workaround) -> keep; restates WHAT -> delete.

## Core Rules

- Update docs in the same change as the code they describe; wrong docs are worse
  than none.
- Docs live in the repo near the code, not in external wikis.
- Prefer clear names over comments; comment intent, gotchas and workarounds (with
  an issue link).
- TODOs carry an issue reference. Use text or Mermaid, not screenshots, except
  for UX mockups.
- Split a long README into focused docs/ files and link them.

## Workflow

1. Pick the artifact with the Decision Guide.
2. Draft from the matching reference template.
3. For a README, optionally start from
   `python scripts/generate-readme.py --path . --output README.md` and edit it.
4. Verify every command, path and link against the current code.

## Checklist

- Commands and examples match current behavior.
- Every public API member is documented.
- Local links resolve.
- No comment restates the code.

## Pitfalls

- Hand-written API docs drifting from the real endpoints.
- Critical setup steps left as tribal knowledge.

## Troubleshooting

- Docs out of sync -> generate API docs from annotations and check them in CI.
- README too long -> move sections into docs/ files and link them.
- Missing API docs -> add doc comments to public members; render with Swagger/Redoc.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "The code is self-documenting." | Names show what; intent and workarounds still need words. |
| "I'll update the docs later." | Update them in the same change or they go stale. |
| "A screenshot is quicker." | Images are not searchable or diffable. |

## References

- [Inline docs and comments](references/inline-docs-comments.md)
- [README templates](references/readme-templates.md)
- [API and architecture docs](references/api-architecture-docs.md)
- [generate-readme.py](scripts/generate-readme.py)
