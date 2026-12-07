# Review: FreeHand and a Lean Frontier Harness

Date: 2026-12-05
Subject: [microsoft/FreeHand](https://github.com/microsoft/FreeHand) (MIT, alpha,
paper arXiv 2612.02442) and what Frontier should adopt from it.
Outcome: Frontier targets frontier-class models only (Claude Opus 5.5, GPT-6.2
Astra and newer), so there is no separate profile for weaker models. Instructions
describe the environment and define done; quality assurance moves out of the prompt
and into deterministic checks plus one independent review.

Status (2026-12-05): step 1 of the plan (lean instructions) is implemented; see
section 9. Later steps change runtime behavior and need an ADR (with a Model
Council) and an execution plan first.

## 1. What FreeHand Is

FreeHand is an agent harness built on one rule: give the model a shell, its own
memory and a meter, and let it decide everything else.

| Decision | Typical harness | FreeHand |
|---|---|---|
| Strategy | long prompt with rules, workflows and reminders | ~200-word descriptive runtime prompt, no rules |
| Execution | dozens of preset tools | one `bash` tool; the model builds what it needs |
| Timeouts | fixed timeouts and polling | the model sets each command's timeout, can detach jobs |
| Memory | automatic compaction at a threshold | the model edits its own transcript file |
| Feedback | none | after each turn: context size, tokens, cost, elapsed time |

Facts worth knowing before copying it:

- **The model still gets repository guidance.** FreeHand loads `AGENTS.md` (or
  `CLAUDE.md`) and one line per skill (name, description, path) into the first
  message in trusted folders. Skill bodies are read only when the model decides a
  task needs them. FreeHand's own `AGENTS.md` is about 900 tokens: commands,
  layout and a short list of rules.
- **MCP is reached from bash.** Servers are never turned into model tools.
- **Its own rules forbid features that decide for the model:** no plan mode, todo
  tool, sub-agent tool, automatic compaction or approval prompt.
- **Results (from the FreeHand authors, not independently verified):** across 11
  settings (five benchmarks; GPT-6 Astra, Claude Opus 5.5, Gemini 4 Carbon),
  FreeHand scored highest at the lowest cost in every one. Against first-party
  harnesses it scored 5.1 points higher at 49% lower cost. Example: Terminal-Bench
  4 with Opus 5.5, 61.9% at $3.38 per task versus Claude Code 54.9% at $4.91.
- **The order reverses with weaker models.** With GPT-6 Sol, Claude Sonnet 5.5 and
  DeepSeek V4.1 Flash, the first-party harness won (for example, Claude Code 41.6%
  versus FreeHand 34.9%).
- **No sandbox and no approval prompt.** Commands run with the user's permissions.
- **Platforms:** macOS and Linux; Windows only through WSL2.
- **The benchmarks measure task success, cost and time.** They do not measure
  enterprise artifacts (PRD, ADR, review records), auditability or policy
  compliance.

## 2. Frontier Before This Change (measured 2026-12-05)

Measured with the repository's own counter, `scripts/token-counter.ps1 -Action
context` (characters / 4, not provider billing).

### What loads before the task starts

| Source | Tokens | Notes |
|---|---|---|
| `AGENTS.md` | 1,943 | also contributed by the extension, so it loaded twice in this repository |
| `CLAUDE.md` | 929 | imports `AGENTS.md`, project conventions and memory instructions |
| `.github/copilot-instructions.md` | 454 | restates loop rules that `AGENTS.md` already holds |
| `project-conventions.instructions.md` | 355 | `applyTo: '**'`; loaded three times in this session |
| `memory.instructions.md` | 306 | `applyTo: '**'`; loaded three times in this session |
| **Always-on total** | **3,987** | CI limit was 4,000 |
| Metadata tier (skill, agent and instruction names and descriptions) | 6,885 | listed by hosts on every request |
| `frontier.agent.md` (when the default agent is active) | ~5,800 | orchestration rules, phase matrix, CLI tables |
| **Per request with the default agent** | **~16,700** | FreeHand: ~350 plus `AGENTS.md` plus skill one-liners |

### On-demand inventory

26 agents (~101K tokens), 63 skills (~136K), 15 instruction files, 24 prompts,
15 templates, 29 MCP tools, 81 CLI scripts, 15 workflows, and per-tool-call hooks
(`sessionStart`, `UserPromptSubmit`, `preToolUse`, `postToolUse`, `agentStop`).
`AGENT-PROTOCOL.md` alone is ~8,900 tokens and is marked "MANDATORY, NO SKIP"
across nine sections.

### Overhead seen in this session

- **Rubric bookkeeping for a 20-line fix.** The CodeQL plus lint fix took
  `loop start`, two reviews, two `loop iterate` calls and four failed
  `loop complete` attempts. Every failure was bookkeeping, not code quality:
  wrong evidence type, a hand-written rubric JSON on the wrong scale, stale
  evidence, and a byte-identical report. The 9.9.2 release repeated the pattern.
- **A guard deadlock.** A loop guard from the companion Frontier-HVE extension
  denied every tool, including file reads and task completion, for about eight
  turns until the user answered. A read-only investigation could have resolved it
  in two calls.
- **Gates checked the wrong thing.** The real defects in this period (a CodeQL
  race, a lint increase, a broken seed link, the commit-message rule) were all
  caught by CI and deterministic scripts. The process gates did not find them.

## 3. Assessment

FreeHand's claim matches what Frontier shows: for frontier models, prescriptive
process in the prompt costs tokens and turns, and sometimes blocks good work.
Frontier's value is real but in a different layer. It is enterprise assurance:
evidence, review, security and release discipline. That assurance does not have
to be enforced by telling the model how to work. It can be enforced by **checking
what the model produced**.

Principle for the lean profile: **describe the environment, define "done", verify
outcomes, and leave the method to the model.**

| Concern | Today (prescribe the process) | Lean (verify the outcome) |
|---|---|---|
| Strategy | phase matrix, Karpathy, brainstorm, plan and council rules in the prompt | short descriptive contract and Definition of Done; method left to the model |
| Context | ~4K always on (with duplicates), ~16.7K with the default agent | under 700 always on; everything else on demand |
| Skills | 63 advertised; agents told to load them | one line each, read by the model when needed |
| Tools | 29 MCP tools plus personas | the `frontier` CLI through the shell; MCP reduced to a few tools for hosts without a shell |
| Personas | 26 agents with phase contracts | one default agent; roles become on-demand "lenses" (template plus done-criteria) |
| Quality | loop start/iterate/complete ceremony, hand-written rubric JSON | one `frontier verify` command plus one independent review of the final diff, recorded automatically |
| Enforcement | runtime guards that can deny any tool | pre-commit, CI and PR gates (already in place); runtime guards advisory only |
| Feedback | telemetry in Mission Control, not shown to the model | a one-line meter (context, tokens, cost, time) where the host allows it |

## 4. Proposed Design: "Frontier Lean"

Lean is the only profile. Frontier targets frontier-class models, which do not
need step-by-step scaffolding, so there is no Guided fallback.

### 4.1 Always-on contract (target: under 700 tokens in total)

- One generic `AGENTS.md` (it ships to every user workspace):
  - where the Frontier CLI, templates and deliverables live;
  - Definition of Done;
  - only the gates the git hooks enforce;
  - a few hard rules: no secrets, ASCII only, never force-push, commit format,
    ask before publishing.
  The model finds each project's own build and test commands itself.
- `CLAUDE.md` becomes `@AGENTS.md` only.
- `copilot-instructions.md` keeps host-specific notes only.
- Conventions and memory instructions fold into `AGENTS.md`, so nothing loads
  twice.
- The default agent file drops to under 400 tokens of description: what Frontier
  is, where artifacts go, and how to run `frontier help`. It has no phase matrix.

### 4.2 Definition of Done replaces process rules

Each covered change is done when:

- the build and type check pass;
- lint does not get worse;
- the tests for the touched area pass;
- the secret and ASCII scans pass;
- an independent reviewer has approved the final diff with no HIGH or MEDIUM
  findings.

Artifacts (PRD, ADR, spec, review) meet their template's required sections, which
`frontier validate` checks. How the model gets there (plan, brainstorm, council,
iterations) is its choice. The council stays mandatory only where a human decision
record needs it, such as a new ADR.

### 4.3 One verification command

`frontier verify` runs the deterministic checks for the changed scope and writes a
machine-generated evidence record. It replaces hand-written rubric JSON. Review is
one command, `frontier review`, which starts an independent reviewer on the final
diff and records the verdict. The loop state machine (start, iterate, complete,
freshness rules) is retired for the lean profile.

### 4.4 Skills and roles on demand

- Skill descriptions are capped at one line (about 25 tokens) and are only
  advertised, never pushed into the prompt.
- `frontier skill search <topic>` gives discovery from the shell.
- Role agents become lenses: a short done-criteria file plus the existing template,
  loaded when the task produces that artifact.

### 4.5 Tools through the shell

MCP drops to about three tools (status, verify, validate) for hosts without a
shell. Everything else is the `frontier` CLI, called from the terminal the host
already provides.

### 4.6 Guards that never deadlock

Runtime hooks may warn, but they never deny read-only tools or task completion.
Hard enforcement stays at commit, PR and release, where it already works: CI
caught every real defect in this period.

### 4.7 The meter

Show the model a one-line status (context size, tokens, estimated cost, elapsed
time), from the Mission Control telemetry reader, wherever the host lets hooks add
context. Where it does not, show it in Mission Control only. This depends on the
host and must be verified per host; VS Code Copilot owns its own system prompt and
compaction.

### 4.8 Optional: FreeHand as a headless engine

FreeHand can use a Copilot subscription through the official Copilot SDK. A spike
could run Frontier's autonomous `ship` path on FreeHand inside a container,
applying `frontier verify` and review afterwards. Constraints: FreeHand is alpha,
has no sandbox, and runs on Windows only through WSL2. Treat this as an
experiment, not a dependency.

## 5. How We Prove It

Compare the lean instructions with the previous ones (git history makes the old set
easy to restore) on Frontier's own evaluation set plus 10-15 real tasks from this
repository's history: bug fixes, a Mission Control feature, a release, a PRD and an
ADR.

- **Models:** Claude Opus 5.5 and GPT-6.2 Astra.
- **Metrics:** task success, independent-review findings (HIGH/MEDIUM count),
  CI pass rate, tokens, cost, wall time and turns.
- **Keep lean if it:** matches or beats the previous instructions on success and
  review findings, and keeps every CI and security gate green. Token savings are
  already measured (section 9); the comparison guards quality.

## 6. Phased Plan

1. **Lean instructions (done, section 9).**
2. **Measure.** Run the comparison in section 5 using Mission Control telemetry.
3. **Lean metadata and agents.**
   - Cap skill and agent descriptions at one line; the metadata tier (6,850
     tokens) is now the largest per-request cost.
   - Apply the same lean body to the other 25 agents and slim `AGENT-PROTOCOL.md`.
4. **Outcome gates.**
   - Add `frontier verify` and `frontier review` with automatic evidence, replacing
     the loop state machine and hand-written rubric JSON.
   - Make runtime guards advisory; never deny reads or completion.
5. **Fewer tools, meter and headless spike.** Reduce MCP to the core tools, add the
   meter where hosts support it, and optionally trial FreeHand as a headless engine
   in a container.

Steps 3-5 change agent contracts, runtime behavior and more than eight files, so
they need an ADR with a Model Council and an `EXEC-PLAN`, per the repository rules.

## 7. Risks

- **Enterprise customers may need process evidence, not only outcome evidence.**
  Mitigation: the loop, review and learning gates stay enforced by git hooks and
  CI; only the prose telling the model how to work was removed.
- **Benchmark transfer.** FreeHand's gains are on terminal and OS tasks, not on
  document artifacts. Mitigation: the comparison in section 5 includes PRD, ADR and
  review artifacts.
- **Host limits.** Copilot and Claude Code control system prompts, compaction and
  tools; Frontier can only shrink what it injects. Mitigation: measure per host.
- **FreeHand engine risks** (alpha, no sandbox, WSL2 only). Mitigation: container
  only, optional, and never the default.

## 8. Decisions Needed

1. Approve step 3 (lean metadata and agents), which gives the next largest saving.
2. Approve writing the ADR and Model Council for step 4 (outcome gates).
3. Choose whether the FreeHand headless spike is in scope.

## 9. Implemented: Lean Instructions (2026-12-05)

| Item | Before | After |
|---|---|---|
| `AGENTS.md` | 1,943 tokens | 503 tokens: generic contract (where things live, Done, enforced gates, rules); it ships to every user workspace, so it names no repository-specific commands |
| `CLAUDE.md` | 929 tokens | `@AGENTS.md` (3 tokens) |
| `.github/copilot-instructions.md` | 454 tokens | 47 tokens: points to `AGENTS.md` |
| `project-conventions` and `memory` instructions | 661 tokens, `applyTo: '**'` | removed; essentials folded into `AGENTS.md`, extension and pack contributions removed |
| **Always-on total** | **3,987** | **553** (-86%); CI budget lowered from 4,000 to 700 |
| `frontier.agent.md` | ~5,800 tokens, 17 MUST constraints, phase matrix | ~802 tokens (body ~290): deliver end to end, method left to the model; 3 constraints; tools, sub-agents and policy hooks unchanged |
| **Per request with the default agent** | **~16,700** | **~8,200**, of which 6,850 is the metadata tier (step 3) |

`AGENTS.md` now states only the gates that git hooks enforce: a completed quality
loop for code, unit test, PRD and TechSpec changes; a Model Council file for a new
ADR; an execution plan for 8+ code files; the scrub; a regression test on `fix:`
commits when issue enforcement is on; a learning file when an approved review
is staged; and no secrets. Process prose (phase sequences, routing tables,
mandatory skill loading, brainstorm rules for every task) was removed from the
always-on layer and the default agent. `AGENT-PROTOCOL.md` and the role agents are
unchanged and still available on demand.
