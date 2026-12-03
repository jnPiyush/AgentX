# Meta Harness Adoption Plan

Date: 2026-11-27
Status: P0 started by user request. The asset inventory is the first implementation slice; later phases are not marked delivered.

## Purpose / Big Picture

### Recommendation

Adopt the complete concept inventory from `meta_harness`, using Frontier's existing
runtime and ownership boundaries. Port missing behavior, reconcile overlaps, and
record incompatible or research-only mechanisms explicitly. Do not merge a second
extension, Python runtime, state authority, or agent library into Frontier.

"All concepts" means every identified subsystem receives a disposition and an
acceptance criterion. It does not mean copying unsupported claims, relaxing
mandatory gates, or enabling every experimental dependency by default.

### Scope And Evidence

- Upstream: <https://github.com/muralim-ai2/meta_harness/tree/main-frontier-hve>.
- Inspected upstream commit: `e11ce15526eca1d17e60c1ad10937ae9659d0dc3`.
- Upstream extension declares `0.28.7`, publisher `pwc`, and license `UNLICENSED`.
- Local extension currently declares `9.9.0`; the worktree includes pre-existing
  release changes. They MUST remain untouched by this planning task.
- Local HEAD: `2b6fedf9a9122300f278bd19089dae05c7df589b`. Findings describe this
   commit plus inspected working-tree content, not a clean tagged release.
- Comparison uses current source and documentation, not live certification.
- The Frontier repository-context command was attempted but rejected this
  uninitialized checkout. No initialization was performed; source inspection is
  the fallback, not a claim of successful graph discovery.
- Upstream was cloned into a separate temporary directory for inspection.
- User permits reuse of their contributed code and concepts. Before distributing
  copied implementation, verify ownership, third-party notices, and permission
  for Apache-2.0 redistribution; contribution alone does not resolve every file.

### Initial Comparison

| Area | Upstream approach | Frontier baseline | Adoption direction |
| --- | --- | --- | --- |
| Execution | Copilot custom agents and Python hooks/tools | Native execution, editor integrations, PowerShell/Node runtime | Preserve Frontier runtime; expose host-specific adapters |
| State | `.aria/`, `.harness/`, JSON/JSONL | Private workspace-isolated state and optional repository support | Resolve through the existing workspace-state owner |
| Quality | Locked feature checks, commits, attempt ledger | Digest-bound quality loop and independent review | Add feature contracts without bypassing loop authority |
| Tests | Checks can run inside the feature loop | Test suites require separate post-loop consent | Split non-test completion from test verification |
| Context | Graphify knowledge graph and delivery graph | Repository graph and workflow orchestration | Keep graphs distinct; reuse existing retrieval |
| Skills | Static scan, provisional admission, paired lift, scoped loading | Skill scoring, evaluation, loadout and context budgets | Reconcile existing controls; add evidence-backed admission gaps |
| Plugins/templates | Expertise packs and configured deliverables | Existing data-only plugins and template manager | Translate schema and metadata; do not duplicate managers |
| Observation | Copilot logs/OTel, trajectories, Mission Control | Native usage journals, status/work views, provenance | Add optional host observation and a unified task timeline |
| Portability | Exported agents and normalized client hook payloads | CLI, Claude, Cursor and provider integration | Close capability gaps using a per-host matrix |
| Research | Baselines, blind scoring, paired evaluation | Evaluation datasets, rubrics and SkillOpt artifacts | Add controlled experiments; never import results as Frontier evidence |

### Mandatory Constraints

1. Frontier naming and factual published extension coordinates MUST remain intact.
2. New code, PRD, TechSpec and unit-test changes MUST use the required quality loop;
   this research/plan artifact is exempt.
3. Test suites MUST NOT execute inside loop iterations or reviews. Any adopted
   locked test check MUST run only in a separately approved verification task.
4. Independent review, structured verdicts, approval hashes and consent gates
   MUST NOT be replaced with self-attestation or a checked UI box.
5. State and artifacts MUST use supported resolvers. No automatic `.aria/`
   migration, repository hooks, scaffolding or shared Git configuration changes.
6. Host-owned editor/terminal tools MUST NOT be described as OS-isolated or
   mechanically controlled by Frontier when they are not.
7. Optional telemetry MUST be opt-in, minimized, redacted and bounded; unsupported
   host data MUST be reported as unavailable rather than fabricated.
8. Existing release edits, user assets, templates and configuration MUST be preserved.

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

- 2026-11-30: P0 detail and the Current Frontier Owners table moved to the phases
  file to keep both plans under the 8,000-token docs budget.

### Remaining Decisions

Before implementation approval, confirm the first increment, intended hosts and
whether any upstream code will be redistributed verbatim. P0 establishes the
asset-level license inventory and detailed contract choices. Telemetry and
evaluation spending need their own explicit scope; neither is implied by the
permission to reuse concepts. This plan is ready for prioritization, not a claim
of approved architecture, executed migration or production readiness.

## Plan of Work

### Delivery Order

1. Establish source provenance, complete capability inventory and compatibility contracts.
2. Add task/feature evidence and bounded recovery to existing runtime owners.
3. Reconcile skill admission, context budgets and learning promotion.
4. Add optional Copilot observation and read-only Mission Control views.
5. Add lifecycle, host-adapter and research parity with explicit capability limits.
6. Qualify incremental releases with independent review, approved tests and rollback evidence.

### Source-Verified Findings

1. **Substantial overlap already exists.** Frontier has private workspace state,
    a native runner, digest-bound loops, review packets, R0-R7 recovery advice,
    plugins, configured templates, provenance, skill budgets, context reports,
    usage journals, repository retrieval and bounded parallel delivery. Reuse
    these owners instead of porting similarly named upstream managers.
2. **Task identity is the strongest structural addition.** Upstream contracts
    connect a project, an ask, multiple chats, lifecycle stages, features, skills,
    decisions and evidence. Frontier's inspected Work/Status views focus on issues,
    pending clarification and configuration; they do not provide that upstream
    multi-chat projection. Native session/issue records remain the starting point.
3. **Recovery needs stronger signals, not another rule list.** Frontier's
    `Get-LoopRecoveryAdvice` compares normalized summaries and preflight hashes.
    Upstream diagnosis records check-output fingerprints, per-file hashes, tool
    failures and command repeats. Frontier's inspected iteration path prints an
    escalation instruction; this is not proof of an enforced execution pause.
4. **Skill accounting is not yet equivalent.** Frontier budgets `loadoutTokens`
    using roughly 25% of full body tokens, with a minimum, while recording
    `fullTokens` separately. That is an estimate for compact summaries, not proof
    that a full skill read stays inside the declared budget. Its deterministic
    scrub SkillOpt pilot is not a general live paired-admission service.
5. **Upstream docs drift from configuration.** Its README says 10 skills/2,000
    tokens; pinned `skills/categories.json` sets 10/32,000. Ways of Working also
    describes 32,000 and permits a human-selected larger loadout. Frontier MUST
    choose and publish one explicit policy, not import contradictory defaults.
6. **Upstream guards are not uniformly strict.** Ways of Working documents
    awareness/advisory mode for loop-state edits and early stopping, with some
    hard guards retained. This conflicts with Frontier's protected-state contract.
    An upstream claim of anti-gaming is not equivalent to active enforcement.
7. **Telemetry has two trust levels.** Upstream `copilot-log.js` skips malformed
    or unknown host data; harness-owned state stays strict. Frontier's native
    journal already records tokens/timing without prompt or response text. Keep
    that privacy boundary when adding optional Copilot observations.
8. **Research results are not transferable proof.** Upstream's published baseline
    uses one task and differing models/effort. Its comparison sorter reports cost
    but sorts quality -> tokens -> latency -> cache. It does not implement the
    advertised quality -> cost -> tokens -> latency -> cache ordering.
9. **Host parity is conditional.** Upstream exports omit unverified hook events,
    document missing context channels, and identify duplicate user-scope discovery.
    Its cloud export says interactive gates are omitted. Frontier MUST instead
    preserve pending decisions or use explicitly scoped preauthorization.

Current Frontier owners (implementation anchors): see Artifacts and Notes in
[EXEC-PLAN-meta-harness-adoption-phases.md](EXEC-PLAN-meta-harness-adoption-phases.md).

### Complete Concept Dispositions

Legend: **Retain** existing owner; **Extend** close a concrete gap; **Adapt** preserve
the intent while changing incompatible behavior; **Research** isolated opt-in
evaluation; **Exclude** no production import. Baseline parity remains source-level
until the listed acceptance checks produce fresh evidence. IDs are backlog keys,
not newly created remote issues. The P0 asset inventory adds two file-level
dispositions: **Compare** diff the upstream files against the existing Frontier
owner before choosing Retain, Extend or Adapt; **Reference** read-only background
with no production import. Every inventory category, Exclude included, lists at
least one concept ID identified in its files. Its disposition describes how those
upstream files are used, while the concept row keeps the Frontier capability
disposition, so the two can differ (tests become fixtures; upstream
skill-evaluation code stays Research and the skill registry is Compare although
C20 is Extend). A category `note` records mixed ownership and exceptions.

| ID | Upstream concept/structure | Disposition and Frontier action | Acceptance criterion | Phase |
| --- | --- | --- | --- | --- |
| C01 | Five engineering layers and five outcome pillars | Adapt: describe prompt/context/harness/loop/graph separately from quality/cost/tokens/latency/cache | Every capability and benchmark identifies its layer and outcome; quality gates precede economic ranking | P0/P7 |
| C02 | Declarative `brand.json`, generated names | Adapt: centralize legitimate display/config metadata, retain Frontier coordinates and unsupported-alias policy | Package, command, state and documentation identities agree; no accidental ARIA/HVE aliases | P0/P8 |
| C03 | Lite, Auto, Collab, Prototype Creator entry points | Extend: offer task-oriented presets over existing role agents rather than duplicate personas | Four entry paths route to existing role boundaries; specialists remain discoverable when requested | P5 |
| C04 | Minimal/single/creator benchmark modes | Research: reproduce baseline modes only in evaluation assets | Same task, model, effort and permissions are recorded; production agents are not weakened for benchmarks | P7 |
| C05 | Durable ask spanning multiple chats | Extend: task ID relates issue, sessions, request, plan, stages and evidence | Reopen across chats/restart preserves identity; chat viewing cannot mark work done | P1 |
| C06 | One project/workspace and topic-shift recommendation | Adapt: keep multi-root/worktree support; scope recommendation is advisory | Unrelated work offers a new task/root; explicit user choice wins; no forced workspace switch | P1 |
| C07 | Built-in/plugin/workspace lifecycle catalog | Extend: versioned data-only lifecycle definitions with origin and precedence | Invalid stages, cycles, conflicts and unauthorized plugins are rejected; selected version is digest-bound | P5 |
| C08 | Plan sync, generated checklist, milestone sign-offs | Extend: use existing approval hashes with revision-bound decisions | Edited semantic plan invalidates approval; stale UI decisions fail; a checklist is not independent review | P1/P4 |
| C09 | Locked feature names/descriptions/checks | Adapt: typed feature contract binds requirement and allowed non-test/test checks | Check edits require explicit amendment; non-test completion and consented test status remain distinct | P2 |
| C10 | Initializer/fresh worker/checkpoint per feature | Adapt: use current runner, scoped workers and user-authorized Git operations | One approved feature scope per worker; dirty user files preserved; no automatic commits without authority | P2 |
| C11 | Attempt ledger and R0-R7 deterministic recovery | Extend: existing advice gains structured failure/tool signals and enforced native pause | Repeat/suspect-baseline/cap cases enter pending-human state; only supported user authority resumes | P2 |
| C12 | Three-command error guard | Adapt: count actual failed execution receipts, not missing observations | Three eligible consecutive failures pause native execution; cancelled/unknown outcomes do not count as failures | P2 |
| C13 | Agent-scoped guards, interventions, session waivers | Adapt: central policy remains authoritative; hygiene advice separate from protected-state denial | No waiver bypasses approval, protected state, review, push or test-consent gates; host limits disclosed | P2/P6 |
| C14 | Time budget and user-approved extension | Extend: reconcile token/process/phase budgets and pending continuation | Budget is shared by delegates; extension scope and expiry recorded; long-running tools remain cancellable | P2 |
| C15 | At most three one-role workers; agent ledger | Adapt: bounded concurrency and concise briefs/returns through existing delegation | Parent/task/session IDs and actual model availability recorded; absent model remains unknown | P2/P3 |
| C16 | Graphify knowledge graph plus interactive solution map | Extend: retain Frontier index; add curated concept overlays and explorer projection | Symbol/concept/impact views cite fresh source; overlays survive refresh; graph is not execution evidence | P5 |
| C17 | Compaction, observation masking, PreCompact hooks | Adapt: scoped retrieval, concise worker returns and host-supported summaries | Capability matrix distinguishes instruction from hard cap/history rewrite; no global traffic interception | P3/P6 |
| C18 | Typed profile/explanation depth/build preference | Adapt: editable task/user preferences with provenance; no hidden expertise labels | Explicit preference overrides inference; inspect/reset/disable supported; no unsupported cost anecdotes | P3 |
| C19 | Skill scan, provisional/admitted/rejected registry | Extend: digest-bound staged admission; approved languages/toolchains, not Python-only policy | Unsafe/malformed candidates rejected; changed content invalidates admission; existing skills not silently removed | P3 |
| C20 | Paired micro/full evaluation and strict imported-skill gate | Extend: independent blind pairs, task regressions and overhead evidence | Same generator settings; at least 5 approved tasks; >=10pp lift and <20% overhead as initial configurable gate; micro wins/ties >=3/5 and worst loss <=1 | P3/P7 |
| C21 | Ranked task-scoped skill loadout/user additions | Extend: budget actual rendered/read text and record source digest | Metadata/body/tool estimates separate; full reads cannot be reported as 25% summaries; extra loads require recorded choice | P3 |
| C22 | Always-on context closure and growth warnings | Extend: workspace/user/plugin instructions, skills, agents and MCP declaration closure | Missing host visibility is partial/unknown; duplicates and growth reported; no model-window assumption | P3 |
| C23 | Expertise-pack install/store/route/revoke/authoring | Retain/Extend: translate upstream data into existing plugin schema; add missing declared capabilities | Version/hash/revocation checked; untrusted packs cannot supply executable policy or silently override core | P5 |
| C24 | Company templates, output locations, provenance | Retain/Extend: use existing template manager and validate upstream contracts | Existing deliverables never overwritten; placeholders/structure/origin validated; custom paths remain contained | P5 |
| C25 | Offline prototype lint and screen screenshots | Extend: dedicated prototype preset with no installs/backend/network by default | All promised screens and primary flows render; browser/axe evidence recorded with consent when suite-based | P5 |
| C26 | 500-line module guard, 5,000-line prototype guard, no-fallback scan | Adapt: existing scrub/review signals; verified correctness blockers remain separate | Size/style/enterprise-fit advice cannot force cleanup; real hidden-error defects block with evidence | P2/P5 |
| C27 | Human-ticked options, worktrees, pushes and PRs | Extend: choices bind candidate/branch/source digest and current authority | Unselected/stale candidates cannot promote; dirty worktrees/shared Git config preserved; no automatic push/merge | P2/P6 |
| C28 | Expected-vs-used provenance and component status | Extend: add task/feature/delegation/admission/event receipts to current report | Distinguish verified/not-exercised/failed/unavailable and declared/observed; no self-reported execution treated as proof | P1/P4 |
| C29 | Copilot OTel/per-call tokens/cost/cache and agent joins | Extend: optional host adapter into existing usage schema | Unique calls counted once; model/cost absent is unknown; cache reads not writes used for ratio; AI units not invented currency | P4 |
| C30 | Mission Control Live/Plan/Progress/Files/asks/telemetry/skills/settings | Extend: one unified projection over current Work/Status and task records | Watch/read paths bounded; hidden views stop active work; observations cannot execute checks or auto-send chat | P4 |
| C31 | Claude/Cursor/Codex/Copilot/cloud hook normalization/export | Extend: supported per-client exports over canonical Frontier declarations | Fixtures and live consented checks establish parity per host; unsupported gates stay pending, never omitted | P6 |
| C32 | Blind scoring, collection, trajectories, context-rot diagnostics | Research: controlled evaluation catalog and reproducible manifests | Repeated matched-condition runs, raw provenance, variance and missing data reported; no imported score becomes local evidence | P7 |
| C33 | Contract -> rubric -> validation -> council -> reflection | Adapt: combine existing output/stage rubrics with bounded revision decisions | Evidence-bound scores; failed required evidence cannot average away; council actually invoked; tests separated | P5/P7 |
| C34 | Dreams, learnings and staged skill graduation | Retain/Extend: Compound Capture and reviewed promotion stay authoritative | Reusable learning references evidence; generated skill cannot self-admit; duplicates merged safely | P3/P8 |
| C35 | Product/backlog/agile/persona stage handoffs | Retain/Extend: existing specialist contracts plus task lifecycle ledger | Parent approval/scope inherited; stage gate and sign-off recorded; missing dependencies cannot appear complete | P5 |
| C36 | Oracle example and organization expertise packs | Adapt: optional example mapping and authoring checklist, not mandatory domain dependency | Example passes plugin/template/lifecycle validation and has clear license/provenance | P5 |
| C37 | Python discovery, bundled renderer and multi-brand VSIX | Adapt/Exclude: keep Frontier tool discovery and packaging; no second extension/required Python runtime | Packaged source hashes and install upgrade checks agree; degraded capabilities visible; missing guards not silently bypassed | P8 |
| C38 | Separate hooks/tools/schemas/templates/research/tests roots | Adapt: logical boundaries inside existing tree, not root-directory churn | Every imported capability has one owner, schema, fixture, documentation and distribution entry | P0/P8 |
| C39 | Decks, web slides, visual uplift and clickable infographics | Adapt: reuse UX/research/document skills and optional converters; evaluate additions selectively | Editable requested format, visual evidence and source data preserved; no forced NorthStar theme or public publication | P5/P7 |
| C40 | Telemetry trim/archive/prune and passive activation limits | Extend: explicit retention, disable and confirmed deletion/archive | No raw chat export by default; configuration restored safely; hidden/disabled observer releases watchers; bounded logs | P4/P8 |
| C41 | Blindspot inventory: mocks, early victory, permission leakage, rot | Adapt: capability/validation-gap register tied to regression cases | Mock-only success cannot qualify wiring; no unsupported sandbox claim; each partial/unbuilt blindspot remains visible | P0/P7 |

### Structural Adoption Map

The following is a **logical target**, not authorization to create or move these
files now. Prefer extending an existing suitable module; extract a module only
when a focused implementation slice demonstrates the need.

| Upstream area | Frontier destination | Migration rule |
| --- | --- | --- |
| `extension/`, `extension/ui/` | `vscode-extension/src/views/`, `commands/`, `runtime/` | Port behavior into typed owners; retain current package ID and one activation path |
| `hooks/` | Existing runtime policy/hooks plus host-specific adapter layer | One normalized event contract; no parallel Python policy engine |
| `tools/loop/` and lifecycle definitions | Existing runner/guided interaction/loop owners; data-only lifecycle resources | Task and feature IDs reference current loops, not independent completion state |
| `tools/skills/`, `skills/registry.json` | Existing skill registries/ranking/scoring; evaluation evidence under `evaluation/` | Admission records bind content and method; stage candidates outside discoverable paths |
| `tools/plugins/`, `schemas/`, example packs | Existing plugin manager, manifests and optional `examples/plugins/` | Translate schema; retain trust/revocation and language policy |
| `tools/templates/`, `templates/` | Existing template manager and `.github/templates/` | Selective templates with origin, never wholesale duplicate libraries |
| `tools/map/`, Graphify | Existing repository parser/retrieval and an optional explorer view | Curated explanations enrich existing graph; no competing index by default |
| `tools/git/` | Existing parallel/candidate and Git/PR commands | Explicit selection/promotion authority and worktree isolation |
| `tools/observe/`, `research/`, evaluation contracts | Existing usage/provenance owners and `evaluation/` datasets/reports | Research separate from product state; snapshots reproducible and opt-in |
| `tools/adapters/` | Existing runtime adapters, CLI pack and Cursor/Claude integrations | Canonical definitions plus host capability matrix and consent-safe export |
| `.aria/`, `.harness/`, root tracker/progress | Resolved Frontier private state; approved portable artifact export | Import is explicit, dry-run first; archive original; never mutate old evidence into new receipts |
| Upstream tests and bundled VSIX | Behavioral fixtures in existing test homes; release pipeline builds Frontier | Reuse compatible cases; no checked-in foreign binaries or generated runtime duplicate |

#### Proposed State Relationships

```text
Resolved workspace identity
   -> project/work-unit records
       -> task ID (optional issue/work-item binding)
            -> original request + approved plan revision
            -> linked sessions + observed host activity
            -> lifecycle stages + human decisions
            -> feature contracts -> current Frontier loop IDs
            -> non-test receipts + independent review
            -> separately consented test-verification records
            -> skills/delegations + provenance references
```

Authoritative records MUST be schema-versioned, path-contained and written through
the current state resolver/lease mechanism. UI indexes and chat links are
projections, not completion authority. A selected task is not a lock: mutation
commands MUST carry task/workspace/plan identity and reject stale bindings.
Concurrency MUST use explicit ownership; a shared `active.json` pointer alone
cannot safely coordinate competing chats. Existing sessions/issues MUST remain
readable without conversion.

#### Proposed Feature States

```text
planned -> implementation-active -> non-test-verified -> independently-reviewed
   -> awaiting-test-consent -> tests-passed | tests-failed | tests-declined | unavailable
   -> awaiting-human-acceptance -> accepted
```

This is a task projection, not replacement loop semantics. Code-loop completion
still follows AGENTS.md; tests follow completion with consent. A declined test
offer leaves an explicit verification gap. New corrective code requires a fresh
fix/review cycle. Checkpoint commits and acceptance MUST remain distinct.

### Phased Build Backlog

All phases below are proposed implementation work. Covered edits require loop
start before mutation and final independent approval before completion. New ADRs
require actual three-model council evidence. Stage-specific artifacts and gates
MUST follow repository role contracts. No issue creation, dependency install,
telemetry activation, export or release is authorized by this planning task.

Phases P0-P8, the dependency view, explicit non-imports and the verification
boundaries continue in [EXEC-PLAN-meta-harness-adoption-phases.md](EXEC-PLAN-meta-harness-adoption-phases.md).

## Validation and Acceptance

### Planning Verification

The plan MUST be checked for valid local source links, ASCII content, complete
concept dispositions, policy conflicts, dependencies, acceptance criteria and
rollback ownership. No implementation tests or live-readiness claims belong to
this planning task.

- Validation command: `pwsh -NoProfile -File scripts/check-harness-compliance.ps1 -BaseRef master`
- Validation command: `pwsh -NoProfile -File scripts/validate-references.ps1`

## Artifacts and Notes

### Upstream Evidence Index

All links below are pinned to the inspected commit. The README is useful context,
but conflicting runtime configuration wins for the implementation comparison.

| Evidence | Source |
| --- | --- |
| Overview, layers, pillars, limits | [README](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/README.md) |
| Version/license/commands | [extension/package.json](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/extension/package.json) |
| Task/project/plan/sign-off model | [Ways-of-Working](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/docs/wiki/Ways-of-Working.md), [lifecycle.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/loop/lifecycle.py), [ask_project.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/loop/ask_project.py) |
| Lifecycle overlays and graph transitions | [lifecycle_catalog.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/loop/lifecycle_catalog.py), [flow.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/loop/flow.py) |
| Recovery signals and bounded retries | [diagnose.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/loop/diagnose.py) |
| Agent identity/return/profile behavior | [agent_ledger.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/hooks/agent_ledger.py), [profile_detector.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/hooks/profile_detector.py) |
| Skill gate and actual configuration | [onboard.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/skills/onboard.py), [categories.json](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/skills/categories.json) |
| Mission Control ownership and limitations | [Mission-Control](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/docs/wiki/Mission-Control.md), [copilot-log.js](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/extension/ui/copilot-log.js) |
| Cross-client mapping and gaps | [agent_compat.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/hooks/agent_compat.py), [export.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/adapters/export.py) |
| Curated concept/impact explorer | [solution_map.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/map/solution_map.py) |
| Output reflection stages and evidence | [Evaluation](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/docs/wiki/Evaluation.md), [reflection.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/evaluation/reflection.py) |
| Comparison accounting and actual sort order | [compare.py](https://github.com/muralim-ai2/meta_harness/blob/e11ce15526eca1d17e60c1ad10937ae9659d0dc3/tools/observe/compare.py) |
