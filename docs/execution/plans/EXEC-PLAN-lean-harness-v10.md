# Execution Plan: Lean Harness v10

**Author**: Frontier E2E SDLC
**Date**: 2026-12-19
**Status**: Complete

---

## Purpose / Big Picture

Make Frontier lighter and easier to follow for current frontier models (Claude
Opus 5.5, GPT-6.2 Astra). Remove content those models already handle, keep only
harness contracts and precise domain facts, and give the runtime a layout a new
contributor can read top-down. Success: fewer skills, instruction files and
docs with no lost gate or tested contract; runtime modules grouped by subsystem;
every suite matches the pre-change baseline.

## Progress

- [x] Baseline all suites in a clean worktree at 8eb75368.
- [x] Remove generic skills and language instructions; regenerate registries.
- [x] Remove obsolete docs (archive, completed plans, superseded guides).
- [x] Tighten agent instructions; drop obsolete tool guidance.
- [x] Group runtime modules into subsystem folders; rename numbered CLI modules.
- [x] Verify against baseline, independent review, commit.

## Surprises & Discoveries

- Observation: the 9.10.0 lean pass already rewrote all skills and agents to a
  scored minimum; CI rejects skill score regressions - Evidence:
  docs/execution/plans/EXEC-PLAN-lean-skills-agents.md (removed in this plan,
  see git history).
- Observation: the extension never ships agentx/hve alias copies; copy-assets.js
  only deletes those folders - Evidence: vscode-extension/scripts/copy-assets.js.
- Observation: install-manifest generate hashed CRLF working-tree files on
  Windows, so its output differed from a Linux run - Evidence: 400-line hash diff
  before the fix; generate now records LF-normalized hashes that verify accepts.
- Observation: the ai instruction glob `**/*ai*` matched main.*, domain.* and
  email.* files - Evidence: .github/instructions/ai.instructions.md applyTo.
- Observation: the repository-context evaluation scores against a frozen corpus
  commit, so its baseline module path and dataset paths keep the old layout -
  Evidence: independent review finding; scripts/evaluate-repository-context.ps1.

## Decision Log

- Decision: remove skills that restate general engineering knowledge (SOLID,
  generic debugging, documentation, API design, frontend basics, retrieval,
  reasoning-model advice, Karpathy and optimization guidelines) - Options: keep
  and trim; remove - Rationale: frontier models apply these without a skill and
  each listed skill costs metadata tokens on every request - Date/Author:
  2026-12-19, Frontier E2E SDLC.
- Decision: remove the Python, C#, TypeScript and React instruction files -
  Options: keep; trim; remove - Rationale: they impose generic style opinions on
  user workspaces and attach on every matching file - Date/Author: 2026-12-19,
  Frontier E2E SDLC.
- Decision: group runtime modules by subsystem (runner/, repository/,
  hydrafusion/) and package them as directories - Options: leave flat; group
  with forwarding shims; group outright - Rationale: each runtime release ships
  as one consistent tree, so old flat paths have no external callers; directory
  packaging removes four hand-kept file lists - Date/Author: 2026-12-19,
  Frontier E2E SDLC.

## Context and Orientation

Runtime: .frontier/runtime (CLI entry frontier-cli.ps1 dot-sources cli/*.ps1;
agentic-runner.ps1 dot-sources runner modules). Packaging: copy-assets.js,
scripts/install-manifest.ps1, packs/frontier-copilot-cli install scripts.
Skills: .github/skills with generated .github/registries/skills.json.

## Pre-Conditions

- [x] Plugin engine work committed (8eb75368); no open blockers.

## Plan of Work

Remove first, then tighten, then move code, then verify everything against the
baseline in a clean worktree so launcher shims in the working tree cannot skew
results.

## Steps

| # | Step | Owner | Status | Notes |
|---|------|-------|--------|-------|
| 1 | Baseline suites | Engineer | Done | clean worktree |
| 2 | Remove generic skills and instructions | Engineer | Done | regenerate registries |
| 3 | Remove obsolete docs | Engineer | Done | fix links |
| 4 | Tighten agents | Engineer | Done | keep validator phrases |
| 5 | Restructure runtime and CLI modules | Engineer | Done | update all path lists |
| 6 | Verify and review | Reviewer | Done | compare to baseline |

## Concrete Steps

Run every tests/** suite with the session runner in a clean worktree; run the
extension unit tests (npm test) and MCP tests (node --test).

## Blockers

| Blocker | Impact | Resolution | Status |
|---------|--------|------------|--------|

## Validation and Acceptance

- [x] Suite results equal or better than baseline - Validation command: every
  tests/** suite run on the changed tree; failures match the baseline set.
- [x] Skill validation passes - Validation command: pwsh scripts/validate-skill.ps1 ([PASS] 54/54)
- [x] Token budgets pass - Validation command: pwsh scripts/token-counter.ps1 -Action check ([PASS])
- [x] Extension unit tests unchanged - Validation command: npx mocha in vscode-extension ([PASS] 1281 passing, same 4 baseline failures)

## Idempotence and Recovery

Safe re-run command: git checkout of the affected paths; regeneration scripts
(generate-registries, install-manifest generate) are idempotent.

## Rollback Plan

git revert of the plan commits restores the previous layout and content.

## Artifacts and Notes

- Evidence: baseline and final suite results recorded in the loop evidence.
- Release #489: the lean harness ships in [9.12.0](../../guides/RELEASE-9.12.0.md).
  Validate the install manifest and VSIX against the clean release tree, not the
  local workspace launchers. GitHub creates the tag after preflight on `master`.

## Outcomes & Retrospective

- 9 generic skills, 4 language instruction files (+4 Cursor rules), 2 generic
  prompts and 40 obsolete docs (~102K tokens) removed; per-request metadata
  4,443 -> 3,924 tokens; always-on context unchanged at 614 tokens.
- Runtime root drops from 45 loose files to 16; runner/, repository/ and
  hydrafusion/ ship as directories, removing four hand-kept file lists of 28
  entries each and their drift risk.
- Lesson: grep-based path mapping misses glob enumerations (`agentic-runner-*`)
  and frozen-corpus references; search for patterns, not only literal names.