---
description: 'Complete design-language, accessibility, performance, content and responsive audit recipes.'
---

# Prototype Audit Passes 0-4

MUST read before running these passes. Follow the root's evidence and three-cycle
loop contract. Repair owned source, not build output, and rerun affected checks.

## Pass 0: Design-language conformance (deterministic)

MUST read [Impeccable Integration](../../impeccable-integration/SKILL.md). Runs
before any LLM judgement.

Tool: the installed design-language bridge and target-local native engine with
verified version and SHA-256; never a downloading package shim. Missing bridge or
pin -> `DEGRADED`.

Status:
- `PASS`: complete execution, no primary findings; keep advisories.
- `FIXED`: findings fixed within three cycles and the re-scan passes.
- `BLOCKED`: complete scan with primary findings (raw status; waivers reviewed separately).
- `DEGRADED`: detector could not run; continue Frontier-only checks and record the
  reason verbatim. Not a pass: the 59 deterministic rules and 4 design-system
  conformance rules did not run.

Timeouts, malformed reports and incomplete coverage cannot be waived to PASS.
Record fallback checks actually executed, with evidence. Waivers go through the
[anti-slop](../../anti-slop/SKILL.md) Waiver Protocol, never `impeccable ignores` alone.

## Pass 1: Accessibility

Ground truth WCAG 2.1 AA. Tools: axe-core (CLI or Playwright), manual keyboard
pass, screen-reader smoke test.

Checks:
- axe-core `serious` + `critical` violations
- `alt` on `<img>` and meaningful `<svg role="img">`
- `aria-label` on icon-only buttons
- Progress/loading regions use `role="progressbar"` with `aria-valuenow/min/max`
- No `outline: none` without a `:focus-visible` replacement
- Modals trap focus
- Contrast >= 4.5:1 body, 3:1 large text
- Reduced-motion guard present and effective
- Skip link is the first focusable element

Fixes: missing alt -> derive from caption or filename, or mark decorative; icon
button -> `aria-label` from the action; `outline: none` -> `:focus-visible {
outline: 2px solid var(--focus-ring); outline-offset: 2px; }`; glass contrast ->
`@supports not (backdrop-filter: blur(1px))` solid fallback; target under 44 px ->
`min-height: 44px; min-width: 44px;`.

## Pass 2: Performance

Tools: Lighthouse (prefer CI), `npm run build` bundle stats.

Checks:
- Initial route bundle <= 250 KB gzip
- Lighthouse Performance >= 85 on the production preview
- No render-blocking custom font; `font-display: swap`
- Below-the-fold images `loading="lazy"`
- Heavy routes split with `React.lazy` + `Suspense`
- CLS = 0 on initial render

Fixes: barrel imports -> deep imports; lazy route -> `<Suspense
fallback={<Skeleton />}>`; lazy only below the fold; font flash -> `font-display:
swap` and preload the WOFF2.

## Pass 3: Content

Plain, specific copy; errors say what happened and what to do next.

Checks:
- No `Lorem ipsum`, `lorem`, `TODO`, `FIXME`, `xxx` or placeholder copy in shipped surfaces
- No broken internal `<a href>`
- Sequential heading outline (no skipped levels)
- Unique page title per route
- Form labels match field intent

Fixes: placeholder copy -> reviewed copy from `src/data/` or a content finding;
broken link -> canonical route or the 404 list for content review; duplicate
titles -> a `<Title>` component combining page and app name.

## Pass 4: Responsive layout

Breakpoints: 360, 640, 1024, 1440, 1920 px.

Checks:
- No horizontal scroll at any breakpoint (except explicit `overflow-x: auto` containers such as `<pre>`)
- Touch targets >= 44x44 on small breakpoints
- Navigation collapses (hamburger or stacked) below 640 px
- Tables wrap or scroll with a visible affordance below 1024 px

Fixes: `<pre>` -> `overflow-x: auto; max-width: 100%;`; images -> `max-width:
100%; height: auto;`; nav -> stacked or sheet pattern below 640 px; tables ->
`overflow-x: auto` wrapper with a scroll-hint shadow.
