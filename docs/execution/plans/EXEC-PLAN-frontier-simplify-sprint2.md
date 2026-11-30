---
title: Execution Plan - Frontier Simplification Sprint 2
description: Slim the repository - remove dead extension code, keep session logs local and map the remaining folders, using meta_harness main-frontier-hve as the structural reference.
---

# Execution Plan: Frontier Simplification - Sprint 2

Status: Sprint 2 increment built on branch `chore/slim-repo` (2026-11-30).

## Purpose / Big Picture

The repository should be lighter and easier to follow without losing a product
feature. meta_harness (`main-frontier-hve`) keeps concerns apart: `tools/` by
concern (loop, map, observe, plugins, skills), `extension/`, `skills/`,
`templates/`, `hooks/`, tests grouped by area and a 5-file `.github/`. This
sprint removes code nothing runs, stops tracking session logs and maps the
remaining folders; larger moves are planned below for a decision.

## Progress

- [x] 2026-11-30 Read-only scans: import-graph reachability from
  `vscode-extension/src/extension.ts`, name references for `.frontier/runtime/`,
  `scripts/`, `prompts/` and `memories/`, asset references, and the extension
  manifest's views and commands.
- [x] F8 Removed 9 extension modules (1,296 lines) that no production code
  imported (8 were imported only by tests, `hireAgentInternals.ts` by nothing)
  and their 6 test files (824 lines): the old agent, skill and template tree
  providers, the harness evaluator, the startup dependency check and the
  hire-agent internals. Production modules: 145 -> 136, all reachable except the
  end-to-end suite entry that the test runner loads by path. Exports only those
  providers used were removed from the kept skill and template helpers, and the
  template resolution and parsing cases moved to a direct test of the helper.
- [x] F9 `memories/session/` (82 KB of session logs) is no longer tracked; the
  files stay on disk and `.gitignore` covers the folder. Installers still create
  the folder and seed `memories/` from `.frontier/runtime/templates/memories`.
- [x] F10 The Repository Map in `CONTRIBUTING.md` lists `memories/` and `prompts/`.

## Decision Log

- 2026-11-30: Kept every script; each has a caller or is a documented manual tool
  (`audit-vscode-mock.ps1`, `export-portable-skill.ps1`, shipped in the install
  manifest).
- 2026-11-30: Kept `memories/*.md` (read by `frontier lessons`) and `prompts/`
  (reference prompts; `dream-consolidation.md` is read by `scripts/dream.ps1`).
- 2026-11-30: Feature-level folders (companions, packs, examples) and structural
  moves are proposals below, not part of this increment.
- 2026-11-30: `parseTemplate` behavior was kept as is. It reads input keys indented
  by one space while the shipped templates use two, so Mission Control's Library
  shows no input counts for them; fixing it is a separate bug fix.

## Plan of Work

Done in this sprint: F8, F9 and F10 above. Proposed next, each needing a decision:

1. Split `.frontier/runtime/agentic-runner.ps1` (5,729 lines, 262 KB) into
   modules behind the same entry point, proven by golden output as the CLI split was.
2. Group the 76 files in `tests/` by area, updating CI and runner paths.
3. Archive completed plans (release 9.6.2, 9.8.0, 9.8.1); renamed `EXEC-PLAN-*`
   files must then meet the harness-compliance sections.
4. Move the optional companions to their own repositories.
5. Audit the 134 skills against usage and retire unused ones.
6. Trim the 98 documents over their token budgets, starting with `docs/GUIDE.md`.

## Validation and Acceptance

Validation command: `pwsh -NoProfile -File .aria/asks/20261128-0026-complete-features-simplify-ui-code/build/slim/run-sprint2-checks.ps1`
(local ask script: removed files absent, no unreachable production module, no
imports of removed modules, `tsc --noEmit`, session logs untracked and ignored,
map rows, references).
Validation command: `npx eslint src --ext ts` and `npx tsc -p ./ --noEmit` in `vscode-extension/`.

## Artifacts and Notes

- Evidence: `.frontier/state/loop-evidence/slim-repo/` (local) holds the check
  logs and the scan output.
- Extension coverage before the change was 86.08% lines and 77.33% branches;
  the removed modules were small next to the total, so the CI thresholds (80/73)
  keep their margin. CI confirms on the pull request.
