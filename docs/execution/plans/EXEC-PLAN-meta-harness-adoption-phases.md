# Meta Harness Adoption Plan - Phases P0-P8

## Purpose / Big Picture

Companion to [EXEC-PLAN-meta-harness-adoption.md](EXEC-PLAN-meta-harness-adoption.md), split to
keep each plan file under 500 lines. Concept IDs (C01-C41) and constraints
live in the main plan; the rules in its "Phased Build Backlog"
introduction apply to every phase below.

## Progress

- 2026-11-30: The P0 upstream inventory (`scripts/meta-harness-inventory.js`,
  `tests/harness/meta-harness-inventory-behavior.js` and
  `docs/execution/plans/meta-harness-inventory.json`) is part of the 9.9.0
  release change set on branch `chore/release-9.9.0`.
- 2026-11-30: The P1-P3 foundation increment (P1 and the C21 part of P3) was built on
  branch `feat/meta-harness-p1-p3` (commit `68c23364`) and merged to master through
  PR #465 (squash commit `f9da12f5`); details:
  [EXEC-PLAN-meta-harness-p1-p3.md](EXEC-PLAN-meta-harness-p1-p3.md).
- 2026-11-30: PR #465 also merged sprint 1 of the Frontier simplification (Mission
  Control webview with Overview, Workflow, Telemetry, Visuals, Skills & packs and
  Setup pages; the CLI split into modules); details:
  [EXEC-PLAN-frontier-simplify-sprint1.md](EXEC-PLAN-frontier-simplify-sprint1.md).
  This overlaps P4 (Mission Control), but P4-P8 have not been started as phases.

## Decision Log

- 2026-11-30: P0 detail and the Current Frontier Owners table moved here from the
  main plan to keep both plans under the 8,000-token docs budget.

## Plan of Work

### P0 - Provenance And Contract Baseline

Owner: Engineer with Architect/Reviewer input. Depends on: implementation approval.

**First slice (2026-11-27):** [Pinned asset inventory](meta-harness-inventory.json)
and [offline generator/verifier](../../../scripts/meta-harness-inventory.js). Each
row is `[path, Git blob ID, file mode, category]`. Look up the category to find
the proposed owner/destination, disposition, concept IDs (C01-C41) and optional
`note`; `null` destinations are deliberate exclusions. Every category lists at
least one concept and together they cover exactly C01-C41; regression cases
assert both. The mixed `checks` and `reference` categories list the concepts
identified in their files; map each file to its subject concept before reuse.
The notice index points to tracked license/notice files by containing directory.
`licenseDeclarations` lists the top-level `license` field of every tracked
`package.json`, `plugin.json` and `hve-plugin.json` (read with `git cat-file`,
never executed); at e11ce155 it surfaces the `UNLICENSED` declarations in
`extension/package.json` and `plugins/harness-assist/plugin.json`. Both are
indexes for human review, not a license determination. No asset is approved for
verbatim redistribution by this inventory.

With Node and Git 2.44 or later available, verify from the Frontier root using a
local clone that contains the exact upstream commit. Git runs with
`--no-lazy-fetch` (added in Git 2.44; older Git fails with an unknown-option
error) and a timeout, so a partial clone fails instead of fetching; nothing
upstream executes:

```powershell
node scripts/meta-harness-inventory.js --verify C:\path\to\meta_harness
```

`--create` generates a missing inventory and refuses to overwrite an existing one;
after a rule change, delete the generated inventory, run `--create`, then
`--verify`. Without an upstream clone, the regression cases still compare the
committed inventory's categories with the current rules, so a rule change without
regeneration fails in CI. Failures print one ASCII `[FAIL]` line and exit 1; drift names the
first differing line and column. Verification is independent of the upstream
working tree and checked-out branch.

For plugin and Mission Control slices, inspect `plugin-schema`, `plugin-manager`,
`plugin-rendering`, `plugin-example`, `plugin-workflows`, `plugin-checks`
(including the `tests/test_extension.py` build and rendering suite),
`pack-guides`, `mission-control`, `mission-control-checks` and
`mission-control-docs`, or filter categories by concept (C23, C30, C36). The
`packaging` note names the mixed ownership of `extension/extension.js` and
`extension/build.py`, including its research-telemetry switch (C29/C40). Research
tooling is separated: `benchmark-research` (C04, C29, C32, C40) holds the
benchmark, blind-scoring, collection, comparison, trajectory, benchmark-run OTel
pruning and research-metrics tools; `benchmark-agents` (C04, Research) holds the minimal,
single and research-* benchmark agent definitions; `skill-evaluation` (C20/C34,
Research) holds paired-evaluation code and task data; `skill-admission` (C19/C20,
Extend) holds scan, triage and onboarding; `skill-registry` (Compare) holds
`skills/registry.json`, whose upstream lift, overhead and run IDs are research
results, never Frontier admission or ranking evidence. Directories that mix
research and production assets (`tools/skills/`, `tools/observe/`, `hooks/` and
the agent folders) use explicit file lists, so a new file there after a re-pin is
unmapped and fails closed; single-purpose directories use prefixes.
[Regression cases](../../../tests/harness/meta-harness-inventory-behavior.js)
build throwaway fixture repositories without network access; like other suites
they run only after loop completion with user consent. This does not install
plugins or add Mission Control views. Remaining P0 work includes schema/host
compatibility decisions and file-level reuse clearance.

- Produce a pinned manifest of every upstream source/config/skill/template asset:
   path, hash, license/permission, conceptual owner, disposition and destination.
   This plan inventories concepts, not every file's redistribution eligibility.
- Recheck local dirty release state and current host capabilities before coding.
- Capture current workflow/state/host schemas and a parity-gap register for C01-C41.
- Record alternatives: wholesale merge, Python sidecar, selective native adoption.
   Recommendation is selective adoption; a formal architecture decision needs its
   own approved ADR/council, not a claim that this plan is an approved ADR.
- Resolve exact lifecycle/skill/evaluation contract versioning and import policy.
- Exit: every asset assigned; licensing blockers isolated; no required gate is
   weakened; baseline install and state compatibility criteria agreed.
- Rollback: documentation/fixtures only; no state conversion yet.

### P1 - Durable Task And Evidence Foundation

Owner: Runtime Engineer. Depends on: P0.

- Link task IDs to existing issues, sessions, approved plans and loop references.
- Add project/task stage journal and multi-session provenance without rewriting
   existing issue or session records.
- Add revision-bound milestone acceptance and plan-change reconciliation.
- Provide read-only status/export first; mutating commands use the state lease,
   explicit task binding and stale-decision checks.
- Exit: reopening/restarting works; multi-root/cross-workspace inputs rejected;
   old sessions still load; concurrent/stale decisions cannot affect another task.
- Rollback: disable new commands; preserve additive records and original state.

### P2 - Feature Contracts And Enforced Recovery

Owner: Runtime Engineer plus independent security/boundary Reviewer. Depends on: P1.

- Add immutable feature check definitions with approved amendment history and
   classification of non-test versus separately consented test commands.
- Run scoped fresh workers through the existing runner and role contracts.
- Enrich recovery advice with real receipt/output fingerprints, tracked tool
   outcomes, file digests and baseline identity; do not infer baseline equality
   merely from an empty changed-path list.
- Enforce pending-human state for circular retries, suspect baseline, repeated
   rules and attempt cap; add command-error pause and shared budget continuation.
- Bind optional worktree choices/checkpoints to approved feature/source digests.
- Exit: altered checks, stale receipts, bypass attempts and post-cap retries
   rejected; failed/unknown/cancelled signals distinguished; no suite launched in
   a loop/review; pre-existing dirty files and Git configuration preserved.
- Rollback: disable feature presets, retain current loop engine; archive feature
   receipts and pauses, never relabel failed evidence as passed.

### P3 - Measured Skills, Context And Learning

Owner: Engineer and evaluation specialist. Depends on: P1; can run alongside P2.

- Add candidate/provisional/admitted/rejected states and digest-bound evidence.
- Reuse scan/scoring assets; allow supported script languages only with explicit
   trust/toolchain rules, rather than adopting upstream's Python-only exception.
- Budget real rendered skill payloads, metadata and full reads; report estimates
   with estimator/version. Do not advertise a hard cap the host cannot enforce.
- Extend discovery closure to visible user/workspace/plugin skills and MCP tools;
   missing host visibility yields a partial report, not zero overhead.
- Add editable preference provenance, concise worker briefs and skill-use records.
- Evaluate candidate additions using approved with/without tasks and independent
   blind judging. Initial thresholds from C20 are configurable hypotheses, not
   universal proof; strict imported-skill significance requires sufficient trials.
- Exit: over-budget loads and changed admitted content handled correctly; no
   auto-promotion; explicit preference wins; generator/judge/model/task hashes and
   actual overhead retained; registry round-trips preserve existing skills.
- Rollback: revert selection to current ranking; keep evidence in staging and
   stop exposing new skills without deleting user-owned assets.

### P4 - Optional Observation And Mission Control

Owner: Extension Engineer with privacy/accessibility review. Depends on: P1;
skill/feature pages additionally depend on P2/P3.

- Normalize native events first; add a separate opt-in Copilot transcript/OTel
   adapter with tolerant external parsing and strict authoritative state parsing.
- Use stable IDs where available; time-window inference is labeled inferred,
   never promoted to exact agent/model/cost attribution.
- Build Live, Plan, Progress, Files, Other tasks, Telemetry, Skills/Packs and
   Settings over one task projection; reuse Work/Status owners and navigation.
- Add pending-human/error/budget indicators, plan edit/reopen/new-task actions,
   evidence links and optional model analysis with separate invocation consent.
- Harden file access, webview escaping/CSP, link containment, partial JSONL reads,
   log rotation, watchers, size limits and retention. Do not read symlink targets.
- Never auto-send a starter message or run a check from a read-only view.
- Exit: available/unknown/skipped data visibly distinct; duplicate spans counted
   once; disabled/hidden observer releases resources; stale acceptance rejected.
   Validate primary views on desktop/narrow layouts, axe and one main interaction;
   no blank/error states or unbounded raw chat persistence.
- Rollback: turn observation/views off, restore only owned telemetry settings;
   original Work/Status views and native usage journals remain functional.

### P5 - Lifecycle, Solution Map And Deliverable Parity

Owner: Engineer with UX/Architect/Research specialists. Depends on: P1/P3;
feature-loop lifecycle stages depend on P2.

- Add data-only lifecycle catalog, plugin overlays, scoped stage visits and
   bounded rework edges through existing workflow/stage gates.
- Add four high-level presets; preserve specialist tool/write boundaries and
   mandatory handoff approvals regardless of optional user pause preferences.
- Map upstream templates and example packs through current validation/managers.
- Extend repository concepts/explorer without replacing the parser or requiring
   Graphify. Carry curated concept/source/dependency/test/decision relationships.
- Extend prototype, document/deck/infographic guidance only where current skills
   lack behavior; preserve requested format, theme and no-publication defaults.
- Add expected-vs-actual output reflection with selected rubrics, required
   evidence, bounded revisions and real independent council when applicable.
- Exit: bad overlays/cycles/rework caps rejected; specialist handoffs stay gated;
   templates are non-overwriting; prototypes render all flows; missing required
   evidence blocks output qualification rather than being averaged away.
- Rollback: disable new presets/overlays; keep existing roles, templates and graph.

### P6 - Cross-Host Capability Parity

Owner: Integration Engineer with security review. Depends on: P2/P3/P5.

- Extend current Copilot CLI/Claude/Cursor exports; evaluate Codex and cloud
   support explicitly. Do not promise compatibility based only on file generation.
- Define normalized tool/event/decision payloads, including raw patches, absent
   IDs, question answers and cancellation; use structured parsing.
- Batch eligible hook checks in-process with deterministic priority and a single
   policy decision. Measure overhead; do not cache authorization decisions.
- Avoid duplicate global skills/agents and preserve user configuration on update.
- Treat absent interactive/context/stop hooks as capability gaps. Cloud tasks
   use scoped preauthorization or pause; never run without required human gates.
- Exit: versioned protocol fixtures and approved live smoke cases for each host;
   unsupported events omitted with diagnostics; no silent ask-to-allow downgrade.
- Rollback: disable new adapters; restore only exporter-owned entries; current
   supported hosts continue unchanged.

### P7 - Research And Outcome Qualification

Owner: Evaluation specialist plus independent reviewers. Depends on: P2/P3/P4/P5.

- Add matched minimal/single/feature/lifecycle/selected-option experiments with
   repeated runs, blind human scoring, independent rubric judging and collection
   manifests. Do not copy upstream's result numbers into Frontier scorecards.
- Measure quality, reported cost units, tokens, latency and cache-read ratio;
   unknown measurements remain null. Never sum cumulative context as window size.
- Perform graph on/off, fresh-worker, skill-loadout and observer-overhead ablations;
   publish variance, failed runs, limitations and opt-in cost/retention policy.
- Rank only quality-qualified results; then cost, tokens, latency and cache where
   comparable. Mixed/missing currency or AI units cannot be treated as equal cost.
- Calibrate reflection/council against blind human decisions and wiring/browser
   evidence. Track mock-only and permission/isolation gaps explicitly.
- Exit: reproducible manifests and raw receipts; no speedup/saving claim without
   matched evidence; unavailable models/toolchains/telemetry reported honestly.
- Rollback: stop experiments, archive opt-in research data under retention policy;
   production quality gates do not depend on research telemetry.

### P8 - Packaging, Migration And Documentation

Owner: Release Engineer. Depends on: qualified preceding slices, not a big-bang merge.

- Ship additive feature-flagged increments; update CLI/MCP/extension docs and
   install manifest from the actual release snapshot following current procedures.
- Verify upgrade/disable/uninstall behavior, package containment, schema migration
   and old-workspace support. No automatic repository initialization or hook install.
- Offer explicit dry-run import of selected `.aria/` asks/plans/packs with backups,
   conflict report and reversible destination mappings; old evidence stays imported
   history, never a fresh Frontier completion receipt.
- Resolve copied-file notices before distribution; exclude foreign VSIX, vendor
   bundles, raw telemetry, `.aria/` runtime duplication and benchmark output assets.
- Resolve Compound Capture and publish capability/host limits and rollback guide.
- Exit: clean packaged build from approved source, verified install/upgrade and
   user-consented release checks; no unpublished feature counted as installed.
- Rollback: disable new flags/use prior compatible package; preserve higher-version
   state and backups, refuse destructive downgrade conversion.

### Dependency And Capacity View

```text
P0 -> P1 -> P2 ---------------------> P6
             -> P3 -> P5 ---------------> P6
             -> P4 (feature/skill pages after P2/P3)
                     P2 + P3 + P4 + P5 -> P7
Qualified slices + P6/P7 evidence -> P8 incremental release
```

Planning estimate, not a commitment: approximately 10-16 calendar weeks for two
implementation engineers plus part-time UX, evaluation, security and release
review capacity. Re-estimate after P0; new host support, licensing and live
evaluation access can dominate. Suggested first increment is P0/P1 plus the P3
full-read accounting correction; the dashboard is a later consumer, not the
foundation. No calendar dates or remote issues have been assigned.

### Explicit Non-Imports

- A second Python runtime/extension, wholesale directory renaming, ARIA aliases,
   foreign packaged VSIX, generated asset trees and upstream runtime state.
- Awareness-only protected-state enforcement, automatic guard waivers, cloud
   execution with omitted consent, or unchecked UI-based completion.
- Automatic commits/pushes/PRs, a fixed corporate package registry remedy, and
   destructive import/skill replacement routines.
- Hardcoded research model pins, unverified model identities, imported benchmark
   success rates and unsupported claims about cost, cache or compaction.
- Mandatory Graphify/Cordis/Headroom/HydraFusion/DSPy/GEPA/NVIDIA dependencies.
   Record design references and optional experiments; Frontier's existing opt-in
   capabilities keep their current policy. OS sandboxing needs separate design.
- Silent user expertise classification, forced company presentation styling, and
   declaring open-source dependencies unsuitable without the team's requirements.

## Validation and Acceptance

### Verification And Approval Boundaries

| Gate | Required evidence | Timing/authority |
| --- | --- | --- |
| Comparison/plan | Pinned sources, current local anchors, concept dispositions, link/ASCII checks and scrub | This task; no loop or test suite required |
| Design | Agreed contracts and alternatives; role-specific artifacts; actual council for new ADRs | Separately approved implementation planning |
| Covered changes | Loop receipts, focused non-test validation, current hashes and independent zero-HIGH/MEDIUM review | Before completion; applicable risk minimum retained |
| Regression suites | Scoped unit/integration/host/browser cases for changed contracts | Separate affirmative post-loop consent; declined/unavailable explicitly recorded |
| UI qualification | Primary routes, axe, main interaction and screenshots; malformed/stale/empty states | Browser prerequisites required; suite execution obeys consent boundary |
| Release | Current package/install/upgrade checks, license resolution, state/host matrix and rollback record | Independent CI/release gates and user release authority |

Priority regression scenarios: stale approval and source hashes; check amendment;
tampered/imported evidence; concurrent tasks; repeated commands and missing tool
results; full-skill reads; rejected skill reintroduction; malformed/rotating logs;
unknown cost/model; doubled spans; link traversal; hidden watcher shutdown;
offline/no-Python operation; absent host hooks; unanswered cloud decisions;
duplicate exported assets; upgrade preservation and read-only old-state recovery.

Required success threshold is verified capability parity for each accepted
disposition, not copied file count or a passing narrow mock suite. Research-only
concepts are complete when their reproducible experiment and limitations exist;
excluded mechanisms are complete when the compatible alternative is documented.

- Validation command: `node tests/harness/meta-harness-inventory-behavior.js` (P0 regression
  cases; only after loop completion with user consent)
- Validation command: `pwsh -NoProfile -File scripts/check-harness-compliance.ps1 -BaseRef master`

## Artifacts and Notes

### Current Frontier Owners

These are implementation anchors, not claims that every adoption criterion is met.

| Concern | Existing owner/evidence |
| --- | --- |
| Product inventory and limits | [docs/FEATURES.md](../../FEATURES.md) |
| Runtime/state binding and leases | [.frontier/runtime/workspace-state.ps1](../../../.frontier/runtime/workspace-state.ps1) and [vscode-extension/src/workspaceState.ts](../../../vscode-extension/src/workspaceState.ts) |
| Loop receipts, fingerprints and review packets | [.frontier/runtime/loop-engineering.ps1](../../../.frontier/runtime/loop-engineering.ps1) |
| Recovery advice and lifecycle commands | [.frontier/runtime/frontier-cli.ps1](../../../.frontier/runtime/frontier-cli.ps1) |
| Native execution, usage and delegation | [.frontier/runtime/agentic-runner.ps1](../../../.frontier/runtime/agentic-runner.ps1) |
| Guided interaction | [.frontier/runtime/guided-interaction.ps1](../../../.frontier/runtime/guided-interaction.ps1) and [.github/AGENT-PROTOCOL.md](../../../.github/AGENT-PROTOCOL.md) |
| Work/status presentation | `vscode-extension/src/views/workTreeProvider.ts` and `statusTreeProvider.ts` (replaced in PR #465 by [missionControlProvider.ts](../../../vscode-extension/src/views/missionControlProvider.ts)) |
| Skill ranking/context budgets | [scripts/recommend-skills.ps1](../../../scripts/recommend-skills.ps1) and [scripts/token-counter.ps1](../../../scripts/token-counter.ps1) |
| Skill scoring/evaluation precedent | [scripts/score-skill.ps1](../../../scripts/score-skill.ps1) and [evaluation/skillopt/agentx_scrub/run_skillopt_pilot.py](../../../evaluation/skillopt/agentx_scrub/run_skillopt_pilot.py) |
| Plugins, templates and provenance | [scripts/plugins.ps1](../../../scripts/plugins.ps1), [scripts/templates.ps1](../../../scripts/templates.ps1), [scripts/provenance.ps1](../../../scripts/provenance.ps1) |
| Graph knowledge/retrieval | [.frontier/runtime/repository-context.ps1](../../../.frontier/runtime/repository-context.ps1) and [.frontier/runtime/repository-retrieval.ps1](../../../.frontier/runtime/repository-retrieval.ps1) |
| Bounded parallel delivery | [vscode-extension/src/parallel/parallelDeliveryEngine.ts](../../../vscode-extension/src/parallel/parallelDeliveryEngine.ts) |
| Hygiene/prototype/module signals | [scripts/scrub.ps1](../../../scripts/scrub.ps1) |
| Evaluation and council | [scripts/score-output.ps1](../../../scripts/score-output.ps1), [scripts/model-council.ps1](../../../scripts/model-council.ps1), [evaluation/frontier.eval.yaml](../../../evaluation/frontier.eval.yaml) |
| Release/install identity | [vscode-extension/package.json](../../../vscode-extension/package.json), [plugin.json](../../../plugin.json), [docs/BRAND.md](../../BRAND.md) |
