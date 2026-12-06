---
name: code-review
description: 'Use when reviewing implementation changes for correctness, evidence and release risk with the repository exact-scope rubric and native verification commands.'
user-invocable: false
metadata:
  version: '2.2.0'
---

# Code Review

## When to Use

- Code, config, infra, migration or automation changes that can alter behavior.
- Docs-only work: verify claims, links and instruction behavior; no code score.
- Exploit hunting goes to the security-review specialist.

## Why This Is a Skill

Turns review into an evidence-first release gate: exact scope by file hash, the
repository rubric and executed non-test checks, not style comments.

## Prerequisites

Issue or requirement, accepted design, changed files, and the repository's real
build, lint and security commands.

## Decision Guide

- Prose only -> verify claims and references; changed prompts/instructions also
  need task-evaluation evidence and token measurements.
- Exploitable-security request -> security review path first.
- Behavior changed -> review implementation, tests, config and operator surfaces.
- Hashes changed after review -> recapture scope and rescore.

## Core Rules

- Review exact final hashes, not memory; evidence comes from executed commands or
  inspected code paths.
- Use stack-specific rules; no generic C# checklist on Python, TypeScript,
  PowerShell or infra changes.
- One verified HIGH or MEDIUM blocks approval regardless of score.
- Never fabricate approval, score, reviewer strength or timestamp freshness.
- Cosmetic lint/style findings are LOW and non-blocking: report them and ask the
  owner before cleanup; never auto-format or make cleanup a Done Criterion.
- Do not run or delegate test or coverage suites during review, including via
  pre-review scripts. Recommend a scope; the owning agent asks after the loop
  (`.github/AGENT-PROTOCOL.md` section 1). Approval is not test certification.

## Workflow

1. Verify the issue, acceptance criteria and approved design.
2. Read the whole surface: code, tests, config, migrations, scripts, docs.
3. Run relevant non-test checks; use [run-checklist.ps1](scripts/run-checklist.ps1)
   only when it fits the stack.
4. Capture scope: `pwsh scripts/score-code-quality.ps1 -Mode Scope -Json`.
5. Score against [code-quality.md](../../../../evaluation/rubrics/code-quality.md).
6. Approve only if the report matches current hashes and no HIGH or MEDIUM remains.

## Checklist

- Every in-scope acceptance criterion is accounted for.
- Bug fixes include a reproduction or precise failing case.
- Negative, boundary and regression cases cover changed behavior.
- No broad swallow, default-allow or default-success path hides failure.
- Duplicate logic, AI slop and decorative abstraction are called out.
- Performance or model-cost changes use cost per verified outcome.

## Pitfalls

- Reviewing a line quota instead of the whole executed path.

## Troubleshooting

- Hash mismatch -> recapture scope and rerun the review.
- Placeholder evidence (`TODO`, bare `untested`) -> give concrete non-test
  evidence and the deferred test scope.
- Future timestamp -> fix the review record.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "CI passed, so approve." | Automation is evidence, not a reading of the change. |
| "I need three findings." | Zero findings is valid with strong evidence. |
| "Only config, test or script work." | Those surfaces ship outages too. |
| "Refresh the timestamp, reuse the score." | Every code change needs fresh hashes and evidence. |

## References

- [Pre-review automation](references/pre-review-automation.md)
- [Review workflow](references/review-tools-workflow.md)
- [Security audit reference](references/security-audit-compliance.md)
