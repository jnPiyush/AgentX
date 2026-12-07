---
name: "ux-ui-design"
description: 'Design user experiences from research to wireframes, flows and production-ready HTML/CSS prototypes; use when creating wireframes, user flows, prototypes or accessible design deliverables.'
user-invocable: false
metadata:
 author: "Frontier"
 version: "2.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
compatibility:
 agents: ["ux-designer", "agent-x"]
 frameworks: ["html-css", "figma", "tailwind", "bootstrap"]
 output-formats: ["html", "css", "markdown", "mermaid"]
---

# UX/UI Design and Prototyping

## When to Use
- Creating wireframes, user flows, information architecture or high-fidelity mockups.
- Building HTML/CSS prototypes or running usability tests for a feature.

## Why This Is a Skill
Sets the Frontier UX sequence and deliverable rules (posture first, HTML prototype
mandatory, tokens from the shared asset) and indexes the research and prototype templates.

## Prerequisites
- PRD or feature brief; a browser for prototypes; design tool access for mockups.

## Decision Guide
- New feature or epic -> research -> IA -> wireframes -> flows -> hi-fi -> HTML prototype -> usability test.
- Bug fix or small change -> start at hi-fi or HTML prototype.
- Design system update -> tokens and components; accessibility or responsive issue -> the matching reference checklist.

## Core Rules
- Define product posture and archetype via [design-system-reasoning](../design-system-reasoning/SKILL.md) before sketching screens.
- An HTML/CSS prototype is a mandatory deliverable; use semantic HTML5 and ARIA from the start.
- Tokens come from [prototype tokens](../prototype-craft/assets/prototype-tokens.css) as CSS custom properties; no hardcoded values.
- Design every state (empty, loading, error, success, partial) with real or honest-placeholder content.
- Keep critical paths to 3-5 steps with visible progress.

## Workflow
1. Capture personas and journeys from the research templates.
2. Define IA and annotated wireframes; map flows.
3. Produce hi-fi and the HTML prototype with tokens and all states.
4. Check WCAG 2.1 AA and breakpoints, then run a usability test with the template.
5. Hand off with documented decisions and specs.

## Checklist
- [ ] Posture and archetype recorded before wireframes
- [ ] HTML prototype covers all states and breakpoints
- [ ] Accessibility checklist run; usability results captured

## Pitfalls
- Designing from assumptions, desktop-first, or leaving accessibility to the end.

## Troubleshooting
- Inconsistent pages -> consolidate into shared tokens.
- Prototype fails accessibility -> run axe-core or WAVE and apply the accessibility patterns.

## References
- [Research, IA and wireframing](references/research-ia-wireframing.md)
- [Research templates](references/research-templates.md): persona and journey map
- [Flows, mockups and prototypes](references/flows-mockups-prototypes.md)
- [HTML prototype code](references/html-prototype-code.md): page, tokens, components, JS
- [Design systems and a11y](references/design-systems-a11y.md)
- [Accessibility patterns](references/accessibility-patterns.md)
- [Responsive patterns](references/responsive-patterns.md)
- [Usability testing template](references/usability-testing-template.md)
