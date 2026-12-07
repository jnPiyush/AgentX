---
name: "anti-slop"
description: 'Named blacklist of AI design tells (T1-T10) plus the honest-placeholders rule for generated UI; use when reviewing emitted HTML/CSS or running prototype-audit Pass 9.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-02-04"
  updated: "2026-08-27"
compatibility:
  agents: ["ux-designer", "engineer", "reviewer", "prototype-auditor"]
  frameworks: ["html-css", "tailwind", "react", "vue"]
  output-formats: ["markdown"]
---

<!-- Source: anti-slop blacklist and honest-placeholders rule adapted from
  alchaincyf/huashu-design via nexu-io/open-design (Apache-2.0). See NOTICE. -->

# Anti-Slop

## When to Use
- After UX Designer or Engineer emits HTML/CSS, a marketing page, dashboard or component library.
- Prototype-audit Pass 9, a Reviewer visual pass, or feedback that the UI feels generic or AI-made.

## Why This Is a Skill
Frontier's fixed tell IDs, their ownership split with the Impeccable detector,
honest-placeholder patterns and the authoritative waiver protocol are project contracts.

## Prerequisites
- A rendered page or screenshot and the Pass 0 status from [prototype-audit](../prototype-audit/SKILL.md).

## Decision Guide
- Pass 0 ran (PASS or BLOCKED) -> check only the Frontier-retained tells T2, T3, T8, T10 plus honest placeholders.
- Pass 0 DEGRADED -> check the full T1-T10 list; nothing deterministic covered them.
- Brand spec exists -> judge against its prohibited patterns, not generic taste.

## Core Rules
Each tell is a P0 finding until removed or waived. Delegated to the [Impeccable detector](../impeccable-integration/SKILL.md): T1, T4, T5, T7, T9 (deterministic rules), T6 (judgement critique). Frontier-owned: T2, T3, T8, T10.
- T1 purple-teal-pink gradient hero -> one accent from the chosen direction on one element; neutral background.
- T2 generic system emoji as iconography -> one deliberate icon set (Lucide, Phosphor, Tabler or project SVG) at one stroke weight.
- T3 fake metrics or invented testimonials -> a cited real value or an honest placeholder.
- T4 hand-drawn cartoon humans -> no illustration, a product screenshot or a typographic treatment.
- T5 rounded-2xl everything -> a radius scale applied per component class.
- T6 glassmorphism on text surfaces -> glass only on overlays and floating nav, with a solid `@supports not (backdrop-filter: blur(1px))` fallback.
- T7 aurora background blobs -> solid background or one static gradient, no motion.
- T8 unearned trust badges or award rows -> remove until real placements exist.
- T9 AI-voiced microcopy (exclamations, "in seconds", em-dash chains) -> sentence case; errors say what happened and what to do next.
- T10 emoji-prefixed headings -> drop the emoji or use a deliberate icon.

Honest placeholders: all unsourced data MUST be `--`, a labeled grey block (`[metric pending]`, `[user name]`, `[product logo]`) or a real value with a reviewable footnote source. Never invented numbers, AI-generated names, stock avatars or "Acme Inc" logo walls.

Waiver Protocol (authoritative, including Impeccable findings): keep a tell only when a real-source brand spec mandates it, accessibility still passes, and the waiver (rule id, rationale, authorizing citation) is in `docs/artifacts/reviews/PROTOTYPE-AUDIT-<issue>.md`. Never put waivers in the target root `DESIGN.md` (`/impeccable document` regenerates it); durable project anti-patterns belong in Section 9 of the `DESIGN-SYSTEM-TEMPLATE.md` design system. `impeccable ignores` or `impeccable-disable` may only mirror an existing Frontier waiver, cited in `--reason`.

## Workflow
1. Open the page, take a screenshot and read the Pass 0 status.
2. Check the tells chosen by the Decision Guide; each hit is one finding with symptom and replacement.
3. Classify every number, name, logo, testimonial, avatar and metric as cited, `--`, grey block or invented; each invented item is one finding.
4. Zero findings to pass; P0 blocks emit. Record under Pass 9 of the prototype-audit report.

## Checklist
- [ ] Pass 0 status checked before choosing tells; T2, T3, T8, T10 checked explicitly.
- [ ] Every number, name and logo classified.
- [ ] Findings record symptom and replacement; waivers live in the audit report with citations.
- [ ] No Impeccable ignore without a matching Frontier waiver.

## Pitfalls
- Dropping delegated tells from the check list: they are the DEGRADED fallback.
- Re-litigating deterministic visual tells in Pass 9 when Pass 0 ran.

## Troubleshooting
- A rule that is always waived -> a `DESIGN.md` bug; fix the design language instead of accumulating ignores.
- No positive target to replace a tell -> pick a direction from [visual directions](../design-system-reasoning/references/visual-directions.md).
