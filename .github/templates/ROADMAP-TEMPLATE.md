---
inputs:
  portfolio_title:
    description: "Portfolio or program title"
    required: true
    default: ""
  portfolio_scope:
    description: "Short description of the workstreams or product scope covered by the roadmap"
    required: true
    default: ""
  status:
    description: "Roadmap status"
    required: false
    default: "Draft"
  author:
    description: "Document author (agent or person name)"
    required: false
    default: "Product Manager Agent"
  date:
    description: "Creation date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
  portfolio_start_date:
    description: "Planned start date for the roadmap horizon"
    required: false
    default: "{YYYY-MM-DD}"
  portfolio_horizon:
    description: "Overall roadmap horizon"
    required: false
    default: "{YYYY-MM-DD to YYYY-MM-DD}"
  related_prds:
    description: "Bullet list of related PRD paths"
    required: false
    default: "- docs/artifacts/prd/PRD-{workstream}.md"
---

# Portfolio Roadmap and Release Plan: ${portfolio_title}

**Portfolio Scope**: ${portfolio_scope}
**Status**: ${status} | **Author**: ${author} | **Date**: ${date}
**Portfolio Start Date**: ${portfolio_start_date} | **Portfolio Horizon**: ${portfolio_horizon}
**Related PRDs**:
${related_prds}

Diagrams: Mermaid by default; see [diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md).

## 1. Purpose

Shared dated calendar, milestone model and visual plan for the workstreams in scope; complements the roadmap section of each PRD. Assumptions: Sprint 1 starts {YYYY-MM-DD}; sprint length {N} weeks; MVP capped at {N} sprints.

## 2. Portfolio Planning Rules

- {e.g. first N sprints MVP only; Sprint 1 technical foundation only}
- {e.g. UAT has entry/exit criteria; pilot proves stability before expansion; cut scope before quality}

## 3. Dated MVP Sprint Calendar

Sprint length: {n} weeks; MVP start {date}, MVP gate {date}

Replace sample dates; one bar per sprint labeled with its focus, milestones for MVP gates.

```mermaid
gantt
    title MVP sprints
    dateFormat YYYY-MM-DD
    section MVP
    Sprint 1 {focus} :s1, 2026-01-05, 14d
    Sprint 2 {focus} :s2, after s1, 14d
    Foundation baseline complete :milestone, g1, after s1, 0d
    Sprint 3 {focus} :s3, after s2, 14d
    MVP build complete :milestone, g2, after s3, 0d
```

## 4. Dated Release Plan

| Release or Milestone | Dates | Scope | Exit Standard | Primary Owner |
|----------------------|-------|-------|---------------|---------------|
| {Release 0: Foundation Baseline} | {dates} | {scope} | {exit standard} | {owner} |

Readiness status model:

```mermaid
stateDiagram-v2
    [*] --> Drafted
    Drafted --> ScopeLocked
    ScopeLocked --> InBuild
    InBuild --> QAReady
    QAReady --> UATReady
    UATReady --> GoLiveReady
    GoLiveReady --> Live
    Live --> Hypercare
    Hypercare --> Stable
    Hypercare --> InBuild: rollback
    Stable --> [*]
```

## 5. Capability Waves and Planning Logic

Wave order rationale: {why each wave precedes the next}

Each wave box names its dates and planning workshop; dashed edges are cross-workstream dependencies.

```mermaid
flowchart LR
    subgraph W1["Wave 1: MVP {dates}"]
        A1["A: {scope}"]
        B1["B: {scope}"]
    end
    subgraph W2["Wave 2: {name} {dates}"]
        A2["A: {scope}"]
        B2["B: {scope}"]
    end
    W1 --> W2
    D1["Shared: {identity / telemetry}"] -.->|"{why}"| A1
    D1 -.-> B2
```

## 6. One-Year Roadmap by Milestone

Milestone dates: {milestone - date - exit criterion}

```mermaid
timeline
    title One-year roadmap
    {YYYY-MM-DD} : {Milestone 1} : A - {focus} : B - {focus}
    {YYYY-MM-DD} : {Milestone 2} : A - {focus} : B - {focus}
    {YYYY-MM-DD} : {Milestone 3} : A - {focus} : B - {focus}
```

## 7. Visual Timeline

Release-level view; replace sample dates with real values so the chart renders.

```mermaid
gantt
    title Portfolio Roadmap
    dateFormat YYYY-MM-DD
    section Release 0
    Foundation baseline :r0, 2026-01-05, 2026-02-27
    section Release 1
    UAT                 :uat, 2026-03-02, 2026-03-27
    Pilot Go-Live       :milestone, m4, 2026-04-06, 1d
    Hypercare           :hc, 2026-04-06, 2026-05-01
```

## 8. Quality Gates

| Gate | Entry / Minimum Standard | Exit Standard |
|------|--------------------------|---------------|
| {Sprint N / UAT / Pilot Go-Live} | {entry} | {exit} |

Go-live readiness: business sign-off, training, support owner, communications, monitoring, KPIs, security and compliance evidence. Every production release names a rollback owner, triggers and last known good state; no new breadth wave until the current release exits Hypercare as Stable.

## 9. Workstream Mapping

Workstreams: {workstream - owner - capabilities}

```mermaid
mindmap
  root(("${portfolio_title}"))
    WA["{Workstream A}"]
      WA1["MVP: {scope}"]
      WA2["Release 2: {scope}"]
      WA3["Release 3: {scope}"]
    WB["{Workstream B}"]
      WB1["MVP: {scope}"]
      WB2["Release 2: {scope}"]
```

## 10. Notes for the Product Manager

Keep in sync with PRDs, ADRs, UX artifacts and release-readiness evidence; update dates and status when scope or sequencing changes.

## Appendix A: Roadmap Diagrams (v8.4.43+)

{Optional: Now/Next/Later, theme -> initiative -> release, inter-release dependencies, OKR alignment table (Objective | Key Result | Initiatives | Confidence | Owner).}

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional Mermaid visuals: capacity allocation, release branch strategy.}
