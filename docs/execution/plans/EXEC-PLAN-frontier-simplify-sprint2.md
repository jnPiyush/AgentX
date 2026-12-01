---
title: Execution Plan - Frontier Simplification Sprints 2 and 3
description: Slim the repository - remove dead extension code, keep session logs local, map the remaining folders, then split the runner, archive finished plans, group tests, retire unused skills and trim token overages, using meta_harness main-frontier-hve as the structural reference.
---

# Execution Plan: Frontier Simplification - Sprints 2 and 3

Status: Sprint 2 built (2026-11-30). Sprint 3 in progress on branch
`chore/slim-repo`: proposals 1, 2, 3, 5 and 6 below; proposal 4 is out of scope.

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
- [x] F11 (proposal 3) The release 9.6.2, 9.8.0 and 9.8.1 plans moved to
  `docs/archive/plans/`; the learnings that cite them point there.
- [x] F12 (proposal 1) `.frontier/runtime/agentic-runner.ps1` is now a 49-line
  entry (the original header and 19 dot-source lines in the original order) and
  19 `agentic-runner-<area>.ps1` modules beside it, holding the original code
  unedited. Every consumer covers the modules: the sandbox protected list, the
  Copilot CLI pack installers and manifest, the extension bundle list, the
  install-manifest generator and manifest, the version stamper, the pre-commit
  blocked-command exclusion, tests that read the runner source, and the
  repository-context evaluation queries.
- [x] F13 (proposal 2) The 67 tests in `tests/` now sit in six area folders:
  `runtime/`, `loop/`, `repository-context/`, `skills/`, `install/` and
  `harness/`; `test-framework.ps1` and `test-framework.sh` stay at the root and
  the hydrafusion fixtures moved beside their test. Each moved test resolves the
  repository root two levels up; CI workflows, the Azure pipeline, the
  structure suite, the parallel-agents skill and the living docs name the new
  paths.
- [x] F14 (proposal 5) Audited the 134 skills. 37 were never read in the 9
  indexed sessions and no agent references them, but none is covered by another
  skill (the closest description overlap is 0.39, between the two Cowork
  creators, which are separate features with their own prompts and tests), and
  31 of the 37 are used by templates, prompts, packs, the runtime, tests or other
  skills. No skill was retired; the table is under Artifacts and Notes.
- [ ] F15 (proposal 6) Bring the documents over their token budgets back under.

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
- 2026-11-30: Sprint 3 implements proposals 1, 2, 3, 5 and 6; moving the
  companions to their own repositories (proposal 4) is out of scope.
- 2026-11-30: The runner split moves code without editing it. Instead of golden
  output, two proofs show equivalence: the modules concatenated in load order,
  less each module's one-line header comment, equal the original body line for
  line, and dot-sourcing the old and new runner defines the same 257 functions
  with identical bodies.
- 2026-11-30: `agentic-runner-loop.ps1` stays at 966 lines because
  `Invoke-AgenticLoop` alone is 935 lines; splitting that function needs code
  edits, which this move rules out, so it is tracked as TD-019.
- 2026-11-30: The pre-commit blocked-command exclusion is anchored to the runtime
  runner files, so `tests/runtime/agentic-runner-behavior.ps1` is still scanned, and 14
  decorative separator comments were removed so the hook stays under 500 lines
  (TD-020 tracks a real split).
- 2026-11-30: Tests are grouped by the code they exercise. Completed records in
  `docs/artifacts/` and `EXEC-PLAN-frontier-hve-adoption.md` (which predates the
  six-section plan format) keep their old test paths, except two links that
  reference validation checks.
- 2026-11-30: A skill is retired only when no session read it, no agent or
  instruction loads it, and another skill covers it. Nine local sessions are too
  few to prove a shipped skill unused, so the third condition decides; no skill
  met it. Usage measured across installations would be the evidence to revisit.

## Plan of Work

Done in sprint 2: F8, F9 and F10 above. Sprint 3 order: 3 (F11), 1 (F12),
2 (F13), 5 (F14), 6 (F15), then one pull request to master.

1. Split `.frontier/runtime/agentic-runner.ps1` (5,729 lines, 262 KB) into
   modules behind the same entry point. Done (F12).
2. Group the 76 files in `tests/` by area, updating CI and runner paths. Done (F13).
3. Archive completed plans (release 9.6.2, 9.8.0, 9.8.1). Done (F11).
4. Move the optional companions to their own repositories. Out of scope.
5. Audit the 134 skills against usage and retire unused ones. Audited (F14);
   none met the retirement rule.
6. Trim the 98 documents over their token budgets, starting with `docs/GUIDE.md`.

## Validation and Acceptance

Validation command: `pwsh -NoProfile -File .aria/asks/20261128-0026-complete-features-simplify-ui-code/build/slim/run-sprint2-checks.ps1`
(local ask script: removed files absent, no unreachable production module, no
imports of removed modules, `tsc --noEmit`, session logs untracked and ignored,
map rows, references).
Validation command: `npx eslint src --ext ts` and `npx tsc -p ./ --noEmit` in `vscode-extension/`.
Validation command: `pwsh -NoProfile -File .aria/asks/20261128-0026-complete-features-simplify-ui-code/build/slim/check-runner-split.ps1`
and `check-runner-functions.ps1` in the same folder (runner split proofs), plus
`check-tests-move.ps1` (each moved test's root, helper, fixture and require paths
resolve, and no living file names an old test path),
`pwsh scripts/install-manifest.ps1 -Action verify -Strict` and
`node scripts/copy-assets.js --check` in `vscode-extension/`.

## Artifacts and Notes

- Evidence: `.frontier/state/loop-evidence/slim-repo/` (local) holds the check
  logs and the scan output; `.frontier/state/loop-evidence/runner-split/` holds
  the runner split proofs, gate results and the consumer scan.
- Extension coverage before the change was 86.08% lines and 77.33% branches;
  the removed modules were small next to the total, so the CI thresholds (80/73)
  keep their margin. CI confirms on the pull request.

### F14 skill audit

Skills never read in the indexed sessions and not referenced by an agent, with
the closest other skill by description-word overlap (Jaccard) and what else
names them (approximate, by name match; package and install-manifest
registration excluded).

| Skill | Closest skill (overlap) | Named by |
|-------|--------------------------|----------|
| `ai-systems/agent-memory-systems` | ai-systems/cognitive-architecture (0.18) | skills x2 |
| `ai-systems/agent-observability` | ai-systems/ai-agent-development (0.11) | skills x9 |
| `ai-systems/ai-safety-and-red-teaming` | ai-systems/llm-gateway-and-routing (0.09) | skills x7 |
| `ai-systems/anthropic-claude` | ai-systems/foundry-sdk (0.23) | skills x1 |
| `ai-systems/cognitive-architecture` | ai-systems/agent-memory-systems (0.18) | pack, test, skills x4 |
| `ai-systems/computer-use-and-browser-agents` | ai-systems/ai-agent-development (0.10) | skills x2 |
| `ai-systems/foundry-sdk` | ai-systems/anthropic-claude (0.23) | registration only |
| `ai-systems/langgraph` | ai-systems/ai-agent-development (0.14) | template, skills x6 |
| `ai-systems/llm-gateway-and-routing` | ai-systems/voice-agents (0.09) | skills x2 |
| `ai-systems/mcp-apps-development` | ai-systems/mcp-server-development (0.12) | pack, template |
| `ai-systems/mcp-server-development` | ai-systems/ai-agent-development (0.21) | pack, template, skills x3 |
| `ai-systems/multi-agent-orchestration` | ai-systems/ai-agent-development (0.15) | skills x4 |
| `ai-systems/prompt-versioning` | ai-systems/model-drift-management (0.13) | skills x2 |
| `ai-systems/reasoning-models` | ai-systems/prompt-engineering (0.11) | skills x2 |
| `ai-systems/synthetic-data-generation` | ai-systems/model-fine-tuning (0.12) | registration only |
| `ai-systems/tool-use-and-function-calling` | ai-systems/mcp-server-development (0.12) | skills x4 |
| `ai-systems/vector-databases` | ai-systems/rag-pipelines (0.12) | skills x1 |
| `ai-systems/voice-agents` | ai-systems/ai-agent-development (0.11) | registration only |
| `architecture/cost-analysis` | design/visual-regression (0.06) | pack, test, skills x3 |
| `architecture/infra-governance` | design/accessibility (0.09) | pack, test, skills x2 |
| `data/cosmos-db` | development/type-safety (0.09) | registration only |
| `development/code-hygiene` | development/scrub (0.24) | runtime, skills x4 |
| `development/cowork-plugin-creator` | development/cowork-skill-creator (0.39) | prompt, test |
| `development/cowork-skill-creator` | development/cowork-plugin-creator (0.39) | prompt, test, skills x1 |
| `development/dependency-management` | development/configuration (0.10) | pack |
| `development/dispatching-parallel-agents` | ai-systems/ai-agent-development (0.07) | registration only |
| `development/experimentation-loop` | development/git-worktrees (0.09) | skills x2 |
| `development/no-ai-slop` | development/scrub (0.08) | pack, test |
| `development/skill-creator` | development/cowork-skill-creator (0.16) | pack, test |
| `development/strategic-compaction` | ai-systems/langgraph (0.07) | registration only |
| `development/type-safety` | development/logging-monitoring (0.16) | pack |
| `document/pdf` | document/docx (0.24) | agent, extension, runtime, template, test, skills x6 (the word "pdf", not the skill path) |
| `domain/clm` | domain/corporate-governance (0.24) | pack, skills x6 |
| `domain/corporate-governance` | domain/clm (0.24) | pack, skills x1 |
| `languages/postgresql` | languages/sql-server (0.26) | pack, script, template, test, skills x11 |
| `languages/rust` | languages/go (0.24) | pack, runtime, skills x3 |
| `languages/sql-server` | languages/postgresql (0.26) | pack, skills x1 |
