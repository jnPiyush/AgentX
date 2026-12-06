---
name: "prd"
description: 'Shared conventions for concrete, testable Product Requirements Documents; use when writing, reviewing, extending or consuming a PRD as PM, Architect, UX, Data Scientist or Engineer.'
user-invocable: false
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-04-21"
  updated: "2026-04-21"
---

# Product Requirements Document (PRD)

## When to Use
- Authoring or amending a PRD (Product Manager).
- Reading a PRD to design, plan AI work, implement a story, or review quality.

## Why This Is a Skill
Lets any role check what a ready PRD looks like without loading the PM agent. Section
structure lives in `PRD-TEMPLATE.md`; the PM agent owns the authoring workflow.

## Prerequisites
No prerequisites.

## Decision Guide
- Authoring -> pass the discovery gate, fill `PRD-TEMPLATE.md`, apply the rules below.
- Decomposing into Epics/Features/Stories/PBIs -> read the PBI examples first.
- PRD carries `needs:ai` -> complete the product-facing AI contract.
- Consuming a PRD that fails the checklist -> push back through clarification; never invent the missing requirement.

## Core Rules
- Discovery gate: ask at least 2 clarifying questions (problem, success metric, constraints, persona, stack) and wait, or record each unknown as `TBD` and list it as an Open Question in section 11.
- Never hallucinate constraints; an unstated stack is `TBD`.
- Intent preservation: constraints must not contradict the stated technology intent (an "AI agent" request is not downgraded to rule-based).
- Every requirement is rewritable as a test: a number, rubric or named standard (for example "200ms p95 on 10k records"), never "fast", "intuitive" or "modern".
- Research Summary cites sources; every Feature states Non-Goals; a global Out of Scope section is required.
- Each PBI names persona, problem, outcome, scope, non-goals, Given/When/Then AC, verification evidence, dependencies and priority rationale.
- `needs:ai` contract: primary AI job, grounding sources, tool/action boundaries, response contract, fallback, human review trigger, quality threshold with eval dataset path.

## Workflow
1. Run the discovery gate.
2. Fill the template sections, citing research.
3. Rewrite every vague requirement as testable.
4. Add Non-Goals, Out of Scope and Open Questions.
5. Decompose into backlog items and self-check with the checklist before Architect handoff.

## Checklist
- [ ] Specific problem statement; at least one numeric success metric.
- [ ] Every P0 requirement has testable AC; Non-Goals explicit.
- [ ] AI contract complete if AI-bearing; no constraint contradicts user intent.
- [ ] Open Questions listed rather than assumed.

## Pitfalls
- PBIs that only say "build X" or "make Z better" with no measurable AC.

## Troubleshooting
- Stakeholder cannot give a number -> record `TBD` plus an Open Question; do not guess.
- Downstream agent finds a gap -> route it back to the PM, not around it.

## References
- [references/requirements-quality.md](references/requirements-quality.md) - vague vs concrete, anti-patterns
- [references/pbi-examples.md](references/pbi-examples.md) - backlog item examples
- [references/worked-example.md](references/worked-example.md) - end-to-end filled PRD
