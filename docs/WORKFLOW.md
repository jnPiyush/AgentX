# AI Agent Workflow Reference

Lifecycle, routing, handoff and status contract for Frontier FDEs. Definition of
Done and enforced gates: [AGENTS.md](../AGENTS.md). Quality loop, model council,
scrub, plans and learnings: [AGENT-PROTOCOL.md](../.github/AGENT-PROTOCOL.md).
Per-role phases: [Role pipelines](guides/ROLE-PIPELINES.md). Context and evidence
budgets: [Quality-first coding harness](guides/CODING-HARNESS.md) (load only for
that phase).

---

## Critical Workflow

### Before Any Work

1. Research the codebase.
2. Classify the request: Epic, Feature, Story, Bug, Spike or Docs.
3. Create an issue with its `type:` label.
4. Assess complexity; complex work gets an execution plan before implementation.
5. Execute the role's work.
6. Update Status (GitHub Projects V2, or the local issue JSON in Local Mode).

### Issue-First Flow

Commit issue references are required by default in GitHub mode and optional in
Local mode; toggle with `.frontier/runtime/frontier.ps1 config set enforceIssues true`
(or `false`).

```bash
# GitHub mode
gh issue create --title "[Story] Add /health endpoint" --label "type:story"  # Creates #42
.\.frontier\runtime\frontier.ps1 ready
git commit -m "feat: add health endpoint (refs #42)"
gh issue close 42 --reason completed   # only if no closing keyword was used
```

```powershell
# Local mode
.\.frontier\runtime\local-issue-manager.ps1 -Action create -Title "[Bug] Fix timeout" -Labels "type:bug"
.\.frontier\runtime\local-issue-manager.ps1 -Action update -IssueNumber 1 -Status "In Progress"
git commit -m "fix: resolve login timeout (#1)"
.\.frontier\runtime\local-issue-manager.ps1 -Action close -IssueNumber 1
```

- **Closeout:** `(#42)` and `refs #42` do not close issues. The final PR or delivery
  commit MUST use `fixes #42`, `closes #42` or `resolves #42`, or the issue is closed
  manually as an explicit release step.
- **Hotfix bypass (GitHub mode):** `[skip-issue]` in the commit message, then a
  retroactive issue.
- **Status source:** Projects V2 **Status** field (GitHub) or local JSON status.
  Local details: [GUIDE.md](GUIDE.md#local-mode-no-github).
- **Reroute:** GitHub emits no workflow event for Status changes. Comment
  `/frontier route` on the issue to rerun the router now. With a project number in
  `.frontier/config.json`, the scheduled `Frontier Project Reroute Poller` workflow
  also redispatches `frontier.yml`.

### Execution Plans for Complex Work

Work is complex when any of these hold: multi-phase implementation or
investigation; multiple subsystems, agents or deliverables; significant ambiguity
or design decisions to record; longer than a short interactive session; must be
resumable by another agent or after context loss.

Complex work MUST have an execution plan from
[EXEC-PLAN-TEMPLATE.md](../.github/templates/EXEC-PLAN-TEMPLATE.md) before
implementation. Plans live in `docs/execution/plans/`, progress logs in
`docs/execution/progress/` (legacy `docs/plans/` and `docs/progress/` are
redirect-only shims). A plan is a living document: it records progress,
decisions, blockers, validation and recovery, is updated at each meaningful
stopping point, and lets a new agent resume from the plan and repo state alone.
Beyond the 8-file commit gate in AGENTS.md, plan presence and freshness are
enforced by review, not automation.

### Workflow Checkpoints

Checkpoint names are canonical and MUST be used verbatim: `Brainstorm`, `Plan`,
`Work`, `Review`, `Compound Capture`, `Done`. They overlay the issue statuses
(which stay the routing source of truth) and resolve from durable evidence, never
chat history.

| Checkpoint | Resolves when | Exit / next move |
|------------|---------------|------------------|
| `Brainstorm` | No active issue or harness thread | A concrete issue, thread or bounded task exists |
| `Plan` | Scope exists but no linked execution plan/progress pair | Plan exists (`Deepen Plan`) |
| `Work` | Plan exists, no review evidence yet | Validation-ready evidence |
| `Review` | Review artifact, durable finding, `In Review` status, or completed quality loop | Explicit outcome: approved, changes requested or follow-up captured (`Kick Off Review`) |
| `Compound Capture` | Issue closed with review evidence, no curated learning | Learning captured or closeout rationale recorded |
| `Done` | Closed issue, review evidence and durable compound closeout | None |

| Transition | Required | Blockers |
|------------|----------|----------|
| `Brainstorm -> Plan` | Work named and scoped to an issue, thread or bounded task | No scope owner or problem statement |
| `Plan -> Work` | Plan revision explicitly approved or preauthorized; complex work has a durable plan and the next slice has explicit constraints | Missing approval, material scope change, pending clarification |
| `Work -> Review` | Validation evidence ready, quality loop complete when applicable, active contract satisfied or superseded | Incomplete validation, no plan context |
| `Review -> Compound Capture` | Explicit review outcome; durable findings captured | Review in progress, unresolved findings, unclear approval |
| `Compound Capture -> Done` | Curated learning or a durable closeout rationale | Neither exists |

Sidebars (`Current checkpoint`, `Next step`), commands (`Workflow next step`,
`Deepen Plan`, `Kick Off Review`), chat and CLI summaries share these names. They
MAY add rationale or blockers but MUST NOT rename checkpoints or report a
transition whose evidence is missing.

### Compound Capture

Preserve reusable learning before closure drifts. Artifacts:
`docs/artifacts/learnings/LEARNING-<n>.md`, the issue closeout comment and related
ADR/spec/review links. CLI: `frontier learn` (capture session observations) and
`frontier promote` (graduate stable patterns). The resolver in
`vscode-extension/src/utils/workflowGuidance.ts` only accepts curated learning
capture as the durable signal to leave `Compound Capture`; a human skip rationale
is valid process closeout but keeps the checkpoint until recorded durably.
Capture rules, parity review and durable findings:
[Knowledge and review workflows](guides/KNOWLEDGE-REVIEW-WORKFLOWS.md).

### Bounded Work Contracts

A contract narrows the next slice inside `Work`; it is not a checkpoint. Use one
when the slice spans several files or surfaces, needs declared runtime proof,
expects evaluator feedback during `Work`, or must survive a reset or handoff.

- Contract: `docs/execution/contracts/CONTRACT-<issue>-<topic>.md` with Purpose,
  Scope, Not In Scope, Acceptance Criteria, Verification Method, Runtime Evidence
  Expectations, Risks, Recovery Path.
- Evidence summary: `docs/execution/contracts/EVIDENCE-<issue>-<topic>.md` with
  `Implementation evidence` (what changed), `Verification evidence` (checks run
  and results) and `Runtime evidence` (real-surface observation). Reviews cite
  these classes instead of inventing others.
- Contract status (`Proposed`, `Active`, `Blocked`, `Complete`, `Superseded`) is
  local to the file.
- Handshake (recommended for complex slices): Engineer drafts the contract;
  Reviewer accepts or returns one round of focused feedback; Engineer revises
  once; coding starts when the contract is `Active`. If the contract is obvious,
  skip and note it in the contract's Decision Log.

### UI-Bearing Change Review Gate

A review is UI-bearing when the change touches `**/*.tsx`, `**/*.jsx`,
`**/*.razor`, `**/*.razor.cs`, `**/*.vue`, `**/*.svelte`, `docs/ux/prototypes/**`
or a working prototype app, CSS/SCSS or design tokens with a visual route in
scope, or the issue has `needs:ux` or `type:powerbi`. The reviewer MUST exercise
the running app and record:

- a screenshot per primary route or component state from the agent browser
  against the running build
- an axe-core or equivalent accessibility scan
- at least one scripted interaction (click, type, keyboard) per primary task
- a graded Originality row in the
  [REVIEW-TEMPLATE weighted scoring](../.github/templates/REVIEW-TEMPLATE.md#14-decision)

### Reset, Compaction and Stalls

Continue while issue, plan, slice and blockers are coherent; compact under token
pressure alone; reset when the active slice, blocker and next action cannot be
rebuilt from durable artifacts. Details:
[Reset vs compaction policy](guides/RESET-VS-COMPACTION-POLICY.md).

After 3 consecutive self-review failures (same categories failing, findings not
decreasing, or fixes adding findings), the runner (`Invoke-SelfReviewLoop`)
injects pivot-vs-refine guidance; the agent states PIVOT or REFINE with a
rationale before changing anything, and the stall is logged in the execution
summary. It can be disabled by config per
[HARNESS-PRUNING-RUBRIC.md](guides/HARNESS-PRUNING-RUBRIC.md).

---

## Roles and Routing

### Role Map

Frontier is the hub. Core pipeline:
PM -> [Architect, Data Scientist, UX] -> Engineer -> Reviewer -> [DevOps, Tester]
-> Engineer (bug fixes). Agile Coach, Consulting Research and Power BI Analyst are
standalone. Invisible sub-agents are spawned only by their parents:

| Parent | Sub-agents |
|--------|------------|
| Frontier | GitHub Ops, ADO Ops (backlog management) |
| PM | GitHub Ops, ADO Ops (child issues/work items) |
| Architect | Architecture Reviewer (pre-handoff ADR/Spec review) |
| Reviewer | GitHub Ops, ADO Ops (status/labels); Functional Reviewer (branch diff); Architecture Reviewer (ADR/Spec, also ad-hoc docs); Eval Specialist (AI quality) |
| Tester | GitHub Ops, ADO Ops (defects) |
| Data Scientist | Prompt Engineer, Eval Specialist, Ops Monitor (AgentOps, drift), RAG Specialist |
| Engineer | Prompt Engineer, RAG Specialist (`needs:ai` work) |
| DevOps | Ops Monitor (deployment monitoring) |

Principles:
- Frontier owns guided interaction and SHOULD finish approved or preauthorized
  scope in one session; each internal specialist phase MUST honor that role's
  constraints, templates, skills, gates and deliverables. Manual agent switching
  is a fallback for isolation or platform limits.
- One deliverable type per role. Least-privilege tools; parents own remote
  mutations and lifecycle closeout unless delegated.
- Skills hold domain knowledge and work without MCP; MCP servers execute tools.

### Routing Rules

```
Epic + Backlog -> Product Manager
Ready + needs:ux -> UX Designer (parallel with Architect, Data Scientist)
Ready + (no architecture) -> Architect (parallel with UX, Data Scientist)
Ready + type:data-science -> Data Scientist (parallel with Architect, UX)
Ready + (has architecture) -> Engineer
needs:iteration -> Engineer (extended iterative-loop workflow, max 20)
In Review -> Reviewer
Reviewer approved -> DevOps Engineer + Tester (parallel post-review validation)
Tester defects found -> Engineer (bug-fix feedback loop)
Bug + Backlog -> Engineer (skip PM/Architect)
Spike + Backlog -> Architect
type:devops + Backlog -> DevOps Engineer (skip PM/Architect for infrastructure work)
type:data-science + Backlog -> Data Scientist (skip PM/Architect for ML/AI work)
type:testing + Backlog -> Tester (skip PM/Architect for testing/certification work)
type:fabric + Backlog -> Fabric Engineer (skip PM/Architect when platform scope is already clear)
type:lowcode + Backlog -> Power Platform Builder (skip PM/Architect when platform fit is already decided)
type:powerbi + Backlog -> Power BI Analyst (skip PM/Architect for report/dashboard work)
In Review + needs:testing -> Tester (pre-release certification)
```

Simple tasks (bugs, docs, stories touching 3 files or fewer) may route straight to
Engineer; Frontier acting as Engineer still follows the Engineer contract. See
[Frontier](../.github/agents/frontier.agent.md) (mode: adaptive). Loop scope:
[Iterative Loop Skill](../.github/skills/development/iterative-loop/SKILL.md);
`needs:iteration` is reserved for extended iteration (max 20).

### Orchestration Modes

| Mode | How it works | Platform |
|------|--------------|----------|
| Frontier Autonomous | Classifies and executes end to end in one session, running the pipeline phases internally under each specialist's rules | VS Code, Claude Code |
| Human-Orchestrated | User picks the next agent in the agent picker | VS Code |
| CLI Standalone | `.frontier/runtime/frontier.ps1 run <agent> <task>` via GitHub Models API; no sub-agent chaining | CLI |

Before handoff each agent self-reviews and fixes [HIGH] and [MEDIUM] findings,
including stale plan or progress state on complex work.

### Validation

```powershell
.\.frontier\runtime\frontier.ps1 validate <issue> <role>   # e.g. validate 100 pm
```

| Role | Before handoff |
|------|----------------|
| PM | PRD exists, required sections, child issues created |
| UX | Wireframes, user flows and HTML/CSS prototypes (mandatory); accessibility |
| Architect | ADR + Tech Spec, no code examples, PM requirement-fit recorded; AI specs record Data Scientist alignment |
| Data Scientist | ML pipeline design, evaluation plan, model card |
| Engineer | Implementation and regression cases reviewed, non-test checks recorded, docs updated, design alignment captured; ask about suites after the loop and report not-run until executed. Code changes: final independent review scores 80+ on `evaluation/rubrics/code-quality.md` with matching file hashes and no blocking findings |
| Reviewer | Review document, non-test evidence, deferred suite scope and decision recorded; review runs no suites |
| DevOps | CI/CD pipelines validated, deployment docs |
| Tester | Suites pass, certification report |
| Fabric Engineer | Data product artifacts, quality checks, lineage, recovery and runtime-evidence status |
| Power Platform Builder | Unpacked unmanaged source, package validation recorded, zero tenant mutations |
| Power BI Analyst | Semantic model validated, DAX measures tested, report spec |

Also checked (manually where not automated): current plan and progress log for
complex work, linked evidence, and no doc/implementation drift.

---

## Handoff Flow

```
Discover/Plan -> [Architect, Data Scientist, UX] -> [Fabric Engineer / Power Platform Builder when routed] -> Architect/Data Scientist AI alignment (if `needs:ai`) -> Architect/PM fit check -> Engineer -> conditional Architect/Data Scientist alignment -> Reviewer -> [DevOps, Tester] -> Engineer (bug fixes if needed)
```

Autonomous phases inherit each specialist's non-skippable contract (PRD rules,
zero-code specs, UX prototypes, the quality loop, review gates).

Validate a handoff message before passing work on:
`pwsh scripts/validate-handoff.ps1 -IssueNumber <n> -FromAgent <role> -ToAgent <role>`
(or `-Validate <handoff.json>`; add `-Json` for machine output).

Cross-role checkpoints are lightweight (a short validation note or clarification
record), run through the visible clarification loop:

| Checkpoint | Trigger | Participants | Confirms |
|------------|---------|--------------|----------|
| AI/ML spec alignment (MUST, before spec returns to `Ready`) | `needs:ai` or AI/ML behavior in PRD or architecture | Architect + Data Scientist | Implementation-ready model/runtime contracts, prompts, schemas, retrieval, evaluation, guardrails, observability, fallback |
| Requirement fit (before `Ready`) | ADR + Tech Spec drafted | Architect + PM | Scope, business outcomes and success metrics still met (not technical correctness) |
| Architecture alignment (conditional) | Implementation crosses boundaries, adds a pattern or diverges from ADR/Spec | Engineer + Architect | Approach still fits the architecture |
| AI/ML alignment (conditional) | `needs:ai` work changes model, prompt, eval, RAG or ML contracts | Engineer + Data Scientist | Contracts, eval hooks and assumptions |

### Context Management

Clear context only at UX/Architect/Data Scientist -> Engineer (Engineer follows
the spec only); keep it at every other handoff.

### Backlog-Based Handoffs

Agents pull the highest-priority match (`priority:p0` > `p1` > `p2` > `p3` > none)
or report "No [role] work pending."

| Agent | Picks up |
|-------|----------|
| UX Designer | `Ready` + `needs:ux` |
| Architect | `Ready` + PRD complete |
| Engineer | `Ready` + ADR/Spec complete |
| Reviewer | `In Review` |
| DevOps | `type:devops` + `Ready` |
| Data Scientist | `type:data-science` + `Ready` |
| Tester | `type:testing` + `Ready`, or `In Review` + `needs:testing` |
| Fabric Engineer | `type:fabric` + `Ready` |
| Power Platform Builder | `type:lowcode` + `Ready` |
| Power BI Analyst | `type:powerbi` + `Ready` |

### Status Transitions

| Phase | Transition |
|-------|------------|
| PM completes PRD | -> `Ready` (design/architecture) |
| UX, Architect or Data Scientist completes design | -> `Ready` (implementation) |
| Engineer starts | -> `In Progress` |
| Engineer completes | -> `In Review` |
| Reviewer approves | -> `Validating` (DevOps + Tester in parallel) |
| DevOps + Tester validate | -> `Done` + close, or back to Engineer for bug fixes |

Status values: `Backlog`, `Ready`, `In Progress`, `In Review`, `Validating`, `Done`.

### Clarification Protocol

1. Read `docs/artifacts/prd/PRD-{issue}.md`, `docs/artifacts/adr/ADR-{issue}.md`,
   `docs/artifacts/specs/SPEC-{issue}.md` and `docs/ux/UX-{issue}.md` first; never
   guess requirements, architecture or review intent.
2. Specialist agents ask the user to switch to a role listed in their `agents:`
   frontmatter: `I need input from <AgentName> on <specific question>. Please switch to the <AgentName> agent and ask: <question with context>.`
3. Frontier stays in session using the specialist lens and asks for a switch only
   when the platform cannot keep context or the user wants isolation:
   `I need clarification on <topic> before I can continue. The unresolved question is: <question>.`
4. After 3 unresolved exchanges per topic, escalate to the user.

### Standalone Architecture Document Review

The Reviewer enters standalone mode when a document path or pasted content has no
issue, the user asks for a design review or architecture audit without an issue,
or the document is outside `docs/artifacts/adr/`, `docs/artifacts/specs/` and
`docs/artifacts/prd/`. It skips the code-review pipeline (no loop check, test run
or spec conformance) and delegates to the Architecture Reviewer. The 12 dimensions
(business fit, scalability, reliability, security, data, integration,
observability, deployment, cost, maintainability, compliance, risks), severity
rubric, evidence-of-harm, citations, STRIDE, NFR traceability and ATAM trade-offs
still apply. Gates 1-5 are replaced by: document extractable, decision stated,
rationale recorded, alternatives considered, NFRs stated, diagram or component
model present.

Inputs and citations: text/Markdown (lines), Word (page or heading), PowerPoint
(slide number + title), PDF (page), images (named region), `.drawio`, `.vsdx`,
`.puml`, `.mmd` (parsed source or export), `.vsd` (via PDF/PNG), HTML. Multiple
files are one artifact, cross-cited for contradictions. Unextractable input
returns `BLOCKED` with `extraction_failure`.

Output: `docs/artifacts/reviews/ARCH-REVIEW-<id>.md` (id = user id, else primary
file stem, else `standalone-<YYYYMMDD-HHmm>`), always Markdown, from
`.github/templates/ARCH-REVIEW-TEMPLATE.md` with `mode: standalone`; decision
`APPROVED` / `CHANGES REQUESTED` / `BLOCKED`. Issue-driven reviews use `agentx`
mode unchanged.

---

## Model Council

A new ADR needs a matching `COUNCIL-*.md` from three independently invoked,
distinct models (`Frontier: Run Council` or `frontier council ... -AutoInvoke`;
`frontier council` alone writes only a brief). Council stages: PM `prd-scope`,
Architect `adr-options`, Reviewer `code-review`. Evidence and synthesis rules:
[AGENT-PROTOCOL.md](../.github/AGENT-PROTOCOL.md) section 2.

---

## Labels

- Type: `type:epic`, `type:feature`, `type:story`, `type:bug`, `type:spike`,
  `type:docs`, `type:data-science`, `type:testing`, `type:fabric`,
  `type:lowcode`, `type:powerbi`
- Priority: `priority:p0`, `priority:p1`, `priority:p2`, `priority:p3`
- Workflow: `needs:ux`, `needs:help`, `needs:changes`, `needs:iteration`
  (extended loop, max 20), `needs:testing` (pre-release certification)
