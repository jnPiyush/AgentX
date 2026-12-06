---
name: "diagram-as-code"
description: 'Author and review text-based diagrams in Mermaid first, with PlantUML, Structurizr, DOT or draw.io fallbacks; use when creating or updating a diagram in a PRD, ADR, spec, UX flow or architecture doc.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-04-21"
  updated: "2026-04-21"
---

# Diagrams as Code

## When to Use
- Swimlane/cross-functional workflows, C4 context/container/component, sequence, state, ER, dependency or network diagrams.
- Converting a Visio file into a diffable source, or reviewing an existing diagram.

## Why This Is a Skill
Sets the Frontier format policy (Mermaid-first, justified fallbacks, draw.io for Visio),
file naming and the review gate. The `diagram-specialist` internal agent executes; this
skill is the convention layer.

## Prerequisites
No prerequisites.

## Decision Guide
- Default for every intent -> Mermaid (C4, class, sequence, state, ER, journey, gantt, flowchart with subgraph lanes for swimlanes and topologies).
- C4 that Mermaid cannot express -> Structurizr DSL.
- Sequence/state/ER/component Mermaid cannot express -> PlantUML.
- Large dependency or call graph -> Graphviz DOT.
- Must round-trip to native Visio `.vsdx` -> draw.io only.
- User explicitly asks for a format -> use it.

## Core Rules
- Fallback reason goes in the header comment, e.g. `<!-- Format: draw.io; reason: Visio round-trip required -->`.
- Source is committed text; PNG/SVG/VSDX are exports co-located with the source.
- Every diagram has a title, a legend for non-obvious shapes/colors, and a link to its PRD/ADR/spec.
- File name `<artifact>-<issue>-<short-name>.<ext>` (e.g. `ADR-42-context.mmd`) in a `diagrams/` folder beside the parent artifact.
- Header comment: title, owner artifact, date, issue number.
- ASCII only (`->`, no arrow glyphs); default theme colors, no pastel-on-pastel.

## Workflow
1. Pick the format with the Decision Guide.
2. Load the matching reference below.
3. Author with header comment, title and legend.
4. Render in the target surface (GitHub, VS Code, draw.io, PlantUML, Visio web) before handoff.
5. Review with the checklist and the review reference.

## Checklist
- [ ] Text source, format matches intent, fallback justified.
- [ ] Title, legend and source link; renders in target surface.
- [ ] Swimlanes: each activity in one lane, handoffs labeled, at most 7 lanes.
- [ ] C4: one level per diagram. Sequences: arrows carry action and payload.

## Pitfalls
- Committing only an image; mixing C4 levels in one diagram.

## Troubleshooting
- Mermaid cannot draw true role-column swimlanes -> PlantUML activity beta, then draw.io CFF.
- Render differs across surfaces -> validate in the surface readers will use and drop custom themes.

## References
- [references/mermaid-patterns.md](references/mermaid-patterns.md)
- [references/swimlane-patterns.md](references/swimlane-patterns.md)
- [references/plantuml-patterns.md](references/plantuml-patterns.md)
- [references/c4-structurizr.md](references/c4-structurizr.md)
- [references/graphviz-dot.md](references/graphviz-dot.md)
- [references/visio-interop.md](references/visio-interop.md)
- [references/diagram-review-checklist.md](references/diagram-review-checklist.md)
