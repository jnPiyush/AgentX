# Design Systems, Accessibility and Responsive Design

## Component library structure

- Foundations: colors, typography, spacing, icons, grid.
- Components: buttons, forms, cards, modals, navigation, tables, alerts.
- Patterns: navigation, form patterns, data display, empty states.

## Token rules

| Do | Don't |
|----|-------|
| Primary color for main CTAs | Primary for large backgrounds |
| Primary-light for card hovers | Mix primary and secondary in one component |
| 4.5:1 contrast with text on the color | Brand colors for error/warning states |
| Document every token with usage notes | Hardcode hex values in component CSS |

## Accessibility

WCAG 2.1 AA checklist and markup -> [accessibility-patterns.md](accessibility-patterns.md)

## Responsive design

| Token | Width | Target |
|-------|-------|--------|
| `--breakpoint-sm` | 640px | Phones (landscape) |
| `--breakpoint-md` | 768px | Tablets |
| `--breakpoint-lg` | 1024px | Desktops |
| `--breakpoint-xl` | 1280px | Large desktops |
| `--breakpoint-2xl` | 1536px | Ultra-wide |

Checklist: base styles for mobile, `min-width` queries upward; nav collapses on
mobile; touch targets 44x44px; no horizontal scroll; lazy images with `srcset`;
fluid or stepped font sizes; modals full-screen on mobile.

Breakpoint CSS and grids -> [responsive-patterns.md](responsive-patterns.md)

## Usability testing

Test plan, script and results table -> [usability-testing-template.md](usability-testing-template.md)
