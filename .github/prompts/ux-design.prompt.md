---
name: "UX Design"
agent: "Frontier UX Designer"
description: Generate UX designs, wireframes, and prototypes from PRD requirements
inputs:
 issue_number:
 description: "Issue number for the feature or story being designed"
 required: true
 default: ""
---

# UX Design

Design Feature/Story #{{issue_number}} from its PRD. First read
`.github/skills/design/ux-ui-design/SKILL.md` and `.github/templates/UX-TEMPLATE.md`.

Write the spec at `docs/ux/UX-{{issue_number}}.md` using the template; optional HTML
prototype under `docs/ux/prototypes/`.

Include: personas and journey map, lo-fi and mid-fi wireframes for every screen, user
flows with decision and error paths, component states (default, hover, active, disabled,
error, loading), accessibility (WCAG 2.1 AA, contrast >= 4.5:1, keyboard navigation,
screen reader, focus indicators, ARIA labels), responsive layouts for mobile (< 640px),
tablet (640-1024px) and desktop (> 1024px), and design tokens.
