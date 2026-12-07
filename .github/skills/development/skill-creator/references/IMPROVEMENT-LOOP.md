---
name: improvement-loop
description: Scoring loop that iterates agent output until score-output.ps1 reports Medium-High.
---

# Improvement Loop Reference

Quantitative scoring on top of the quality loop: iterate until the deliverable reaches
Medium-High (70%+).

## Steps
1. Produce the deliverable (PRD, ADR/Spec, code).
2. Score: `pwsh scripts/score-output.ps1 -Role engineer|architect|pm [-IssueNumber <n>]`.
   Exit 0 at >= 70%, else 1.
3. Below 70%: fix the highest-point failing check, rescore; max 5 iterations.
4. Fix all HIGH and MEDIUM review findings and rescore once more.
5. Close through the loop CLI: final `loop iterate ... --verdict approved --reviewer <id>
   --high 0 --medium 0` from an independent reviewer, then
   `.frontier/runtime/frontier.ps1 loop complete -s "<summary>" -e <evidence>`.

The `engineer` role runs `npm test` and `npm run lint`; run it only outside a quality
loop or after the user approves the test run.

## Checks (as implemented in scripts/score-output.ps1)

| Role (max) | Check: points |
|------------|---------------|
| engineer (45) | Tests pass (`npm test`): 10; test-to-source file ratio >= 50%: 10 (>= 30%: 5); `npm run lint` clean: 5 (warnings: 2); no hardcoded secrets: 5; no SQL string interpolation: 5; `.md` changed in `HEAD~3` diff: 3; no TODO/FIXME: 2 |
| architect (40) | `docs/artifacts/adr/ADR-<id>*.md` exists: 3; 3+ `Option` headings: 5; a mermaid fence: 5; no code fences (csharp, python, typescript, javascript, bash, shell, sql, json, yaml): 5; 2+ URLs: 3; `[Confidence:` marker: 3; `docs/artifacts/specs/SPEC-<id>*.md` H2s Overview, Goals, Architecture, Component, Data Model, API, Security, Performance, Error, Monitor, Test, Migration, Open Questions: 1 each (13); AI-first assessment: 3 |
| pm (33) | `docs/artifacts/prd/PRD-<id>*.md` exists: 3; H2s Problem Statement, Target Users, Goals, Requirements, User Stories, User Flows, Dependencies, Risks, Timeline, Out of Scope, Open Questions, Appendix: 1 each (12); Research Summary with 3+ URLs: 5; 3+ "As a ... I want ... So that" stories with acceptance criteria: 5; 3+ `#NNN` issue refs: 5; GenAI Requirements when AI context present: 3 |

## Tiers

| Tier | Percentage | Gate |
|------|-----------|------|
| High | 90-100% | PASS |
| Medium-High | 70-89% | PASS |
| Medium | 50-69% | FAIL - iterate |
| Low | 25-49% | FAIL - iterate |
| Invalid | 0-24% | FAIL - iterate |
