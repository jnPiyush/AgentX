---
description: 'Execution plan for the meta_harness adoption foundation increment: durable task records (P1) and full-body skill accounting (P3).'
---

# Execution Plan: Meta Harness Adoption - Task Records and Skill Accounting

**Author**: Frontier-HVE Auto (caller-authorized; user unavailable during the run)
**Date**: 2026-11-27
**Status**: Complete (regression suites not run)

---

## Purpose / Big Picture

Implements the foundation increment of the parent plan
`docs/execution/plans/EXEC-PLAN-meta-harness-adoption.md` (P1 and the C21 part of P3).
That plan and the P0 inventory were delivered separately in the main checkout and are
not yet on this branch; integrate them together. After this work Frontier has durable task records that survive across
chats (`frontier task`), plan-revision-bound milestone acceptance, an advisory
continue/new-task verdict, a provenance `tasks` component, a read-only MCP
`frontier_task` tool, and skill loadouts budgeted on measured full skill bodies with a
SHA-256 per loaded skill. Success: the nine acceptance criteria below hold, independent
review approves, and the strict install manifest verifies.

## Progress

- [x] Initial plan drafted (design: ask folder `design/technical-design.md`, option A)
- [x] Repo context and dependencies reviewed (no new packages)
- [x] Validation approach defined (non-test feature checks AC1-AC9; authored regression tests)
- [x] Implementation started (branch `feat/meta-harness-p1-p3`, worktree from 2b6fedf9)
- [x] Acceptance evidence recorded (independent review approved; AC1-AC9 and the strict install manifest pass; suites not run)

## Surprises & Discoveries

- Observation: the MCP call handler passes raw arguments to `build()` without validating `inputSchema`.
	Evidence: `.frontier/runtime/mcp-server/index.js` CallTool handler; `frontier_task.build()` therefore enforces show/list/where itself.
- Observation: a fresh worktree fails delivery preflight until gitignored build inputs exist.
	Evidence: `npm ci --offline --ignore-scripts` in `vscode-extension` and `.frontier/runtime/repository-parser`, then `copy-assets.js`.
- Observation: `ConvertFrom-Json` converts ISO-like strings to `DateTime`.
	Evidence: task records are read with `System.Text.Json.JsonDocument` so timestamps and date-like ids round-trip.

## Decision Log

- Decision: task-record storage.
	Options Considered: resolved Frontier state; `.aria/`-style ask folders; extending local issue records.
	Chosen: resolved Frontier state `<state>/state/tasks/<id>.json` with a store lock and compare-and-swap.
	Rationale: uses the supported resolver and lease, stays out of tree in private mode, needs no migration.
	Date/Author: 2026-11-27 / design stage.
- Decision: accounting basis.
	Options Considered: summary default; full default; max of both.
	Chosen: full by default, `-Basis summary` opt-in.
	Rationale: C21 forbids reporting full reads as 25% summaries.
	Date/Author: 2026-11-27 / design stage.
- Decision: MCP exposure.
	Options Considered: all actions; read-only actions.
	Chosen: read-only (show, list, where).
	Rationale: a model-callable `accept` would let a chat sign off its own milestone.
	Date/Author: 2026-11-27 / design stage.
- Decision: new-file line budget.
	Options Considered: split `task-records.ps1` to meet the design's 300-line target; keep it whole.
	Chosen: keep it whole at about 320 lines; the binding repository limit is 500 and the feature check enforces 500.
	Rationale: a split would separate one action dispatcher across files for no reader benefit.
	Date/Author: 2026-11-27 / build, after independent review r1.
- Decision: MCP request prefix.
	Options Considered: reject only an ASCII `-`; also reject the dashes PowerShell reads as parameter prefixes.
	Chosen: `request` must not start with whitespace, `-`, U+2013, U+2014 or U+2015.
	Rationale: such a value would otherwise reach the PowerShell binder as a parameter name.
	Date/Author: 2026-11-27 / build, after independent review r1.
- Known limitation: PowerShell binder errors in `task-records.ps1` (a flag without a value, a
	repeated or ambiguous flag) exit 1 with a PowerShell message, not the JSON usage error with exit 2;
	common parameters such as `-Verbose` are accepted. Mapping them needs manual argument parsing.

## Context and Orientation

New logic lives in `scripts/task-records.ps1` and `scripts/task-records-store.ps1`.
Edits: `scripts/recommend-skills.ps1` (basis and measurement), `scripts/provenance.ps1`
(`tasks` component), `.frontier/runtime/frontier-cli.ps1` (route and help only),
`.frontier/runtime/mcp-server/index.js` (read-only tool, provenance enum),
`vscode-extension/scripts/copy-assets.js` and `packs/frontier-core/manifest.json`
(bundling), `docs/FEATURES.md`, and regenerated `.frontier/runtime/install-manifest.json`.
Constraints: ASCII only; no file over 500 lines except pre-existing oversized files that
receive registration-only edits; suites run only after loop completion with consent.

## Pre-Conditions

- [x] Classified as feature work under the meta_harness adoption ask (no remote issue created)
- [x] Dependencies checked (no open blockers; no new packages)
- [x] Required skills identified (architecture-options, karpathy-guidelines)
- [x] Complexity assessed: nine code files change, so this plan is required

## Plan of Work

Build in risk order on an isolated worktree so the uncommitted 9.9.0 release edits on
`master` are never mixed in: F1 task-record store and CLI; F2 provenance component,
routing and registration; F3 full-body accounting; then regression tests, docs and the
install manifest; then independent review and loop completion.

## Steps

| # | Step | Owner | Status | Notes |
|---|------|-------|--------|-------|
| 1 | F1 store + CLI, nine actions | Engineer | Complete | AC1-AC5 pass |
| 2 | F2 provenance, route, MCP, bundling | Engineer | Complete | AC6, AC9 pass |
| 3 | F3 full-body accounting | Engineer | Complete | AC7, AC8 pass; plugin path verified |
| 4 | Regression tests, docs, install manifest | Engineer | Complete | Tests authored, not run; RC1 cases added after review r1 |
| 5 | Independent review and loop completion | Reviewer | Complete | r1 changes requested; r2 approved 86/100 (0 HIGH/MEDIUM); commit-time fixes reviewed in a follow-up loop |

## Concrete Steps

Feature checks (non-test, throwaway workspaces) from the Frontier root:
`pwsh -NoProfile -File .aria/asks/20261127-1601-adopt-meta-harness-concepts/verify/acN.ps1`
for N = 1..9; `ac9.ps1 -Manifest` adds the strict install-manifest check.
Regression suites (run only after loop completion with user consent):
`pwsh -NoProfile -File tests/runtime/task-records-behavior.ps1`,
`pwsh -NoProfile -File tests/skills/skill-accounting-behavior.ps1`,
`node --test tests/harness/frontier-hve-adoption.test.cjs tests/skills/plugin-architecture.test.cjs`.

## Validation and Acceptance

- [x] AC1-AC9 feature checks pass, including the strict install-manifest check (`ac9.ps1 -Manifest`).
- [x] Independent review with 0 HIGH/MEDIUM: r2 86/100; the commit-time follow-up loop r3 84/100.
- [ ] RC1-RC5 regression suites: authored, not run locally; `task-records-behavior.ps1` and `skill-accounting-behavior.ps1` are not yet in CI (US-05).

Validation command: `pwsh -NoProfile -File .aria/asks/20261127-1601-adopt-meta-harness-concepts/verify/ac1.ps1` (repeat for ac2-ac9).

## Artifacts and Notes

- Evidence: commit 68c23364 records the AC1-AC9 results and the r3 review; it ships to `master` through PR 465.
- Open decision Q1: the default `-MaxTokens` under full-body accounting.

## Outcomes & Retrospective

- Delivered F1-F3 and the docs and manifest step; AC1-AC9 and the strict install manifest pass.
- Independent review: r1 requested the missing RC1 regression cases; r2 approved at 86/100 with
  0 HIGH/MEDIUM findings and 5 LOW advisories.
- Not run: the RC1-RC5 suites, which are authored and wait for user consent.
- Open decisions: the default `-MaxTokens` under full-body accounting (2,000 defers large
  mandatory skills such as karpathy-guidelines); registering the new suites in CI; a repository
  test for the `frontier_task` `build()` boundary.
