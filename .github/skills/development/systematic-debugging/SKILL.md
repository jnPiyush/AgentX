---
name: systematic-debugging
description: 'Root-cause discipline for stalled bug fixes. Use when two or more fixes have failed, the symptom keeps moving, or a test keeps failing for different reasons.'
metadata:
  version: "1.0.0"
---

# Systematic Debugging

## When to Use

- Two or more fixes for one bug did not hold, or the failure changes each attempt.
- A non-trivial `type:bug` (multi-file or crossing a module boundary).
- A Reviewer issued `CHANGES REQUESTED` twice on the same defect, or a flaky test
  will not stabilize after two retries.
- Skip for one-line obvious typos or fully understood mechanical fixes.

## Why This Is a Skill

It imposes a fixed phase order, a three-failed-hypotheses stop rule, and Frontier
escalation and recording duties that guess-and-fix loops skip.

## Prerequisites

A reproduction or failing test, plus access to logs, stack traces, and git history.

## Decision Guide

- Cannot reproduce -> do not fix; get a repro or label the issue `needs:repro`.
- Flaky repro -> treat the flakiness as the bug first.
- Three hypotheses failed -> stop; ask whether the architecture is wrong.
- Fix needs scope beyond Engineer -> escalate to Architect or open a `type:spike`.
- Third-party bug -> pin the version, file upstream, document a dated workaround.

## Core Rules

- Run phases in order: root cause -> pattern analysis -> hypothesis test ->
  implementation. Never jump from symptom to fix.
- Leave root cause only with one sentence: "The bug happens because X, evidenced by Y."
- Predict the outcome before each change; a wrong prediction returns you to root
  cause with the new evidence, not to another patch.
- Architecture smells (same data mutated in 3+ places, mocks contradicting
  production, invisible special cases) mean escalate, not a fourth fix.
- A recurring pattern gets a follow-up issue, not a wider current change.

## Workflow

1. Root cause: reproduce deterministically, capture the exact error and
   last-known-good commit, read the real code path, test each earlier assumption.
2. Pattern: search git log and issues for prior cases, the same pattern elsewhere,
   boundaries (I/O, concurrency, encoding, locale, timezone), recent changes.
3. Hypothesis: one specific hypothesis, smallest change, run the verification and
   read its exit code and output.
4. Implement only the validated change with a test that fails without it.
5. Record root cause, pattern, and validated hypothesis in the issue close comment
   or learning capture.

## Checklist

- [ ] Reproduction or failing test exists; root cause stated with evidence.
- [ ] Pattern analysis done or skipped with a reason.
- [ ] Fix is the minimum change; verification command was run.
- [ ] Earlier failed attempts and why they failed are recorded.

## Pitfalls

- Wrapping the error in try/catch; suppression hides the bug.
- Reverting without root cause, which discards evidence.

## Troubleshooting

- Symptom moves after each fix: you are in the wrong subsystem; widen phase 1.
- "Works locally": verify the environment difference is the actual cause.
- Test passes only with mocks: compare mock behavior with production.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "One more small change might work." | Repeated failures prove your model is wrong; investigate. |
| "The stack trace points at this line." | It points at the symptom; the cause is often upstream state. |
| "It must be the environment." | That is a hypothesis; verify it. |
