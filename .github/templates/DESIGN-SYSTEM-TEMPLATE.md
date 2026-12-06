<!-- Inputs: {project_name}, {date}, {primary_direction} -->
<!--
Source: Nine-section DESIGN.md schema adapted from
  VoltAgent/awesome-design-md (https://github.com/VoltAgent/awesome-design-md)
  via nexu-io/open-design (https://github.com/nexu-io/open-design), Apache-2.0.
  See repository NOTICE for full attribution.
-->

# DESIGN.md -- {project_name}

> Single source of truth for visual language; consumed by UX Designer, Engineer, Reviewer and prototype-auditor agents.

Date: {date}
Primary direction: {primary_direction}  <!-- one of the five visual directions -->

## 1. Brand

```mermaid
mindmap
  root(("{project_name}"))
    V["Voice: {calm, technical, evidence-led}"]
    A["Audience: {platform engineers}"]
    C["Constraints: {no playful illustration; WCAG AA}"]
```

Brand spec (if extracted): `docs/ux/brand-spec-{id}.md`

## 2. Color

OKLch where possible, sRGB hex fallback. No invented values. Token layers: components consume semantic tokens only, never raw values.

```mermaid
flowchart LR
    subgraph Raw["Raw values"]
        R1["oklch / hex"]
    end
    subgraph Semantic["Semantic tokens"]
        S1["--bg / --surface"]
        S2["--text / --text-muted"]
        S3["--accent / --focus-ring"]
        S4["--success / --warning / --danger"]
    end
    subgraph Comp["Components"]
        C1["Button"]
        C2["Card"]
        C3["Toast"]
    end
    R1 --> S1 & S2 & S3 & S4
    S3 --> C1
    S1 --> C2
    S4 --> C3
```

| Token | Light | Dark | Usage |
|-------|-------|------|-------|
| `--bg` | oklch(98% 0.005 250) | oklch(14% 0.01 250) | Page background |
| `--surface` | oklch(96% 0.008 250) | oklch(18% 0.012 250) | Cards, panels |
| `--text` | oklch(20% 0.02 260) | oklch(94% 0.01 250) | Body text |
| `--text-muted` | oklch(48% 0.02 260) | oklch(70% 0.01 250) | Secondary text |
| `--border` | oklch(88% 0.01 250) | oklch(28% 0.01 250) | Hairlines |
| `--accent` | <project value> | <project value> | One accent, sparingly |
| `--focus-ring` | oklch(60% 0.18 250) | oklch(70% 0.18 250) | `:focus-visible` |
| `--success` | oklch(60% 0.15 145) | oklch(70% 0.15 145) | Confirm states only |
| `--warning` | oklch(72% 0.16 75) | oklch(78% 0.16 75) | Caution states only |
| `--danger` | oklch(58% 0.20 25) | oklch(68% 0.20 25) | Destructive states only |

Contrast minima: 4.5:1 body, 3:1 large text, 3:1 non-text UI.

## 3. Typography

One display, one text, one mono family; no third face.

- Display / Text / Mono: <family, weights>; fallbacks `ui-sans-serif, system-ui` / `ui-monospace, SFMono-Regular`
- Scale (rem, 16px base; size/line): -1 0.75/1.1 caption, 0 0.875/1.45 UI, 1 1.0/1.5 body, 2 1.25/1.4 H4, 3 1.5/1.3 H3, 4 2.0/1.2 H2, 5 2.75/1.15 H1, 6 3.75/1.05 display
- Banned: <e.g. Inter as display face for editorial brands; emoji as icons; mixed smart and straight quotes>

## 4. Spacing

4px base. `--space-0..--space-10` = 0, 2, 4, 8, 12, 16, 24, 32, 48, 64, 96. No arbitrary pixel values; add a token instead.

## 5. Layout

Container <e.g. 1200px>; density comfortable or compact, one per surface. Breakpoints: `sm 640`, `md 768`, `lg 1024`, `xl 1280`, `2xl 1536`.

```mermaid
flowchart LR
    M["Mobile under 768<br/>4 cols, 16px gutter"] -->|md 768| T["Tablet 768-1023<br/>8 cols"]
    T -->|lg 1024| D["Desktop 1024+<br/>12 cols, 24px gutter"]
```

## 6. Components

Name variants and the default; no variants the product does not need.

| Component | Variants | Default | Notes |
|-----------|----------|---------|-------|
| Button | primary, secondary, ghost, danger | primary | Min height 40px; 44px on touch |
| Input | text, password, search, number | text | Label above; no placeholder-as-label |
| Card | flat, outlined | outlined | No drop shadows below `--elevation-1` |
| Dialog | modal, drawer | modal | Focus trap; ESC and backdrop close |
| Toast | info, success, warning, error | info | Auto-dismiss only info/success |

Interactive states every component must style:

```mermaid
stateDiagram-v2
    state "Default" as Rest
    [*] --> Rest
    Rest --> Hover
    Hover --> Active: press
    Rest --> Focus: keyboard
    Focus --> Active
    Active --> Loading: async
    Loading --> Rest
    Loading --> Error
    Rest --> Disabled
```

## 7. Motion

- `--motion-fast 120ms`, `--motion-base 200ms`, `--motion-slow 320ms`; `--ease-standard cubic-bezier(0.2, 0, 0, 1)`.
- `prefers-reduced-motion: reduce` sets durations to 0.01ms. Hover transitions on color/opacity only; no looping animation on text surfaces.

## 8. Voice and Content

- Sentence case labels; digits for 10+; no exclamation marks; no "Oops".
- Errors state what happened and what to do; empty states have one line and one primary action.
- Honest placeholders: `--` or a labeled grey block, never invented metrics.

## 9. Anti-Patterns (Project-Specific)

Complements `.github/skills/design/anti-slop/SKILL.md`.

- <e.g. "No purple gradients -- conflicts with serious-platform posture">

## Change Log

| Date | Author | Change |
|------|--------|--------|
| {date} | {who} | Initial design system |
