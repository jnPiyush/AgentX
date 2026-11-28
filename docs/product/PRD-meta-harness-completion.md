<!-- hve-document: {"kind": "prd", "sha256": "78a976496cd892055a95ee55dcad83a69bdbe818736bc0483f29d71088970e7e", "slug": "meta-harness-completion", "source": "builtin:prd@1"} -->
<!-- hve-template: prd@1 -->
# Product Requirements Document

<!-- hve-section: context -->
## Context and Evidence

| Field | Value |
| --- | --- |
| Product | Frontier (AgentX repository): complete the meta_harness adoption, simplify Mission Control, simplify the code structure |
| Owner | Product Manager persona, Frontier-HVE Auto ask `20261128-0026-complete-features-simplify-ui-code` |
| Approver | The user (repository owner); no approval is recorded |
| Status | Draft for the backlog gate, 2026-11-28 |
| Backlog | `.aria/asks/20261128-0026-complete-features-simplify-ui-code/backlog/backlog.md` (US-01 to US-43) |
| Design | `.aria/asks/20261128-0026-complete-features-simplify-ui-code/backlog/technical-design.md` (solution architect, in progress) |

User request (verbatim): "let's complete entire feature set, while you do that simplify the
vscode extension mission control UI, also optimize the Agentx code, file structure, curretly
it too complecate to understand and follow"

### Problems

1. **The feature set is incomplete.** The adoption plan gives 41 upstream concepts (C01-C41)
   a disposition, a phase (P0-P8) and an acceptance criterion (EV-1, EV-2). Delivered: the
   P0 asset inventory (first slice, uncommitted in the main checkout), P1 durable task
   records and the C21 part of P3 (commit 68c23364, EV-3). Open: 9 carried items (EV-3 to
   EV-7 and the P0 exit), the rest of P3, and P2 and P4 to P8.
2. **Mission Control is complicated.** The Frontier activity bar holds 4 tree views, 52
   commands and 13 settings (EV-8). Work and Status show issues, pending clarification and
   environment health; no view combines task, stage, loop state and next action (EV-9).
   P4 of the plan would add 8 upstream tabs (EV-10); the user asks for a simpler UI.
3. **The code is hard to follow.** 53 of 490 code files exceed the 500-line rule (EV-12);
   the CLI alone has 10,497 lines (EV-11). The user reports that the code and file
   structure are too complicated to understand and follow.

### Evidence

| ID | Evidence | Source |
| --- | --- | --- |
| EV-1 | C01-C41 dispositions, 8 mandatory constraints, current owners, rejected alternatives | `docs/execution/plans/EXEC-PLAN-meta-harness-adoption.md` (main checkout) |
| EV-2 | P1-P8 scope, exits, rollbacks, dependency view, non-imports, verification boundaries | `docs/execution/plans/EXEC-PLAN-meta-harness-adoption-phases.md` (main checkout) |
| EV-3 | P1 and C21 delivered; review r2 approved 86/100 with 0 HIGH/MEDIUM; suites authored, not run; open: default `-MaxTokens`, CI registration, MCP `build()` test, binder errors | `docs/execution/plans/EXEC-PLAN-meta-harness-p1-p3.md` |
| EV-4 | Carried LOW findings: a linked record is reported as `internal`; the store scan parses every record | `.aria/asks/20261127-1601-adopt-meta-harness-concepts/build/review.md` |
| EV-5 | No suite is registered in CI; the MCP `build()` boundary is exercised only in the ask folder | `.aria/evaluations/input/20261127T231442Z-p0-scores.json` |
| EV-6 | Human `task list` writes a record's error text to stderr without control-character replacement | `scripts/task-records.ps1` line 281 |
| EV-7 | The 2,000-token default defers karpathy-guidelines (~2,087 tokens) and iterative-loop (~4,161) under full-body accounting | EV-3 Outcomes; repository memory 2026-11-27 |
| EV-8 | One `frontier-sidebar` container with Work, Status, Templates and Skills; 52 commands; 13 settings | `vscode-extension/package.json` at 68c23364, counted 2026-11-28 |
| EV-9 | Work: overview, open issues, pending clarification or plan approval. Status: version, mode, workspace, GitHub MCP, ADO MCP, LLM adapter, Azure skills | `vscode-extension/src/views/workTreeProvider*.ts`, `statusTreeProvider.ts` |
| EV-10 | Upstream Mission Control tabs: Live, Plan, Progress, Files, Other tasks, Telemetry, Skills/Packs, Settings | C30 in EV-1 |
| EV-11 | Lines at 68c23364: `frontier-cli.ps1` 10,497; `agentic-runner.ps1` 5,729; `repository-context.ps1` 1,702; `scripts/plugins.ps1` 1,270; `mcp-server/index.js` 1,007 | line counts, 2026-11-28 |
| EV-12 | 490 code files, 126,607 lines, 53 files over 500 lines | orchestrator inventory for this ask; counting rule not yet pinned (FR-004) |

### Research Summary

- Sources: EV-1 to EV-12. Upstream `muralim-ai2/meta_harness` (`main-frontier-hve`, e11ce155)
  is used through the EV-1 evidence index; it was not re-inspected for this PRD.
- Findings carried from EV-1: Frontier already owns most mechanisms, so reuse owners instead
  of porting managers; recovery needs stronger signals; budgets must count full skill reads;
  upstream docs and configuration disagree (2,000 vs 32,000 tokens); upstream guards are
  partly advisory; upstream research numbers are not Frontier evidence; host parity is
  conditional.
- Chosen approach: selective native adoption into existing owners (EV-1 recommendation, not
  an approved ADR). Rejected: a wholesale merge (second extension and state authority) and a
  Python sidecar (required runtime and a parallel policy engine).
- Mission Control: one read-only view with collapsed sections instead of 8 tabs, because the
  user asked for simplification; the P4 data rules (bounded reads, honest unknowns, no
  auto-send) still apply.
- Model Council: not convened for this draft (Q9).

<!-- hve-section: users -->
## Users and Journeys

| ID | User | Need |
| --- | --- | --- |
| U1 | Maintainer (repository owner) | Change a command in one small module safely, approve gates, see what remains of the feature set |
| U2 | Newcomer contributor | Find the file that owns a folder, entry point or command from one page |
| U3 | Practitioner in VS Code | See task, stage, loop state and the one next action in one view |
| U4 | Independent reviewer | Evidence links and revision-bound acceptance, never self-attestation |
| U5 | Release engineer | Manifest, bundling and upgrade stay correct when files move |
| U6 | Evaluation specialist | Reproducible opt-in experiments with raw receipts |
| U7 | Multi-host user | The same gates on every supported host, with gaps reported |

| ID | Journey | When |
| --- | --- | --- |
| J1 | U3 opens the Frontier activity bar. Mission Control shows the task, stages with acceptance and plan status, loop status and one next action. No task: how to start. Failure: an error with one fix. Plan edited after acceptance: stale, next action reconcile | Sprint 1 |
| J2 | U2 opens the code map, finds the module behind `frontier loop` and opens it | Sprint 1 |
| J3 | U1 edits one module of at most 500 lines; read-only golden outputs stay identical; the loop review approves | Sprint 1 |
| J4 | U1 runs a feature loop with locked checks; repeated failure pauses for a human; U1 resumes | P2 |
| J5 | U6 moves a candidate skill to admitted with paired evidence inside the published budget | P3 |
| J6 | U3 picks a preset or lifecycle; stage gates and handoffs are recorded on the task | P5 |
| J7 | U7 exports to another host; unsupported gates stay pending | P6 |
| J8 | U5 upgrades; old tasks and sessions stay readable; an optional dry-run `.aria/` import | P8 |

<!-- hve-section: goals -->
## Goals and Success Metrics

Numbers without a cited source are proposed targets for the user to confirm at the backlog gate.

| ID | Goal | Baseline | Target | Measurement |
| --- | --- | --- | --- | --- |
| G1 | Complete the feature set | P1 and C21 delivered; P0 first slice; P2 and P4-P8 not started | Each of C01-C41 meets the EV-2 success threshold: verified parity (Retain, Extend, Adapt), reproducible experiment with limitations (Research) or documented alternative (Exclude) | Concept-status register (FR-013) with evidence links |
| G2 | Simple Mission Control | 2 views needed for work and health; no view shows stage, loop state and next action | 1 view answers task, stage with acceptance and plan status, loop status and next action; container 4 -> 3 views; 0 tabs added; commands <= 52 | Screenshots of 4 states; `package.json` counts |
| G3 | Smaller files | CLI 10,497 lines; 53 files over 500 (EV-11, EV-12) | Sprint 1: CLI entry and every extracted module <= 500 lines. Backlog end: the 5 files in EV-11 split the same way or carry a recorded exception; the count never rises between sprints | Size report (FR-004) each sprint |
| G4 | Newcomer orientation | No single code map | One page (<= 150 lines) covering 100% of top-level folders, entry points and `frontier help` commands | AC-005 to AC-007 |
| G5 | No regressions from simplification | Not measured | 100% of listed read-only commands keep identical golden output; function-set parity | AC-001, AC-003, AC-009 |
| G6 | Gates intact | 8 mandatory constraints (EV-1) | 0 weakened gates across all stories | NFR-001 in each independent review |
| G7 | Carried items closed | 9 open: default budget, CI, MCP test, binder errors, unsanitized output, `internal` vs invalid, unbounded scan, P0 compatibility, P0 reuse clearance | 0 open: fixed or closed by a recorded user decision | Backlog status |

<!-- hve-section: scope -->
## Scope and Non-Goals

In scope (stories in the backlog):

| Epic | Scope | PRD |
| --- | --- | --- |
| E1 Code and structure | Split the 5 largest files behind unchanged entry points; one-page code map; advisory size report | FR-001 to FR-004 |
| E2 Simple Mission Control | One read-only view replacing Work and Status; later collapsed sections (links, features, other tasks, loadout), a revision-bound action, a command and setting review | FR-005 to FR-012 |
| E3 Foundation hardening | P0 integration, concept register, compatibility decisions, reuse clearance; carried P1 and P3 items | FR-013 to FR-020 |
| E4 P2 feature contracts and recovery | Locked checks, enforced pause, recovery signals, scoped workers, shared budget, candidate binding | FR-021 to FR-026 |
| E5 P3 skills, context and learning | Admission states, context closure, paired evaluation, preferences, learning staging | FR-027 to FR-031 |
| E6 P4 optional observation | Opt-in Copilot observation into the native usage schema; no telemetry tab | FR-032 |
| E7 P5 lifecycle and deliverables | Lifecycle catalog, presets, solution-map overlays, output reflection, template, pack, prototype and deck parity | FR-033 to FR-037 |
| E8 P6 cross-host parity | Per-host exports and normalized events; host-dependent | FR-038 |
| E9 P7 research | Controlled experiments; research-only | FR-039 |
| E10 P8 packaging | Incremental releases; dry-run `.aria/` import | FR-040, FR-041 |

Non-goals:

- The 8-tab upstream layout, a Telemetry tab or a Settings tab. New information enters
  Mission Control only as a collapsed section tied to a named user need.
- Moving or renaming top-level folders or installed paths (`.frontier/runtime/frontier.ps1`,
  `frontier-cli.ps1`); C38 asks for logical boundaries, not root churn.
- Changing the Templates and Skills views in Sprint 1.
- Behavior changes inside split stories: splits move code; fixes ship as separate stories.
- Anything on the EV-2 "Explicit Non-Imports" list, including a second Python runtime or
  extension, ARIA aliases, advisory-only protected-state enforcement, automatic guard
  waivers, automatic commits, pushes or PRs, and imported benchmark numbers.
- Default-on telemetry, test suites inside loops or reviews, calendar dates and remote issues.

<!-- hve-section: requirements -->
## Functional Requirements

Priority is Must, Should or Could. Concept IDs are in brackets; stories are in the backlog.

| ID | Pri | Requirement (user outcome) | AC | Stories |
| --- | --- | --- | --- | --- |
| FR-001 | Must | `frontier-cli.ps1` is split into cohesive modules behind the same entry path and invocation, with no behavior change [C38] | AC-001 to AC-004 | US-01 |
| FR-002 | Must | A one-page code map shows the owner of every top-level folder, entry point and CLI command | AC-005 to AC-007 | US-03 |
| FR-003 | Should | `agentic-runner.ps1`, `mcp-server/index.js`, `repository-context.ps1` and `scripts/plugins.ps1` are split with the FR-001 method [C38] | AC-008, AC-009 | US-12, US-13, US-22, US-28 |
| FR-004 | Should | An advisory size report lists code files over 500 lines against a committed baseline [C26] | AC-010 | US-11 |
| FR-005 | Must | One read-only Mission Control view replaces Work and Status and shows task, stages with acceptance and plan status, loop status and exactly one next action [C30] | AC-011 to AC-013 | US-02 |
| FR-006 | Must | Mission Control has distinct empty, loading, error and stale states, each with at most one action | AC-014 | US-02 |
| FR-007 | Must | Mission Control never writes state, sends chat or runs checks, and stops reading when hidden [C30] | AC-015, AC-016 | US-02 |
| FR-008 | Should | Mission Control opens the plan, review and evidence files, contained in the workspace | AC-017 | US-17 |
| FR-009 | Should | Mission Control shows feature progress as a collapsed section once P2 contracts exist [C09, C30] | AC-018 | US-25 |
| FR-010 | Could | Mission Control shows other open tasks and the current skill loadout against its budget [C21, C30] | AC-019 | US-26 |
| FR-011 | Could | The next action runs only by explicit click, bound to the task revision [C08] | AC-020 | US-27 |
| FR-012 | Should | Every command and setting has a keep, merge, hide or remove decision, and agreed changes ship | AC-021 | US-14 |
| FR-013 | Must | P0 artifacts are on the delivery branch and a register tracks C01-C41, including blindspots [C01, C41] | AC-022 | US-09 |
| FR-014 | Must | P0 compatibility decisions fix record versions, import policy and a host capability baseline | AC-023 | US-10 |
| FR-015 | Must | File-level reuse clearance precedes any verbatim upstream copy | AC-024 | US-18 |
| FR-016 | Must | The default skill budget under full-body accounting is the user's choice, stated once [C21] | AC-025 | US-04 |
| FR-017 | Must | The new suites run in CI | AC-026 | US-05 |
| FR-018 | Must | A repository test guards the MCP `frontier_task` read-only `build()` boundary | AC-027 | US-06 |
| FR-019 | Should | `task-records.ps1` errors follow one contract and print no control characters | AC-028 | US-07 |
| FR-020 | Should | Task-store scans stop at the record cap and report overflow | AC-029 | US-08 |
| FR-021 | Must | Feature checks are locked, amended only by approval, and split into non-test and consented test checks [C09, C28] | AC-030 | US-15 |
| FR-022 | Must | Repeated failure enters a pending-human state instead of retrying [C11, C12, C13] | AC-031 | US-19 |
| FR-023 | Should | Recovery uses output fingerprints, tool outcomes, file digests and baseline identity [C11] | AC-032 | US-20 |
| FR-024 | Should | One fresh worker runs per approved feature, with recorded identity [C10, C15, C28] | AC-033 | US-23 |
| FR-025 | Should | Delegates share one budget; continuation is recorded [C14] | AC-034 | US-24 |
| FR-026 | Could | Only the ticked, current candidate can be promoted [C27] | AC-035 | US-38 |
| FR-027 | Must | Skills move through candidate, provisional, admitted and rejected states with digest-bound evidence [C19, C28] | AC-036 | US-16 |
| FR-028 | Should | A context closure report covers instructions, skills, agents and MCP declarations [C22, C17] | AC-037 | US-21 |
| FR-029 | Should | Candidate skills are admitted only with paired evaluation evidence [C20] | AC-038 | US-30 |
| FR-030 | Could | Explicit preferences, with provenance, override inferred ones [C18] | AC-039 | US-34 |
| FR-031 | Could | Learnings become skills only through staged, reviewed promotion [C34] | AC-040 | US-36 |
| FR-032 | Could | Opt-in Copilot observation feeds the native usage schema with retention and disable [C29, C40] | AC-041 | US-37 |
| FR-033 | Should | A versioned, data-only lifecycle catalog records stage gates and handoffs on the task [C07, C35] | AC-042 | US-29 |
| FR-034 | Should | Lite, Auto, Collab and Prototype presets route to existing roles [C03] | AC-043 | US-31 |
| FR-035 | Should | Curated concept overlays extend the existing repository index [C16] | AC-044 | US-32 |
| FR-036 | Should | Output reflection blocks on missing required evidence [C33] | AC-045 | US-33 |
| FR-037 | Could | Templates, packs, prototypes and decks reach parity through existing managers [C23, C24, C25, C36, C39] | AC-046 | US-35, US-39 |
| FR-038 | Could | Supported hosts get exports with the same gates; host-dependent [C31, C13, C17] | AC-047 | US-41 |
| FR-039 | Could | Controlled experiments qualify outcomes; research-only [C01, C04, C32] | AC-048 | US-42 |
| FR-040 | Must | Each release ships additive increments with manifest, docs, identity, upgrade and notice checks [C02, C37, C38, C40] | AC-049 | US-43 |
| FR-041 | Could | Selected `.aria/` records import by dry run first | AC-050 | US-40 |

Delivered earlier and not repeated: C05, C06, C08 (accept and reconcile), C21 accounting and
the C28 `tasks` provenance component (EV-3).

### AI Product Contract

Placed here because the template has no AI section; applies to FR-029, FR-036 and FR-039.

| Field | Contract |
| --- | --- |
| Primary AI job | Blind judging of paired skill outputs (FR-029); rubric scoring of deliverables, with a model council when required (FR-036); matched experiment runs (FR-039) |
| Grounding | Approved task sets, rubrics, raw outputs and evidence files; no model-prior facts |
| Tool boundaries | Read-only: a judge or council cannot admit a skill, mark a stage done, edit a deliverable or run suites |
| Response contract | Structured JSON per pair or criterion: score, verdict and cited evidence path |
| Fallback | An unavailable model, judge or evidence yields `unavailable` or a failed criterion, never a silent substitute or an averaged pass |
| Human review | Every skill admission, every blocking reflection finding and every final acceptance |
| Quality threshold | FR-029 gate per AC-038 (EV-1 C20 initial values); judge-to-human agreement threshold and calibration set TBD (Q8) |

### Acceptance Criteria

- AC-001: For each read-only command on the technical design's golden list, stdout, stderr and exit code after the split equal the 68c23364 baseline byte for byte in the same throwaway workspace, masking only fields the design declares volatile.
- AC-002: `.frontier/runtime/frontier-cli.ps1` keeps its path and has <= 500 lines; every new module has <= 500 lines; `frontier.ps1 <command>` invocations are unchanged.
- AC-003: The function names defined across entry point and modules equal the baseline set, each defined once; any removal has a recorded decision.
- AC-004: New modules are listed in the install manifest, extension bundling, pack manifest and pre-commit validator lists; strict install-manifest verification exits 0.
- AC-005: The code map is one ASCII Markdown page of <= 150 lines, one link away from `README.md` or `docs/README.md`; every relative link resolves.
- AC-006: Every top-level folder and runtime entry point (launcher, CLI modules, runner, MCP server, extension) has a one-line purpose and its path.
- AC-007: Every command printed by `frontier help` maps to its implementing file; a check comparing the two lists exits 0.
- AC-008: Each split file keeps its entry path; entry and modules have <= 500 lines or a recorded exception; function-set parity as in AC-003.
- AC-009: Read-only outputs stay identical as in AC-001; for the MCP server, tool names, descriptions and input schemas are byte-identical.
- AC-010: The report prints its counting rule, the count and list of files over 500 lines and the delta to a committed baseline; it exits 0 and never blocks a loop (C26 advisory).
- AC-011: By default the `frontier-sidebar` container shows Mission Control, Templates and Skills, and not Work or Status (Q2 decides whether a way back exists); the command count stays <= 52.
- AC-012: With a task bound to a plan, the view shows task id and title, each stage with status and acceptance, plan status, loop status and exactly one next action, equal to `frontier task show` (JSON) and `frontier loop status` for the same workspace.
- AC-013: Each EV-9 fact (overview, open issues, pending clarification or plan approval, version, mode, workspace, GitHub MCP, ADO MCP, LLM adapter, Azure skills) is reachable within one click from Mission Control, or its removal is a recorded user decision.
- AC-014: Fixtures for no task, pending data, a failing source and a plan edited after acceptance render the empty, loading, error and stale states with one action each and a screenshot each; the stale action names reconcile.
- AC-015: Opening, refreshing and hiding the view leave task records, loop state and settings byte-identical and send no chat message and run no check.
- AC-016: While hidden or disposed, the view performs no data reads or refreshes over a 60 s observation (debug log or test spy); watched paths stay inside the resolved state folder.
- AC-017: Links open only files inside the workspace or resolved state; `..` paths and symlink targets are refused with a visible message.
- AC-018: Each feature shows exactly one C09 state equal to its feature record; the section starts collapsed and adds no view or tab.
- AC-019: Other tasks equal the open tasks of `frontier task list`; loadout total and budget equal the latest recommend-skills receipt; both sections start collapsed.
- AC-020: The action runs only after a click and confirmation and passes the current revision; on a mismatch it shows the stale-revision error and changes nothing.
- AC-021: A user-approved decision record lists all 52 commands and 13 settings with keep, merge, hide or remove and a reason; `package.json` matches it.
- AC-022: On the branch, the P0 inventory verifies against e11ce155 (`--verify` exits 0); the register lists C01-C41 once each with layer, disposition, phase, status and evidence link, and lists the C41 blindspots.
- AC-023: A reviewed decision record fixes schema versions, compatibility and import policy for task, feature, lifecycle, skill and evaluation records, plus a per-host capability baseline.
- AC-024: Each upstream file proposed for verbatim reuse has an ownership, notice and permission record; files under an UNLICENSED declaration stay blocked until cleared, or a no-verbatim-reuse decision is recorded.
- AC-025: The default `-MaxTokens` equals the Q1 decision; with it, karpathy-guidelines is not deferred as `exceeds-budget` for the reference prompts; `docs/FEATURES.md` and the script synopsis state the same number.
- AC-026: CI runs `tests/task-records-behavior.ps1`, `tests/skill-accounting-behavior.ps1`, `tests/meta-harness-inventory-behavior.js` and the adoption tests; a CI log on the branch shows each executed with its result.
- AC-027: The test asserts that show, list and where build, and that a mutating action, an unknown key, a bad id and a request starting with `-`, U+2013 or whitespace throw.
- AC-028: A flag without a value, a repeated flag and an ambiguous flag exit 2 with the JSON usage error under `-Json`; a linked record yields `record-invalid` in show, mutations, list and provenance; human `list` output contains no control characters from record errors.
- AC-029: With more records than the cap, at most the cap is parsed and the overflow count is reported.
- AC-030: Editing a check without an approved amendment is rejected and amendments keep history; test-class checks never run in a loop iteration or review; provenance reports feature receipts as verified, not-exercised, failed or unavailable.
- AC-031: Circular retries, a suspect baseline, repeated rules, the attempt cap and 3 consecutive failed command receipts each enter pending-human state; only a supported user decision resumes; cancelled or unknown outcomes are not failures; post-cap retries are rejected.
- AC-032: Recovery receipts carry output fingerprint, tool outcome, file digests and baseline identity; an empty changed-path list alone never proves baseline equality.
- AC-033: A worker's scope is one approved feature; parent, task and session IDs and the actual model or `unknown` are recorded; pre-existing dirty files are byte-identical afterwards; no commit is made without authority.
- AC-034: Delegates draw from one budget; an extension records scope and expiry; an exhausted budget pauses for a human.
- AC-035: Promoting an unselected or stale candidate fails; shared Git configuration is unchanged; nothing is pushed or merged automatically.
- AC-036: Unsafe or malformed candidates are rejected; changing admitted content invalidates admission; existing skills are never silently removed; admission receipts appear in provenance.
- AC-037: The report separates instructions, skills, agents and MCP declarations and lists duplicates and growth; unknown host visibility shows `partial`, never zero.
- AC-038: Pairs use identical generator settings over >= 5 approved tasks; the configurable gate starts at >= 10 pp lift, < 20% overhead, micro wins or ties >= 3/5 and worst loss <= 1; generator, judge, model and task hashes are kept.
- AC-039: An explicit preference overrides an inferred one; inspect, reset and disable work; no hidden expertise label is stored.
- AC-040: A generated skill stays staged until a reviewed promotion; duplicates merge with history.
- AC-041: Observation is off by default; unique calls count once; an absent model or cost is `unknown`; disabling releases watchers and restores only owned settings; retention is bounded.
- AC-042: Invalid stages, cycles, conflicts and unauthorized overlays are rejected; the selected lifecycle version is digest-bound; rework beyond its cap pauses.
- AC-043: Each preset routes to existing role agents with their tool and write boundaries; specialists stay discoverable.
- AC-044: Concept, symbol and impact views cite current source; curated overlays survive a refresh.
- AC-045: Missing required evidence blocks qualification instead of being averaged away; council records show actual invocations; tests stay separate.
- AC-046: Existing deliverables are never overwritten; structure, origin and license provenance validate; prototypes render all promised screens, with browser and axe evidence collected under consent.
- AC-047: Each supported host has versioned protocol fixtures and a consented live smoke check; unsupported events are omitted with diagnostics; no ask-to-allow downgrade.
- AC-048: Manifests record task, model, effort and permissions; repeated runs report variance and failures; ranking is quality first; no imported score becomes Frontier evidence.
- AC-049: The install manifest is regenerated from the release snapshot and verifies; upgrade, disable and uninstall checks pass under user-consented release checks; package, command, state and documentation identities agree.
- AC-050: Import runs as a dry run first with backups and a conflict report; imported records are labelled history, never fresh receipts.

<!-- hve-section: nonfunctional -->
## Non-Functional Requirements

| ID | Requirement | Measure | AC |
| --- | --- | --- | --- |
| NFR-001 | Gates preserved (EV-1 constraints 2-6) | 0 changes bypass the quality loop, independent review, test consent, protected state or approval hashes | AC-051: each story's review records 0 such findings |
| NFR-002 | Split stories move code only | Moved functions keep identical bodies (whitespace-normalized); only wiring lines differ | AC-052: the function-body diff of each split is empty outside declared wiring |
| NFR-003 | Module size | New or changed modules have <= 500 lines; exceptions are recorded | AC-053: the size report shows no new file over 500 lines |
| NFR-004 | ASCII and naming | ASCII only; Frontier names; no ARIA or HVE aliases in shipped code | AC-054: ASCII and alias scans of changed files exit 0 |
| NFR-005 | Safe rendering (OWASP A03) | All text escaped; any webview uses a nonce-based CSP; no symlink target reads; control characters replaced in human output | AC-055: fixtures with HTML, `..` paths and ESC sequences render as inert text |
| NFR-006 | Privacy | Observation is opt-in, stores no prompt or response text and has bounded retention | AC-056: a default install writes no observation files |
| NFR-007 | Accessibility, WCAG 2.1 AA | Keyboard reachable, labelled items, theme colors only | AC-057: a keyboard-only walkthrough passes; axe-core reports 0 serious or critical issues if a webview is used |
| NFR-008 | View responsiveness (proposed) | Loading state <= 200 ms after the view is shown; content <= 2 s p95 on this repository with <= 500 task records | AC-058: timings from the output channel over 20 opens |
| NFR-009 | CLI startup (proposed) | Split CLI median <= baseline + 10% for `frontier version` and `frontier help`, 10 runs each | AC-059: a recorded Measure-Command comparison |
| NFR-010 | Compatibility | Installed paths stable; old sessions and task records readable; no automatic `.aria/` migration | AC-060: an old-workspace fixture loads without conversion |
| NFR-011 | Honest data | Unknown or unavailable values are shown as such, never fabricated (EV-1 constraint 7) | AC-061: fixtures with missing task or loop data show `unknown` or `unavailable` |
| NFR-012 | Test boundary | Suites run only after loop completion with consent, or in CI | AC-062: loop receipts show no suite run inside iterations or reviews |

<!-- hve-section: dependencies -->
## Dependencies and Constraints

Confirmed facts:

| ID | Fact | Source |
| --- | --- | --- |
| D-1 | Sprint 1 builds on `feat/frontier-simplify-sprint1` in `.worktrees/fs-sprint1`, stacked on 68c23364 (`feat/meta-harness-p1-p3`); `master` holds uncommitted 9.9.0 release edits that stay untouched | ask `plan.md`; `git log`, 2026-11-28 |
| D-2 | Toolchain: PowerShell 7.4+, Node v24.21.0, Git 2.44+; no new packages | ask `plan.md` |
| D-3 | Order: P1 -> P2 -> P6; P1 -> P3 -> P5; P4 feature and skill pages after P2 and P3; P2+P3+P4+P5 -> P7; P8 incremental | EV-2 |
| D-4 | The 8 mandatory constraints of EV-1 apply to every story | EV-1 |
| D-5 | Covered edits need a quality loop with independent review; suites run only after loop completion with consent; no file over 500 lines; ASCII only; Compound Capture before Done | `AGENTS.md` |
| D-6 | Sprint 1 scope is fixed by the ask plan: F1 (US-01), F2 (US-02), F3 (US-03) | ask `plan.md` |
| D-7 | Extend existing owners: workspace state, loop engineering, CLI, runner, guided interaction, Work and Status providers, skill ranking, plugins, templates, provenance, repository context, scrub, scoring | EV-1 "Current Frontier Owners" |
| D-8 | This clone has no active Git hooks; pre-commit gates are run by hand before each commit | repository memory, 2026-11-27 |
| D-9 | Upstream `extension/package.json` and `plugins/harness-assist/plugin.json` declare `UNLICENSED` | EV-1, P0 first slice |

Assumptions (to confirm):

- A-1: "Mission Control" is a view in the Frontier extension (`vscode-extension/`), not in the Frontier-HVE extension (Q3).
- A-2: Work and Status merge into Mission Control; Templates and Skills stay as they are.
- A-3: Installed paths stay stable.
- A-4: Capacity is about 8-10 points per sprint (S=1, M=2, L=4) for one orchestrator with sub-agents; re-estimate after Sprint 1 (Q10).
- A-5: EV-12 used a counting rule that FR-004 will pin; the baseline may shift slightly.

Owners:

| Role | Owns |
| --- | --- |
| User | Approvals, decisions Q1-Q10 and Q12, sprint selection, release authority |
| Product Manager | This PRD and the backlog |
| Solution Architect | Module boundaries, golden list, view technology and code-map form (`technical-design.md`, Q11) |
| Engineer sub-agents | One story or feature each |
| Independent reviewer | Loop verdicts (0 HIGH/MEDIUM to complete) |
| DevOps and release engineer | CI registration and release checks, with user approval |

<!-- hve-section: risks -->
## Risks and Open Questions

| ID | Risk | Impact | Mitigation | Owner |
| --- | --- | --- | --- | --- |
| R1 | A split changes mutating paths that the read-only golden list does not cover | Silent regression | Move-only splits (NFR-002), function parity (AC-003), suites in CI (FR-017) and with consent | Engineer |
| R2 | Loading many modules slows CLI startup | Slower commands | NFR-009 budget; the design picks the loading approach | Solution Architect |
| R3 | Removing Work and Status breaks habits, keybindings or `when` clauses | Lost information | AC-013 reachability; Q2; rollback restores the view contributions | Engineer |
| R4 | Pressure to rebuild all 8 upstream tabs | Complexity returns | Non-goal; each new section needs a named user need | Product Manager |
| R5 | UNLICENSED upstream files get copied | Redistribution exposure | FR-015 before any copy; reimplement concepts | User |
| R6 | Host limits (P6) or model access and spend (P7) block stories | Stories cannot finish | Marked host-dependent or research-only; report `unavailable` | User |
| R7 | Stacked branches and the uncommitted master release conflict | Merge rework | Integrate P0 early (US-09); Q12 | Release engineer |
| R8 | Authored suites are never run | Hidden defects | FR-017 CI; consent prompt after each loop | DevOps |
| R9 | The code map goes stale after later splits | Newcomers misled | AC-007 check; every split story updates the map | Engineer |

| ID | Open question | Owner | Needed by |
| --- | --- | --- | --- |
| Q1 | Default skill budget under full-body accounting: 8,000, 32,000 or another value? | User | Before US-04 (Sprint 2) |
| Q2 | Remove Work and Status outright, or keep a way back for one release? | User | Sprint 1 design gate (US-02) |
| Q3 | Confirm the target: the Frontier extension (`vscode-extension/`, assumed), not the installed Frontier-HVE extension (publisher `pwc`, 0.28.7, matching the upstream extension's declared version)? | User | Sprint 1 design gate (US-02) |
| Q4 | Which commands and settings may be removed or hidden? No usage data exists | User with Product Manager | Before US-14 (Sprint 3) |
| Q5 | Which CI system and OS matrix run the new suites? | User with DevOps | Before US-05 (Sprint 2) |
| Q6 | Will any upstream code be redistributed verbatim? | User | Before US-18 or any copy |
| Q7 | Which hosts are in P6 scope: Copilot CLI, Claude, Cursor, Codex, cloud? | User | Before US-41 |
| Q8 | Telemetry and evaluation scope: opt-in data, model access, spend, judge thresholds | User with evaluation specialist | Before US-30, US-33, US-37, US-42 |
| Q9 | The product-manager role requires a Model Council for non-trivial PRDs; none was convened. Convene before approval? | User with Product Manager | Before PRD approval |
| Q10 | Sprint length and capacity | User | Backlog gate |
| Q11 | Is the code map generated or hand-written, and where does it live? | Solution Architect | Sprint 1 design (US-03) |
| Q12 | Merge order of `feat/meta-harness-p1-p3`, the sprint branch and the 9.9.0 release on master | User with release engineer | Before US-09 and the first merge |

<!-- hve-section: acceptance -->
## Acceptance and Approval

Mapping: the Functional Requirements table maps each FR to its ACs and stories; NFR criteria
AC-051 to AC-062 apply to every story that touches them.

Concept coverage: C01 FR-013, FR-039; C02 FR-040; C03 FR-034; C04 FR-039; C07 FR-033;
C09 FR-021; C10 FR-024; C11 FR-022, FR-023; C12 FR-022; C13 FR-022, FR-038; C14 FR-025;
C15 FR-024; C16 FR-035; C17 FR-028, FR-038; C18 FR-030; C19 FR-027; C20 FR-029; C22 FR-028;
C23, C24, C25, C36, C39 FR-037; C26 FR-004; C27 FR-026; C29 FR-032; C30 FR-005 to FR-012;
C31 FR-038; C32 FR-039; C33 FR-036; C34 FR-031; C35 FR-033; C37 FR-040; C38 FR-001, FR-003,
FR-040; C40 FR-032, FR-040; C41 FR-013, FR-039. Delivered (EV-3) and extended: C05, C06;
C08 by FR-011; C21 by FR-010 and FR-016; C28 by FR-021, FR-024 and FR-027.

| Evidence to collect | For |
| --- | --- |
| Loop receipts and an independent verdict with 0 HIGH/MEDIUM | Every covered story |
| Golden-output and function-set diffs; startup timings | AC-001, AC-003, AC-009, AC-052, AC-059 |
| Strict install-manifest verification output | AC-004, AC-049 |
| Screenshots of the 4 states; keyboard walkthrough; axe report if a webview is used | AC-014, AC-057 |
| State hashes before and after view use; hidden-view read observation | AC-015, AC-016 |
| Size report and code-map coverage check | AC-007, AC-010, AC-053 |
| CI logs | AC-026, AC-027 |
| User decision records | Q1-Q12; FR-012, FR-014, FR-015, FR-016 |

Approval status (actual, 2026-11-28):

- PRD: draft; not reviewed; not approved; Model Council not convened (Q9).
- Backlog: a proposed order awaiting the user's ordering and Sprint 1 confirmation at the backlog gate.
- Technical design: in progress; not reviewed.
- Tests: none run for this PRD; no CI run; Sprint 1 not started.