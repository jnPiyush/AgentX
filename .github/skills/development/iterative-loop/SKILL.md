---
name: "iterative-loop"
description: 'Run the Frontier quality-loop CLI for covered PRD, TechSpec, code or unit-test changes. Use when starting, iterating, completing, recovering or verifying a loop.'
user-invocable: false
metadata:
  author: "Frontier"
  version: "1.2.0"
  created: "2026-02-24"
  updated: "2026-09-28"
compatibility:
  frameworks: ["frontier", "copilot", "claude-code"]
---

# Iterative Loop

## When to Use

- Before the first create/update/delete/rename of implementation code, unit
  tests, PRD or TechSpec ([AGENT-PROTOCOL.md](../../../AGENT-PROTOCOL.md) section 1).
- Exempt: reads, research, reviews, docs, plans, config, agent/skill files and
  commit-only work. Delegates reuse the parent loop.

## Why This Is a Skill

The loop is enforced by Frontier CLI state, evidence archives and git hooks; the
commands, flags and gate behavior are product-specific.

## Prerequisites

- Frontier CLI: `.frontier/runtime/frontier.ps1` (or `frontier.sh`).
- Binary completion criteria and the non-test checks that prove them.

## Decision Guide

- Covered edit, no active loop -> `loop start`.
- Work changed -> `loop iterate` with fresh evidence.
- Independent reviewer approved with 0 HIGH / 0 MEDIUM -> record it as the final
  iterate, then `loop complete`.
- High-risk (security, auth, secrets, payments, migrations, production, release,
  infra, privacy) -> `loop review-packet --stage boundary` first.
- No progress for 3 iterations -> stop, record blockers and tried approaches, ask.

## Core Rules

- Never launch test suites, coverage, mutation, property or fuzz runs inside a
  loop or review, directly or via wrappers. Use build, typecheck, lint, syntax
  and schema checks.
- Every `iterate -e` and `complete -e` needs a fresh evidence file; freshness and
  SHA-256 guards reject reused or identical artifacts. Archive:
  `.frontier/state/loop-evidence/`.
- `--passing <suite>=<count>` is optional and only for real supplied results;
  `loop baseline -c <suite>=<count>` records an intended baseline change.
- `loop complete` fails if the last verdict is not approved, any HIGH/MEDIUM
  remains, iterations follow the approval, or evidence is stale.
- Code review evidence: `scripts/score-code-quality.ps1 -Mode Scope -Json`
  (minimum 80, current hashes).
- Report state only from `loop status`; claim completion only after
  `loop complete` succeeded this session.
- `FRONTIER_SKIP_EVIDENCE_GATE=1` and `FRONTIER_SKIP_FIX_TEST_GATE=1` need the
  owner's authorization. `loop adopt-scope` and hook/config changes are user-only.

## Workflow

1. `.\.frontier\runtime\frontier.ps1 loop start -p "<task>" [-m 20] [-c "<CRITERIA>"] [-i <issue>]`
2. Optional: `loop preflight --json`, `loop review-packet --requirements <file>`,
   `loop reviewer-check --packet <path> --reviewer <id>`.
3. Each pass: `loop iterate -s "<summary>" -e <fresh evidence>`.
4. Final review pass: `loop iterate -s "<summary>" -e <review evidence>
   --verdict approved --reviewer <id> --high 0 --medium 0 [--low <n>]`.
5. `loop complete -s "<summary>" -e <fresh final evidence>`, then `loop status`.
6. Ask "Would you like to run the test suite now?" with the proposed scope.
   No answer, dismissal or decline means not run.
7. Record it: `loop verify --result passed|failed|declined [-e <log>]`. A failure
   needs a new fix/review loop. Abort any time with `loop cancel`.

## Checklist

- Loop started before the first covered edit.
- Every iteration has its own fresh evidence file.
- Final iterate has `--verdict approved --reviewer <id> --high 0 --medium 0`.
- `loop complete` succeeded and `loop status` shows complete.
- Test question asked; outcome recorded with `loop verify` or reported not run.

## Pitfalls

- Treating the minimum iteration count as completion.
- Changing approach every pass without logging what failed.
- Gold-plating after the criteria pass.

## Troubleshooting

- Evidence rejected as stale or reused -> write a new file with current content.
- `complete` refused -> check the last verdict and HIGH/MEDIUM counts; re-review
  if work followed the approval.
- "Another loop mutation is running" -> wait; no state changed.
- `fix:` commit rejected -> add a regression test in the same diff.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "Small change, skip the loop." | Covered edits are hook-gated; the loop costs seconds. |
| "Self-review found nothing." | Only an independent reviewer verdict closes the loop. |
| "Run the suite to get evidence." | Use acceptance mapping, findings and non-test checks; ask after `complete`. |
| "Complete now, evidence later." | `complete` is the gate; evidence comes first. |

## References

- [Loop patterns](references/loop-patterns.md)
