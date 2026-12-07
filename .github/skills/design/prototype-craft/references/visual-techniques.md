---
description: 'Conditional palette, typography, elevation, motion and component recipes for prototype craft.'
---

# Visual Techniques and Component Patterns

MUST read before applying these techniques. The target `DESIGN.md`, product
posture, WCAG 2.1 AA and [anti-slop](../../anti-slop/SKILL.md) override every
example. Fonts, viewport scaling, glass, gradients and 12-16px card radii are
demonstrations, not defaults or exceptions to target rules. Reject conflicting
techniques; do not waive user needs. Motion must honor reduced motion and keep
keyboard/focus behavior.

## Token foundation

```css
:root {
  /* Primary tints/shades and neutral scale share one hue */
  --color-primary-50: hsl(220, 90%, 96%); --color-primary-500: hsl(220, 80%, 50%); --color-primary-700: hsl(220, 75%, 35%);
  --color-neutral-50: hsl(220, 10%, 97%); --color-neutral-500: hsl(220, 10%, 50%); --color-neutral-900: hsl(220, 10%, 10%);
  --color-success: hsl(145, 65%, 42%); --color-warning: hsl(38, 95%, 50%); --color-error: hsl(0, 75%, 55%);

  --font-sans: system-ui, -apple-system, sans-serif;
  --font-mono: ui-monospace, monospace;
  /* 1.25 major-third scale */
  --text-sm: 0.8rem; --text-base: 1rem; --text-lg: 1.25rem; --text-xl: 1.563rem; --text-2xl: 1.953rem; --text-3xl: 2.441rem;

  --shadow-sm: 0 1px 2px rgba(0, 0, 0, 0.05);
  --shadow-md: 0 4px 6px -1px rgba(0, 0, 0, 0.07), 0 2px 4px -2px rgba(0, 0, 0, 0.05);
  --shadow-lg: 0 10px 15px -3px rgba(0, 0, 0, 0.08), 0 4px 6px -4px rgba(0, 0, 0, 0.04);

  --ease-out: cubic-bezier(0.33, 1, 0.68, 1);
  --duration-fast: 150ms; --duration-normal: 250ms; --duration-slow: 350ms;
}

button, a, input, select, textarea, [role="button"] {
  transition: background-color var(--duration-fast) var(--ease-out), box-shadow var(--duration-fast) var(--ease-out), transform var(--duration-fast) var(--ease-out);
}

/* Conditional: only where DESIGN.md allows glass; needs a solid fallback for contrast */
.card-glass { background: rgba(255, 255, 255, 0.7); backdrop-filter: blur(12px); border: 1px solid rgba(255, 255, 255, 0.3); }
@supports not (backdrop-filter: blur(1px)) { .card-glass { background: #fff; } }
```

## Component patterns

- Card: border OR shadow, not both; padding 24px (16px compact); image with
  `aspect-ratio` and `object-fit`; hover raises shadow.
- Data table: sticky header with bottom border; cell padding 12px 16px; sortable
  columns with indicators; row hover; optional zebra rows.
- Form input: radius 8px; 2px offset focus ring in primary; error = red border +
  inline message; label above input, never placeholder-as-label; helper text below.
- Navigation: sticky header; active = bold + underline or pill; mobile hamburger
  with slide-in panel or bottom sheet; breadcrumbs for deep hierarchy.
- Dashboard stat: icon + metric + label + trend; 2 columns mobile, 4 desktop;
  optional sparkline or progress bar; real or honestly placeholdered values.
