---
name: "design-system-reasoning"
description: 'Turn product context into a UI direction (posture, page archetype, visual direction, tokens, anti-patterns); use when choosing a design style or checking that a direction fits before implementation.'
metadata:
 author: "Frontier"
 version: "1.2.0"
 created: "2026-03-12"
 updated: "2026-03-12"
compatibility:
 agents: ["agent-x", "ux-designer", "architect", "engineer"]
 frameworks: ["html-css", "tailwind", "react", "vue", "swiftui", "flutter"]
 output-formats: ["markdown", "html", "css", "json"]
---

# Design System Reasoning

## When to Use
- A vague brief needs a UI direction, page archetype, token guidance or domain anti-patterns before coding.
- Reviewing whether a proposed direction fits the audience, domain or target stack.

## Why This Is a Skill
Supplies Frontier's fixed vocabularies (five postures, six archetypes, directions
D1-D5, four theme presets) and a token scaffold script so directions are defensible.

## Prerequisites
- A product brief (type, audience, job, platform, constraints). PowerShell 7 for the scaffold script.

## Decision Guide
- Vague brief -> fill the [design brief](assets/design-brief-template.md) first.
- Regulated or trust-sensitive -> define anti-patterns and confidence cues before style.
- Dashboard or admin -> start from density, hierarchy and task frequency.
- Multi-platform -> lock intent, then translate per stack (intent, not literal classes).
- Existing UI feels off -> score it with the [review scorecard](assets/design-review-scorecard.md).

## Core Rules
- One primary and one secondary posture: trust-led, workflow-led, exploration-led, emotion-led or utility-led.
- One dominant archetype per screen: proof-led landing, workflow demo, editorial story, operations surface, guided utility or comparison grid.
- Exactly one direction D1-D5 unless the brief requires a hybrid: score audience, content, constraint, brand and accessibility fit 1-5; a tie goes to the more restrained; record scores in the design log.
- Every brief lists 3-7 domain anti-patterns; define tokens (color, type, spacing, radius, shadow, motion) before components.
- Components use `var(--token)` only; gradients only in hero zones; glow only on hover or active; verify WCAG AA before adding a fifth theme preset.

## Workflow
1. Compress the brief into product type, audience, job, platform and constraints.
2. Choose posture, archetype and direction; reduce visual language to 3-5 adjectives.
3. Define token guidance, 5-7 component priorities and domain anti-patterns.
4. Scaffold tokens: `pwsh scripts/scaffold-theme.ps1 -Preset <slate-studio|arctic-editorial|pine-terminal|parchment-lab> [-OutputPath src/styles/tokens.css] [-Force]`.
5. Codify into `DESIGN-SYSTEM-TEMPLATE.md`, add stack notes, and review against the scorecard before handoff.

## Checklist
- [ ] Posture, archetype and direction chosen, with recorded scores
- [ ] 3-5 adjectives and token guidance for all six groups
- [ ] Domain anti-patterns documented; empty, loading and error states covered
- [ ] Stack translation preserves intent

## Pitfalls
- Picking a trendy style before posture and archetype, or copying presets verbatim instead of adjusting density, motion and proof to the audience.

## Troubleshooting
- Two styles equally plausible -> keep the safer as default; document the other as a contrast option.
- "Modern" with no shared meaning -> convert it into adjectives, density, motion and contrast decisions.
- Script exit 2/3 -> `theme-presets.md` or the preset block missing; exit 4 -> output exists, pass `-Force`.

## References
- [Visual directions](references/visual-directions.md): D1-D5 palettes, font stacks and selection rubric.
- [Theme presets](references/theme-presets.md): four token packs and composition rules.
- [Industry presets](references/industry-presets.md): domain starting constraints.
- [Design direction playbook](references/design-direction-playbook.md): brief canvas and intensity.
- [Design brief template](assets/design-brief-template.md)
- [Design review scorecard](assets/design-review-scorecard.md)
- [scaffold-theme.ps1](scripts/scaffold-theme.ps1)
