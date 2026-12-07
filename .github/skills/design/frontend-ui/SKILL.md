---
name: "frontend-ui"
description: 'Build HTML5, CSS3 and Tailwind frontends with semantic structure, WCAG 2.1 AA and performance defaults; use when creating responsive layouts, accessible forms or common UI patterns.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
compatibility:
 languages: ["html", "css", "javascript"]
 frameworks: ["tailwind", "bootstrap"]
 platforms: ["windows", "linux", "macos"]
---

# Frontend/UI Development

## When to Use
- Building responsive HTML/CSS or Tailwind layouts, accessible forms or common UI patterns.
- Fixing frontend accessibility or loading-performance issues.

## Why This Is a Skill
Sets the baseline frontend rules that Frontier prototype audits check, and points
to the Tailwind, accessibility, image and form recipes in references.

## Prerequisites
- Node.js for the Tailwind build.

## Decision Guide
- Visual direction undecided -> [design-system-reasoning](../design-system-reasoning/SKILL.md) first.
- Prototype polish -> [prototype-craft](../prototype-craft/SKILL.md); routing or persisted state -> [working-prototype-app](../working-prototype-app/SKILL.md).
- Modal -> native `<dialog>` with focus trap; nav menu -> `<nav>` with `aria-expanded`.

## Core Rules
- Every page has `<meta name="viewport" content="width=device-width, initial-scale=1.0">`.
- Mobile-first; semantic landmarks (`nav`, `main`, `article`, `aside`) over divs.
- WCAG 2.1 AA: 4.5:1 text contrast, visible focus, `alt` on images, full keyboard operation.
- No inline styles; Tailwind utilities or external CSS on a 4px spacing scale.
- Every component handles empty, loading, error, success and disabled states.

## Workflow
1. Structure the page with semantic landmarks and the viewport meta.
2. Configure Tailwind `content` globs to cover every template file.
3. Build components with all states and keyboard support.
4. Run axe-core and a keyboard pass; fix contrast, labels and focus.
5. Defer scripts and lazy-load below-the-fold images.

## Checklist
- [ ] Viewport meta, landmarks and a sequential heading outline
- [ ] axe-core clean at serious/critical; keyboard reachable
- [ ] All component states present; no inline styles

## Pitfalls
- Desktop-first layouts, fixed pixel widths and missing focus indicators.

## Troubleshooting
- Tailwind classes not applying -> template paths missing from `content` in `tailwind.config.js`.
- Layout breaks on mobile -> check at small breakpoints first and remove fixed widths.

## References
- [Tailwind, accessibility and CSS](references/tailwind-a11y-css.md)
- [Images, forms and layouts](references/images-forms-layouts.md)
