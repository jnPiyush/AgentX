---
name: code-optimization
description: 'Rewrite working code into its simplest correct form with lower complexity and no dead code or needless abstraction. Use when asked to compress, minimize, simplify or make code more elegant.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-07-08"
  updated: "2026-07-08"
compatibility:
  frameworks: ["frontier", "copilot", "claude-code"]
---

# Code Optimization

## When to Use

- The user asks to compress, minimize, simplify, make elegant or reduce LOC.
- Post-implementation pass on verbose, over-nested or over-abstracted code.
- Not for: doubtful correctness (fix first), hot-path performance tuning, or
  public API surfaces others depend on.

## Why This Is a Skill

Sets the guardrails for shrinking code: complexity, not line count, is the target,
and boundary validation, tests and public API shape are never traded for lines.

## Prerequisites

No prerequisites.

## Decision Guide

- Presentation slop (comment rot, filler, dead code) -> [scrub](../scrub/SKILL.md) first.
- Already minimal and clear -> stop.
- Single-use wrapper or interface -> inline it unless it is a test seam or public API.
- Long if/elif chain mapping key to value -> lookup dispatch.
- Pure collection transform -> map/filter/comprehension; keep loops with side effects.

## Core Rules

- Keep boundary validation, edge and failure-path behavior, "why" comments, tests
  and public signatures. Removing any of them is a defect, not an optimization.
- Keep a transformation only if the result is shorter AND at least as clear.
- No nested ternaries, single-letter names, clever bit tricks, or one ~100-column
  line doing several things.
- Report before/after cyclomatic complexity and LOC; reject a change that lowers
  LOC but raises complexity.

## Workflow

1. Draft: restate the behavior contract (inputs, outputs, side effects, pinning tests).
2. Optimize: one transformation at a time (guard clauses, collapse single-use
   temps, native idioms, merge duplicate branches, delete provably dead code).
3. Verify: check the diff against the contract; same outputs on edge and failure
   cases, same public API. Revert any transformation that fails.
4. Report the metrics.

## Checklist

- Behavior unchanged, including edge and failure paths.
- Complexity and redundancy are lower.
- Boundary validation, tests and public API are intact.
- A second reader can follow the result.

## Pitfalls

- Collapsing a real seam (test boundary, public API) to inline it.
- Deleting or weakening a test so the code looks simpler.

## Troubleshooting

- Cannot restate the contract -> stop and characterize the behavior first.
- A caller breaks -> revert that transformation and keep the seam.
- Reviewer finds it harder to read -> restore the clearer version.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "Fewer lines is always better." | Fewer branches is better; six clear lines beat three cryptic ones. |
| "The caller validates input." | At a system boundary you cannot trust the caller. |
| "One clever regex replaces it all." | Pick the version the next reader can debug. |
| "Strip the comments." | Keep why-comments; drop only what-comments. |
