---
name: "scrub"
description: 'Report code hygiene findings as advisory LOW items and apply safe fixes only after explicit approval. Use when checking generated or refactored code before review, PR, or release.'
user-invocable: false
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-02"
  updated: "2026-05-02"
compatibility:
  frameworks: ["frontier", "copilot", "claude-code"]
---

# Scrub

## When to Use

- After generation, refactor, or a large patch; before review, PR, or release.
- Not during active debugging, on machine-owned output (build output, OpenAPI
  clients), on vendored files, or instead of [code review](../code-review/SKILL.md).

## Why This Is a Skill

Frontier ships a presentation-layer scanner with advisory, fix, and production
modes, and a consent rule: local findings are reported, never silently cleaned.

## Prerequisites

PowerShell 7 and the Frontier CLI (`.frontier/runtime/frontier.ps1`); it resolves
the bundled scanner in zero-copy workspaces where `scripts/scrub.ps1` is absent.

## Decision Guide

- Local loop or review -> `-Advisory` scan, report LOW, ask before cleanup.
- User approved a named cleanup scope -> `-Fix` in a separate bounded task.
- Release candidate -> `deslop`/`antislop` (aliases of scrub) with `-Production`.
- Flag-only category -> human triage; never auto-rewrite.

## Core Rules

- Advisory scans are read-only; cosmetic findings are LOW and not Done Criteria.
  No answer is not approval. `-Advisory` rejects `-Fix` and `-Production`.
- Advisory exits 0 after a complete scan, not because code is clean; missing or
  unreadable targets still fail.
- Safe-fix: comment-rot, obvious-restate, stale-byline, dead-code (commented-out
  blocks). Flag-only: ai-filler, generic-gradient, duplicate-logic,
  over-abstraction, empty-catch.
- `-Production` blocks on duplicate-logic, empty-catch, generic-gradient,
  ai-filler, and every HIGH finding.
- Never reclassify real build, correctness, security, reliability, or
  accessibility defects as cosmetic. CI and commit gates stay independent.

## Workflow

1. Scan: `pwsh .frontier/runtime/frontier.ps1 scrub -Path src/components -Advisory`
   (add `-Json` for tooling, `-PathsFrom <file>` for a list, `-Quiet`).
2. Report findings with locations and `originalSeverity`; exclude fixtures and
   false positives. Ask: "Would you like me to fix these lint/style findings?"
3. Only after approval: `pwsh .frontier/runtime/frontier.ps1 scrub -Path src/components -Fix`
4. Re-scan; the remainder is the manual-triage list. For releases run
   `pwsh .frontier/runtime/frontier.ps1 deslop -Path src/components -Production`.
5. Commit cleanup alone as `chore: scrub <area>`.

## Checklist

- [ ] Advisory scan complete and reported; no cleanup without approval.
- [ ] Production runs show zero blockers or a documented release-owner waiver.
- [ ] Fix diff is small, mechanical, and changes no behavior.

## Pitfalls

- Reporting an advisory exit code as clean lint.
- Using scrub to refactor logic; it is a presentation pass only.

## Troubleshooting

- Scan fails on a path: the target is missing or unreadable; fix the path.
- `-Advisory` with `-Fix` errors by design; request approval, then run `-Fix` alone.
- Tests after cleanup follow the test-consent rule; unexecuted tests stay "not run".

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "These are trivial, I'll just fix them." | Cleanup needs explicit approval for that scope. |
| "Advisory exited 0, so lint is clean." | Exit 0 means the scan completed. |
| "LOW findings must be fixed before Done." | They are signals, not gates. |
