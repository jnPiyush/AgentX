---
name: token-optimizer
description: 'Measure and reduce instruction and context token cost without losing requirements or gates. Use when files exceed token budgets, delegation is costly, or a cost preflight is needed.'
metadata:
  version: '1.2.0'
---

# Token Optimizer

## When to Use

- Oversized instruction or skill files, costly delegation, or context/cost preflight.
- Keep three things separate: file-authoring limits, model context capacity, billing.

## Why This Is a Skill

It names Frontier's token tooling (`tokens`, `budget`), the workspace policy file,
and accounting rules (cache, retries, credits) that models routinely get wrong.

## Prerequisites

PowerShell 7 and the Frontier CLI. Local checks need no network or provider
credentials; usage and price data must be supplied as evidence.

## Decision Guide

- File over budget -> remove duplication or move content to references loaded on demand.
- Context over capacity -> compact verified state or split the task.
- Cost unknown -> obtain evidence or stop; never drop required validation to save cost.

## Core Rules

- Per-file policy comes from `.token-limits.json`; never borrow limits from another
  skill or assume a model's context window. An absent policy is unconfigured, not a pass.
- The estimator is `ceil(characters / 4)` on LF-normalized text, not a tokenizer.
- `tokens check -BaselineRef <commit>` fails only new or growing overages; default
  `check` is strict. Never call a no-regression result debt-free.
- Reserve output/tool headroom and a safety margin from verified host limits; never
  truncate acceptance criteria or raise a cap to force a pass.
- Accounting: input includes cached subsets and output includes provider-counted
  reasoning (never double count); cache reads, cache writes, and plain input are
  separate; include retries and delegated calls; credits apart from USD; unknown is
  null, not zero; report cost per verified successful task.
- `frontier budget` makes no model call, enforces no billing, authorizes no spend.

## Workflow

1. Measure before editing with the same estimator and scope you will use after:
   `pwsh .frontier/runtime/frontier.ps1 tokens report -Json`
   `pwsh .frontier/runtime/frontier.ps1 tokens check -Path .github/instructions`
   `pwsh scripts/token-counter.ps1 -Action count -Path .github/skills/development/token-optimizer -Json`
2. Cut tutorials, long examples, and repeated checklists; keep requirements,
   ownership, failure behavior, and non-skippable gates.
3. For delegation pass paths and evidence summaries, set budget, worker count,
   output limit, and stop rule; downgrade models only on measured capability.
4. Preflight cost: `frontier budget -File <request.json> -Json`.
5. Re-measure and re-run requirement checks; shorter but less correct is a regression.

## Checklist

- [ ] Before/after use the same estimator and scope; uncovered files and debt visible.
- [ ] No guardrail, test, or review was removed for savings.
- [ ] Price data has provenance; token cuts are not called billing savings without usage.

## Pitfalls

- Retrying an unchanged failed command; it wastes tokens and adds no evidence.

## Troubleshooting

- Non-zero exit: read the report; invalid policy or usage input must be corrected.
- Budget exit 1: blocked by a cap, missing capability, or enforced unknown; exit 2:
  invalid request.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "Cached input is free." | Supply the cache-read rate and measured hit count. |
| "Fewer tokens means better output." | Compare requirement pass rates first. |

## References

- [Tokenomics contract](references/tokenomics.md)
- [Tokenomics examples](references/tokenomics-examples.md)
