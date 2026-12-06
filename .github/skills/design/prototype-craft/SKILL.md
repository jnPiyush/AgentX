---
name: prototype-craft
description: 'Craft polished HTML/CSS prototypes against the target DESIGN.md with tokens, type scale, elevation and motion; use when a UX deliverable needs visual polish beyond wireframes.'
metadata:
  version: "1.0.0"
---

# Prototype Craft

## When to Use
- An HTML/CSS prototype needs production-quality polish: palette, type scale, spacing, elevation, transitions.
- Choosing a conditional visual technique or motion recipe for a prototype.

## Why This Is a Skill
Encodes Frontier precedence: the target `DESIGN.md`, posture, accessibility and
anti-slop rules override example techniques; an Impeccable PASS does not prove
usability, originality or accessibility.

## Prerequisites
- Confirmed audience, primary tasks, brand direction and target `DESIGN.md`; inspect existing components first.
- A browser to judge rendered output.

## Decision Guide
- Simple flow -> static HTML; routing or durable state -> [working-prototype-app](../working-prototype-app/SKILL.md).
- Repeated operational tasks -> utility layouts; expressive layouts only when the product context supports them.
- Brand direction missing -> resolve it before inventing a visual system.

## Core Rules
- Techniques are conditional, not defaults: no glass, gradients, large card radii or viewport-scaled type on routine screens because an example shows them.
- Use target tokens; [prototype tokens](assets/prototype-tokens.css) are a foundation only when consistent with the target design.
- Defaults when `DESIGN.md` is silent: type ratio 1.25-1.333, line-height 1.5-1.75, 4/8px spacing grid, 150-300ms transitions, WCAG 2.1 AA.
- Delegated work MUST NOT start, reset, iterate or complete the parent-owned loop; return scoped evidence without changing its baseline or approval history.

## Workflow
1. Pick a layout from the user tasks; compare two justified alternatives.
2. Apply target tokens; read the matching reference before using a technique.
3. Implement loading, error, empty and success states with realistic or honest-placeholder content.
4. Render at desktop and mobile widths; check wrapping and keyboard operation.
5. Use [prototype audit](../prototype-audit/SKILL.md) for accessibility and visual evidence; recheck affected states after edits.

## Checklist
- [ ] Required flow states, desktop/mobile wrapping and keyboard operation checked
- [ ] No technique conflicts with `DESIGN.md` or [anti-slop](../anti-slop/SKILL.md) tells
- [ ] Unavailable checks reported honestly

## Pitfalls
- Lorem ipsum, buttons without hover/active/focus states, fixed pixel widths, contrast below 4.5:1.

## Troubleshooting
- No browser tooling -> return a source-reviewed draft stating that limit, not a polished-output certification.
- Technique hurts usability or accessibility -> remove it rather than waive the user need.

## References
- [Visual techniques](references/visual-techniques.md): palette, type, elevation, glass, cards, tables, forms, nav, stats.
- [Framework and layout](references/framework-layout.md): Tailwind or pure CSS, breakpoints, file layout.
- [Animation recipes](references/animation-recipes.md): transitions, stagger, reveal, shimmer, modals, reduced motion.
- [Prototype tokens](assets/prototype-tokens.css): spacing, type and elevation custom properties.
