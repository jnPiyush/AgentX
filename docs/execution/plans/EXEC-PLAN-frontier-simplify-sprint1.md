---
description: 'Execution plan for simplification sprint 1: split the Frontier CLI into modules, replace the tree side panel with a Mission Control webview (with Telemetry, Visuals and Skills & packs pages), and add a repository map.'
---

# Execution Plan: Frontier Simplification - Sprint 1

**Author**: Frontier-HVE Auto (caller-authorized; user unavailable during the run)
**Date**: 2026-11-28
**Status**: Complete (regression suites not run)

---

## Purpose / Big Picture

The user asked to complete the meta_harness feature set while simplifying the
VS Code extension's Mission Control UI and making the code and file structure
easier to follow. The PRD
[PRD-meta-harness-completion.md](../../product/PRD-meta-harness-completion.md)
orders the work into sprints. Sprint 1 delivers the simplification foundation:

- F1 (US-01): `.frontier/runtime/frontier-cli.ps1` (10,497 lines) becomes a
  239-line entry point (parameters, state paths, argument parsing, router) plus
  36 modules in `.frontier/runtime/cli/` (each <= 500 lines).
- F2 (US-02): a Mission Control webview modelled on the Frontier-HVE Mission Control
  (meta_harness main-frontier-hve) replaces the tree side panel (Work, Status,
  Templates, Skills): a sidebar view (needs you, journey, one next step, loop meter,
  work) and a dashboard panel (Overview with the quality loop, Workflow, Telemetry, Visuals,
  Skills & packs, Setup).
- F3 (US-03): a "Repository Map" section in `CONTRIBUTING.md`.
- F4: Telemetry page - per-request activity of a Copilot chat from its local
  transcript (time, model turns, tool calls by group, failed calls, estimated tokens,
  skills and files read).
- F5: Visuals page - the graphify code graph (build on request, deterministic SVG
  layout, node details, hub finder, install guidance when graphify is missing).
- F6: Skills & packs page - skills used per request and per chat, installed plugins
  with Enable, Disable and Uninstall, hash-confirmed Install from a folder or example.
- F7: Workflow page - the Plan and Work pages merged: the request with progress over
  stages and tasks, each stage opening into the plan's checklist items for it (next task
  marked, each opens the plan at its line), then the backlog of open issues. The separate
  Quality loop page is dropped: the Overview's loop meter gains the iteration history.

P2-P8 of the PRD (US-04..US-43) remain for later sprints.

## Progress

- [x] PRD and sprint backlog (ask folder `backlog/`).
- [x] Mission Control clickthrough and state flows (ask folder `sprint-design/v2/`, after the tree design was rejected).
- [x] F1 split, consumer updates, equivalence and golden checks.
- [x] F2 Mission Control webview, host model, wiring, tests updated, host-model check.
- [x] F3 repository map and its check.
- [x] F4-F6 Telemetry, Visuals and Skills & packs pages, host modules, tests written, host-model and render checks.
- [x] F7 Workflow page (commit 2ac92e16 holds F1-F6; F7 follows in its own loop and commit).
- [ ] Regression suites: not run (need explicit user consent).

## Surprises & Discoveries

- The CLI defined `ConvertTo-StringArray` twice; PowerShell keeps the later
  definition, so the split keeps only that one. Callers written for the earlier
  semantics are unchanged behaviour today and are listed for a later fix.
- Golden runs exposed pre-existing failures (unchanged by the split): `config
  get <missing key>`, `lessons list`, `lessons stats` and `audit harness` in a
  fresh workspace throw.
- `config` and `context-parsers status` print hashtables in a per-process order;
  golden comparison sorts keys and `key = value` runs.
- The loop preflight typechecks `companions/video-studio` whenever TypeScript is
  in scope; restore it with `npm ci --prefix companions/video-studio --ignore-scripts`.
- Copilot Chat transcripts record tool inputs and success, not tool outputs, so
  Telemetry estimates tokens from prompts, replies, tool inputs and file sizes only.
- graphify is not installed on the build machine; the Visuals render check uses a
  node-link graph of the extension's own TypeScript imports instead.

## Decision Log

| Decision | Why |
|----------|-----|
| Move functions verbatim; rewrite `$PSScriptRoot` to `$Script:INSTALL_RUNTIME_DIR` | Behaviour-preserving split that a text-equality check can prove |
| Modules hold function definitions only, loaded in a fixed list | Load order and globals stay identical to the single file |
| `cli/` joins the sandbox block list, pre-commit validator pathspec and loop tool identity | Modules implement the gates, so they need the same protection as the CLI |
| Webview (sidebar view `frontier-work` + dashboard panel), not a TreeView | User direction: no tree side panel; follow the Frontier-HVE Mission Control. Strict CSP, text-only DOM building, allow-listed host actions |
| The host builds one JSON model; the webview only renders it | All CLI parsing stays testable TypeScript; the webview holds no logic that can drift |
| Next step is shown with its command; Prepare in terminal types it without Enter | Nothing runs by itself; placeholders get filled by the user |
| Templates and Skills trees move into the Library page | One side panel view; the tree provider classes stay unregistered until a follow-up removes them with their tests |
| Telemetry reads Copilot Chat transcripts and labels tokens as estimates | The only per-request record available locally; no billed counts exist there |
| Telemetry, Visuals and packs data are read only after their page is first opened, while the dashboard is open | Keeps the sidebar refresh to the task, loop and issue reads |
| graphify runs only on a click (`extract --code-only --no-viz`), one build at a time, output in Frontier's state folder (`.frontier/state/graph/`, or the private state root) | Nothing heavy runs by itself; state stays out of the repository in private-state mode |
| Install graphify and Install plugin never run silently | Graphify install is typed into a terminal without Enter; plugins install only after a modal shows id, version, SHA-256 and tools, passed back as `-ConfirmHash` |
| Plugin names, examples, chat ids and openable files are checked against the last model | The webview cannot name arbitrary plugins, paths or sessions |
| Library page becomes Skills & packs (page id stays `library`) | One place for skills used, packs and the skill library |
| Plan and Work merge into Workflow; stage tasks come from the bound plan's checklists | Task records hold only stage name, status and acceptance, and issues carry no stage link; plan checklists under a stage heading or stage list item are the tasks until feature records exist |
| Repository map lives in `CONTRIBUTING.md` | The newcomer entry point; no new file to keep in sync |

## Context and Orientation

- Entry chain: `frontier.ps1` -> `frontier-cli.ps1` -> `cli/*.ps1`.
- Consumers updated for `cli/`: `vscode-extension/scripts/copy-assets.js`,
  `scripts/install-manifest.ps1` and the manifest, both pack manifests, the
  Copilot CLI pack installers, `workspace-sandbox.ps1`, `.github/hooks/pre-commit`,
  `loop-engineering.ps1`, the repository-context evaluation queries, and the
  tests that read, parse or copy the CLI.
- Extension: `src/views/missionControl{Data,Model,Sources,Html,Provider}.ts`,
  `src/views/missionControl{Telemetry,Graph,Packs,Actions}.ts` (F4-F6), `src/views/missionControlWorkflow.ts` (F7),
  `src/views/registry.ts`, `package.json` views and menus, and the webview in
  `media/mission-control/` (`ui`, `views`, `telemetry`, `visuals`, `packs`, `pages`, `app`).

## Pre-Conditions

- PowerShell 7.4+, Node 24, Git with this worktree on `feat/frontier-simplify-sprint1`.
- Extension dependencies installed (`npm ci`), companion dependencies restored.

## Plan of Work

Split first and prove equivalence, then change the UI, then document the map.
Each feature has a non-test check; suites run only with consent.

## Steps

1. Split the CLI with a generator and keep the split report.
2. Update every consumer of the single-file CLI.
3. Prove equivalence: function text, residue statements, parser, sizes, module list and 43 golden outputs.
4. Build the Mission Control webview and host model, update its tests, render every state.
5. Write the repository map and check links, folders, modules and commands.
6. Add the Telemetry, Visuals and Skills & packs host modules and pages, then render them with real data.
7. Merge Plan and Work into the Workflow page with plan tasks per stage.

## Concrete Steps

| Check | Command | Result |
|-------|---------|--------|
| F1 equivalence | `verify-f1.ps1 -GoldenBefore before-a -GoldenAfter after` (ask folder `build/f1/`) | pass, 350 functions, 43 golden cases |
| Install manifest | `pwsh scripts/install-manifest.ps1 -Action verify -Strict` | clean (403 files) |
| Bundle parity | `node vscode-extension/scripts/copy-assets.js --check` | passed |
| F2 compile and lint | `npx tsc -p ./`, `npx eslint src/views ...` in `vscode-extension/` | exit 0 |
| F2 host models | `node real-models.js` (ask folder `build/f2/`): compiled host code, 9 states | pass |
| F2 webview | clickthrough `sprint-design/v2/index.html` renders those models; 19 screenshots, keyboard tabs checked | no script errors |
| F3 map | `verify-f3.ps1` (ask folder `build/f3/`) | pass |
| F4-F6 host models | same `real-models.js`: this chat's transcript, a sample node-link graph, canned plugin list plus the workspace example | pass (47 requests, 120 of 145 nodes, 1 plugin, 1 example) |
| F4-F6 webview | clickthrough pages Telemetry, Visuals, Skills & packs in dark and light; request and node selection, node search | no script errors, no horizontal overflow at 699 px |
| F7 host model and webview | `real-models.js`: stages design 2/2, build 2/4, test 0/2, 1 other plan item, 2 open issues; clickthrough of Workflow in dark, light and no-task, disclosure state kept across a redraw, Enter toggles a stage | pass, no script errors |
| File links | `probe-openable.js` (ask folder `build/f8/`): graph nodes inside the workspace, transcript paths local and absolute | pass |
| PR 465 CodeQL fix | `probe-readers.js` (ask folder `build/ci465/`): plan and graph.json read through one descriptor; missing, malformed, folder, cache, refresh and size cap | pass, 9 of 9 |

## Validation and Acceptance

- [x] F1: read-only CLI output equals the single-file CLI on 42 golden cases; 350 functions defined once; entry and modules at most 500 lines.
- [x] F2-F7: the webview renders every host-model state without script errors; Workflow lists plan tasks per stage.
- [x] F3: the Repository Map names every folder, entry point and CLI module.
- [x] Webview file links open only contained graph nodes and local transcript paths.
- [x] CodeQL js/file-system-race alerts 205 and 206 resolved: no check-then-read by path.
- [x] Independent reviews with 0 HIGH/MEDIUM: F1-F6 81/100, F7 88/100, file links 84/100.
- [ ] Regression suites: not run locally (consent declined); CI Quality Loop on ubuntu and macos passed on PR 465.
- [ ] Extension Development Host smoke run and an axe scan (US-50).

Validation command: `pwsh -NoProfile -File <ask>/build/checks/run-sprint-checks.ps1 -LogPath <log>` runs every non-test check above in one log.

## Artifacts and Notes

- Evidence: `.frontier/state/loop-evidence/` (local) holds each run's log; the last combined run printed [PASS] for every non-test check.
- PR 465 (`feat/frontier-simplify-sprint1` into `master`) also carries the P1-P3 commit 68c23364.
- Learning: `docs/artifacts/learnings/LEARNING-frontier-simplify-sprint1.md`.
- Open decisions: Q1 default skill budget, Q6 pack provenance review, Q8 telemetry excerpt opt-in.

## Outcomes & Retrospective

Sprint 1 leaves the runtime easier to navigate (largest file 468 lines instead
of 10,497), one Mission Control view instead of four tree views, and a map from folders to modules.
Mission Control also shows per-request chat telemetry, a code map and the packs in use.
Behaviour is unchanged except for the sidebar and the new pages. Regression suites were not run
locally; the CI Quality Loop ran them on PR 465. Next sprint: US-04..US-10 (needs the default skill
budget decision).
