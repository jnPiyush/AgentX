---
inputs:
  feature_name:
    description: "Name of the feature being designed"
    required: true
    default: ""
  designer:
    description: "Designer name (agent or person)"
    required: false
    default: "UX Designer Agent"
  date:
    description: "Design date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
---

# UX Design: ${feature_name}

**Status**: Draft | Review | Approved
**Designer**: ${designer} | **Date**: ${date}
**Related PRD**: `docs/artifacts/prd/PRD-{id}.md`

Diagrams: Mermaid by default; another format only when Mermaid cannot express it (record why). See [diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md).

## Table of Contents

{Sections 0-16, Appendix A-B}

## 0. Design Language

- **Product Context**: `PRODUCT.md`
- **Visual System**: `DESIGN.md`
- **Detector Status**: PASS | BLOCKED | DEGRADED
- **Detector Evidence**: {command, exit code, audit report link}
- **Waivers**: {none, or links to accepted Frontier waivers}

`BLOCKED` prevents prototype handoff. `DEGRADED` is not equivalent to `PASS`; if the detector cannot run, record:

```text
Design language check: DEGRADED (Frontier-only)
Reason: <no network | binary unresolved | node <22.18 | other>
Required fallback: T1-T10 + Honest Placeholders + axe + Pass 9 critique
Actually ran: <checks with evidence links, or none>
Not run: <missing checks and reasons, including native detector coverage>
```

## 1. Overview

{Feature summary; design goals; measurable UX success criteria, e.g. task completion > 90%.}

## 2. Design Research & Posture

| Item | Value |
|------|-------|
| Primary posture | {trust-led / workflow-led / emotion-led / utility-led} |
| Dominant page archetype and rationale | {archetype: why} |
| Competitive audit | {product: pattern to adopt or avoid} |
| Anti-patterns to avoid | {list} |

## 3. User Research

Research basis: {method participants and date}

```mermaid
mindmap
  root(("Personas from PRD"))
    P1["{Persona 1}"]
      P1G["Goal: {goal}"]
      P1P["Pain: {pain}"]
      P1D["{skill level}, {mobile / desktop}"]
    P2["{Persona 2}"]
      P2G["Goal: {goal}"]
      P2D["{skill level}, {mobile / desktop}"]
```

Current-state journey (score 1-5 = satisfaction; low scores are design targets):

```mermaid
journey
    title {Persona}: {task}
    section {Discover}
      {step}: 3: {Persona}
    section {Act}
      {step}: 2: {Persona}, System
    section {Confirm}
      {step}: 4: {Persona}
```

## 4. User Flows

Primary flow: {persona} completes {task}; recovery paths: {cases}

One flowchart per flow: trigger, steps with system responses, alternative and error paths.

```mermaid
flowchart TD
    A["Start: {screen}"] --> B["{user action}"] --> C{Validation}
    C -->|valid| D["Success: {screen}"]
    C -->|invalid| E["Error: {message}"] --> B
```

## 5. Wireframes

Screens: {screen - purpose - prototype link}

Screen navigation map; then per screen: purpose, ASCII or linked layout, behavior per breakpoint.

```mermaid
flowchart LR
    H["{Home}"] --> L["{List}"] --> DT["{Detail}"]
    DT --> ED["{Edit}"] -->|save| DT
    H --> S["{Settings}"]
    DT -.->|back| L
```

## 6. Component Specifications

| Component | Purpose | States | Variants | Tokens / specs |
|-----------|---------|--------|----------|----------------|
| {name} | {purpose} | default, hover, focus, active, disabled, loading, error | {variants} | {token refs} |

## 7. Design System

{Reference `DESIGN.md` tokens: grid and breakpoints, type scale, color, spacing, elevation, radius. List only deviations or additions here.}

## 8. Interactions & Animations

{Durations, easing, micro-interactions; honor `prefers-reduced-motion`.} Screen data states (show skeleton, spinner or progress in Loading):

```mermaid
stateDiagram-v2
    [*] --> Empty
    Empty --> Loading: {trigger}
    Loading --> Loaded
    Loading --> Partial: {some data}
    Loading --> Error: {failure}
    Error --> Loading: retry
    Loaded --> Loading: refresh
    Partial --> Loaded
```

## 9. Accessibility (WCAG 2.1 AA)

| Area | Requirement and evidence |
|------|--------------------------|
| Keyboard | {tab order, focus visible, Esc/Enter/Space/arrows} |
| Screen readers | {labels, live regions, alt text, semantic HTML} |
| Contrast | {pairs tested: 4.5:1 text, 3:1 large text and UI} |
| Other | {focus management, errors not by color alone, 200% zoom} |

## 10. Responsive Design

| Breakpoint | Layout | Navigation | Notes |
|------------|--------|------------|-------|
| Mobile (<768px) | {layout} | {nav} | touch targets >= 44x44px |
| Tablet (768-1023px) | {layout} | {nav} | {notes} |
| Desktop (1024px+) | {layout} | {nav} | {notes} |

## 11. AI & Conversational UX (if applicable)

{Only for chat, agent or LLM UI: input types, response patterns (text, rich card, confirmation, stepper, streaming, error, MCP App view), feedback control, AI-content labeling, human escape hatch, live-region announcements.}

## 12. MCP App UI Design (if applicable)

{Only for MCP Apps rendered in an AI host: views, host widths (VS Code side panel ~400px, editor tab ~800px), host theme via CSS custom properties with `--vscode-*` fallbacks, app-to-chat interactions.}

## 13. Interactive Prototypes

HTML/CSS prototype is MANDATORY: `docs/ux/prototypes/{feature-name}/index.html`. Scope: {flows, error, loading and empty states covered; what is simulated}.

## 14. Implementation Notes

{Components to reuse and to create (paths), styling approach, assets, browser / assistive-tech test matrix.}

## 15. Open Questions

| Question | Owner | Status | Resolution |
|----------|-------|--------|------------|
| {question} | {owner} | Open | TBD |

## 16. References

{Research, inspiration and standards links.}

## Appendix A: NN/g Journey Map, Service Blueprint, IA, and Heuristics (v8.4.43+)

{Optional: service blueprint, microcopy table, state matrix, theme tokens, WCAG crosswalk.}

| # | NN/g heuristic | Pass | Evidence / fix |
|---|----------------|------|----------------|
| 1-10 | {heuristic} | {Y/N} | {note} |

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional Mermaid visuals: timeline, funnel, interaction sequence.}
