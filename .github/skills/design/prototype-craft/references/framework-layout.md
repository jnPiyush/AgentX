---
description: 'Conditional framework, responsive layout and file structure recipes for prototypes.'
---

# Framework and Layout Recipes

MUST read when choosing framework, breakpoints, file layout or screen archetype.
Apply only choices supported by target `DESIGN.md`, product posture, WCAG 2.1 AA
and [anti-slop](../../anti-slop/SKILL.md). Examples do not authorize network use,
default fonts, viewport-scaled type, decorative heroes, fabricated testimonials or
metrics. Use approved dependencies and honest placeholders.

## CSS framework

- Tailwind (preferred): for prototypes, `<script src="https://cdn.tailwindcss.com"></script>`
  when network use is approved, with brand tokens in `tailwind.config = { theme: { extend: { colors: {...} } } }`.
- Pure CSS (fallback): custom properties for theming, BEM naming, one file ordered
  reset -> variables -> base -> layout -> components -> utilities.

## Responsive strategy

| Width | Target | Columns | Approach |
|-------|--------|---------|----------|
| < 640px | Mobile | 1-2 | Stack, bottom nav, 44px+ touch targets |
| 640-1024px | Tablet | 2-3 | Sidebar collapses, grid adapts |
| > 1024px | Desktop | 3-4+ | Full layout, fixed sidebar |

Cards: CSS Grid `repeat(auto-fit, minmax(...))`; `clamp()` for fluid spacing.

## File structure

```text
docs/ux/prototypes/
  index.html
  styles/   variables.css, base.css, components.css, layout.css, utilities.css
  scripts/  main.js (modals, tabs, forms)
  assets/icons/  SVG (inline preferred)
```

A single HTML file with embedded styles is fine for quick prototypes.

## Archetype starting points

- Dashboard / data-heavy: grid layout, stat cards, data tables.
- Form / wizard: multi-step with progress, validation states, success feedback.
- Landing / marketing: hero, feature grid, proof, CTA (real proof only).
- Settings / admin: sidebar nav, tabbed panels, toggles.
- Mobile-first app: bottom nav, card content, swipe patterns.
