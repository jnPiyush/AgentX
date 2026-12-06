# User Flows, Mockups and Interactive Prototypes

## User flows

Use Mermaid flowcharts. Each task flow records actor, goal and entry point; per
step the location, state and validation; the success path with feedback; the
error path with recovery; and edge cases (network error, quota exceeded,
duplicates).

## High-fidelity mockups

- Brand tokens applied; clear type hierarchy; 8px spacing grid; one icon style.
- Design every component state: default, hover/focus, active/selected, disabled,
  loading/skeleton, error, success, empty.

## Interactive prototypes

| Type | Fidelity | Use |
|------|----------|-----|
| Click-through | Low | Validate navigation flow |
| Interactive | Medium | Test validation, menus, tabs |
| Code prototype | High | Production-ready HTML/CSS/JS |

Interaction spec per element: trigger, state transitions (default -> loading ->
success / error), timing, feedback.

## HTML/CSS prototypes (mandatory)

```text
prototype/
  index.html        semantic HTML5, ARIA landmarks
  css/              variables.css (tokens), reset.css, components.css, main.css
  js/main.js        dialog, form validation, toasts
  images/
  README.md         setup and usage
```

Required components: buttons (primary, secondary, ghost, disabled, loading);
form fields with validation and error display; cards; modal dialog (focus trap,
Escape to close, dialog semantics); toasts (auto-dismiss, info/success/error).

Full code -> [html-prototype-code.md](html-prototype-code.md)
