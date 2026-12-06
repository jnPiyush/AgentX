---
name: karpathy-guidelines
description: 'Use when writing, reviewing or refactoring code to avoid common LLM coding mistakes: hidden assumptions, overcomplication, drive-by edits and vague success criteria.'
user-invocable: false
metadata:
  version: "1.0.0"
---

# Karpathy Guidelines

Four rules adapted under MIT from
[multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills),
based on [Andrej Karpathy's observations](https://x.com/karpathy/status/2015883857489522876).
Mandatory for every Frontier coding, refactor, review or pipeline task; only a
genuinely trivial change (one-line typo, obvious rename) is exempt.

## When to Use

- Writing, refactoring, reviewing or debugging code.
- Producing pipelines, IaC or any artifact that ships to production.

## Why This Is a Skill

Names the four mistakes LLMs repeat and makes them a pre-handoff check, so they
are caught before review instead of by it.

## Prerequisites

No prerequisites.

## Decision Guide

- Ambiguous request -> rule 1: state assumptions or ask.
- Urge to add options, layers or speculative error handling -> rule 2.
- Editing existing code -> rule 3: touch only what the request needs.
- Vague goal ("make it work") -> rule 4: restate it as a verifiable check.

## Core Rules

1. Think before coding: state assumptions; present competing interpretations
   instead of picking silently; say when a simpler approach exists; if unclear,
   stop and ask.
2. Simplicity first: no unrequested features, single-use abstractions,
   configurability or handling of impossible cases. Validate at boundaries only.
3. Surgical changes: do not improve adjacent code, comments or formatting; match
   existing style; mention unrelated dead code, do not delete it; remove only
   orphans your change created. Every changed line traces to the request.
4. Goal-driven execution: turn tasks into checks ("fix the bug" -> "a reproducing
   test fails, then passes"); plan as `step -> verify: check`.

## Workflow

1. Restate the request, assumptions and open questions.
2. Define success criteria as commands or observable outputs.
3. Make the smallest change that meets them.
4. Review the diff line by line against the request.
5. Run the Checklist; any "no" means loop again (the
   [iterative-loop](../iterative-loop/SKILL.md) gate enforces this).

## Checklist

- Assumptions stated and ambiguity surfaced, not guessed.
- Every changed line traces to the issue or user request.
- No unrequested abstraction, option or flag.
- Success criteria are verifiable.
- No unrelated code touched.

## Pitfalls

- `try/except: pass` "just in case".
- Refactoring or renaming unrelated code inside a bug or security fix.
- "Done" with no test, repro or command output.

## Troubleshooting

- Diff grew beyond the request -> move unrelated edits to a separate issue.
- Cannot state a success check -> the requirement is unclear; ask first.
- Reviewer flags scope creep -> revert the lines that do not trace to the request.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "I understand the intent." | State assumptions so wrong ones are cheap to fix. |
| "This abstraction may help later." | Inline first; abstract on the second real use. |
| "A rewrite will be cleaner." | Rewrites break call sites you did not read. |
| "Tests pass, so it is correct." | Re-read the request; tests prove only themselves. |
| "Unspecified, so I'll pick the safe option." | Silent picks are silent decisions; surface them. |
