# Quality-first coding harness

Task success, context fit and usage cost are separate questions: a low token
count does not prove success, and a static file estimate does not prove cost.

## Working sequence

Define observable acceptance checks and a baseline before editing; budget all
attempts including independent review; do not assume a frontmatter model name is
the model that runs. The independent reviewer scores the exact final code; new
code invalidates prior hashes, and unavailable checks stay unavailable, not
passed.

## Local commands

```powershell
pwsh .frontier/runtime/frontier.ps1 route -Task "quick authentication fix" -Json
pwsh .frontier/runtime/frontier.ps1 tokens report -Json
pwsh .frontier/runtime/frontier.ps1 tokens check -Path .github/instructions
pwsh .frontier/runtime/frontier.ps1 tokens context -Json
pwsh .frontier/runtime/frontier.ps1 budget -File request.json -Json
pwsh .frontier/runtime/frontier.ps1 stage-gate plan -Stage requirements -Path docs/artifacts/prd/PRD-42.md
pwsh .frontier/runtime/frontier.ps1 scrub -Path src -Json
pwsh scripts/score-code-quality.ps1 -Mode Scope -Json
pwsh scripts/score-code-quality.ps1 -Mode Validate -ReportPath review.json
```

`route` is advisory; adapters choose the actual model. `budget` is an offline
preflight over the caller-supplied request and rates; it makes no paid call.

## Token budgets

`.token-limits.json` sets per-file budgets, counted as LF-normalized
`ceil(characters / 4)`. Full `tokens check` fails on any overage;
`tokens check -BaselineRef <commit>` fails only new or growing overages (PR checks
use the PR base). Resolve overages through progressive disclosure, not by raising
limits.

## Always-on context

Every request pays for the router files (`.github/copilot-instructions.md`,
`AGENTS.md`, `CLAUDE.md`), every `applyTo: '**'` instruction, and every file
those link to (hosts attach Markdown-linked instruction files). `tokens context`
measures that closure (deduplicated, code links ignored, Claude `@imports`
followed) plus skill and agent metadata, and fails when the `alwaysOn` limits in
`.token-limits.json` are exceeded. Keep always-on files link-free: write deeper
documents as plain paths. `frontier diagnose` reports the current figure.

## Tokenomics

Use the [request contract](../../.github/skills/development/token-optimizer/references/tokenomics.md)
and [synthetic examples](../../.github/skills/development/token-optimizer/references/tokenomics-examples.md);
example rates are not prices.

- Supply real context/output limits; reserve response tokens and margin.
- Cache reads/writes are disjoint subsets of total input; do not double-count
  reasoning output the provider already includes.
- Record retries and delegations as separate calls with unique IDs; include rate
  source and date. Keep host credits distinct from USD; unknown total cost stays
  null.
- Compare total attempt cost per verified success.

The CLI runner records provider-reported usage per call (agent, self-review,
compaction, delegated clarification) and writes
`.frontier/sessions/<session>.usage.json` in the `budget` call format; add
`rates` and `rateId` to price it. Delegated clarification calls land in the
requesting run's file. Unreported usage stays unknown (totals are a lower bound);
calls missing cached-input counts stay unpriced. `harness.tokenBudget` in
`.frontier/config.json` stops a run before its next model call once reported
usage reaches the budget (`exitReason: token_budget`); the crossing call
completes, and a stop around self-review returns the unreviewed response.

## Review and anti-slop

Code uses the [implementation rubric](../../evaluation/rubrics/code-quality.md);
High/Medium findings and blocking floors cannot be offset by style or fewer
tokens. Non-code deliverables (PRD, UX, ADR/spec, plan, review, certification)
use the [stage-gate rubric](../../evaluation/rubrics/stage-gates.md):
deterministic structure checks plus an independent, hash-bound reviewer report.
Scrub flags patterns; it cannot prove AI authorship or runtime equivalence.

## Instructions for capable models

Instructions carry only what a model cannot infer: project facts (paths,
commands, conventions, decisions, pitfalls), hard boundaries with their reason,
and the verification that proves the work. No restated best practice or all-caps
warnings; reserve MUST for gate-enforced invariants and state each rule once.

## Evidence boundaries

Fixture tests prove arithmetic, routing and gate behavior, not production savings
or model task performance. Never relabel old evidence or change its timestamp.
See [research and council](HARNESS-RESEARCH-20260905.md).
