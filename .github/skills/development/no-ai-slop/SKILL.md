---
name: "no-ai-slop"
description: "Edit prose to remove formulaic AI-sounding patterns while keeping the writer's voice, or detect named patterns. Use when a user asks to de-slop, audit, or sharpen a draft."
user-invocable: true
argument-hint: "[draft or detect: <draft>]"
metadata:
  author: "Frontier; adapted from Peter Yang"
  version: "1.1.0"
  created: "2026-08-30"
  updated: "2026-08-30"
compatibility:
  agents: ["agent-x", "product-manager", "engineer", "reviewer", "consulting-research"]
  frameworks: ["frontier", "copilot", "claude-code"]
  output-formats: ["markdown", "text"]
---

<!--
Source: https://github.com/petergyang/no-ai-slop
Source commit: d30eddb9e04562234f2070b5ee63ca4649d9a05e (MIT).
Copyright (c) 2026 Peter Yang. See references/LICENSE.txt and repository NOTICE.
Frontier changes: ASCII examples, progressive disclosure, Frontier routing boundaries,
failure handling, and skill-quality rubric sections.
-->

# No AI Slop

## When to Use

- A user supplies a draft (article, memo, post, report, email, docs) and wants it
  clearer or less AI-sounding, or wants named slop patterns reported as evidence.
- Scope: general prose, including product UI strings.
- Use `design/anti-slop` for visual design tells.
- Use `development/scrub` for generated code hygiene.

## Why This Is a Skill

Models tend to normalize every draft toward one polished voice. This skill fixes a
contract: named observable patterns, voice preservation, no invention, no
authorship claims, and a repeatable eval in `references/eval.md`.

## Prerequisites

No prerequisites. The user must supply the draft; if audience, format, or intended
reader action would change the edit, ask one focused question first.

## Decision Guide

- No draft -> ask for it; never invent a sample.
- Detect/audit/scan -> quote named findings; do not rewrite or score.
- Edit/rewrite/sharpen, or mode unclear -> Edit with the minimum effective edit.

## Core Rules

1. Preserve meaning and voice: vocabulary, cadence, bluntness, humor, real
   uncertainty, digressions, polish level. Keep distinctive lines that work.
2. Make the minimum effective edit; never rewrite for uniformity.
3. Invent nothing: no claims, examples, numbers, quotes, sources, or certainty.
4. Never infer authorship. Detect reports text patterns only, never who wrote it.
5. Named patterns: binary contrast, throat clearing, faux insight, colon reveal,
   superficial -ing analysis, importance puffery, interpretive metadiscourse,
   weasel attribution, fake-strong verb, synonym cycling, negative listing,
   dramatic fragmentation, robotic rhythm, rhetorical setup, fake-profound
   kicker, summary recap, formatting decoration, dash dependency.
6. Words like `delve`, `leverage`, `robust`, `just`, `at its core`, `in order to`
   are review signals, not blind replacements; keep them when precise, quoted,
   domain language, or part of the writer's voice.

## Workflow

1. Read the whole draft; note the core point and three to five voice signals.
2. Detect: list `- <Pattern>: "<exact quote>" -> <direction>` under `Findings`.
   If none appear, say so; never manufacture a finding.
3. Edit: apply minimum changes, keep every factual claim and voice signal.
4. Check against [the evaluation checklist](references/eval.md); fix failures.
5. Return the complete edited draft, then a short `What changed` list.

## Checklist

- [ ] Point, facts, and voice are recognizably the writer's.
- [ ] Only named, observable patterns were changed or reported.
- [ ] Eval checklist passes; Edit returns full draft plus `What changed`.
- [ ] Detect quotes evidence and makes no authorship claim.

## Pitfalls

- Treating every fragment, hedge, or informal phrase as an error.
- Swapping precise domain terms for simpler, less accurate words.
- Returning only a diff when the user needs a publishable draft.

## Troubleshooting

- Unclear meaning: quote the passage and ask one focused question.
- Unsupported attribution: keep it flagged and request a source.
- Explicit user tone instruction beats this catalogue.
- Sensitive content: edit language only; add no legal, medical, or financial advice.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "A full rewrite sounds more polished." | It erases voice; make the minimum effective edit. |
| "Short and punchy sounds human." | Stacked fragments are a slop pattern too. |
| "A detector can prove authorship." | Quote patterns; never claim who wrote it. |

## References

- [Evaluation checklist](references/eval.md)
- [Upstream MIT license](references/LICENSE.txt)
