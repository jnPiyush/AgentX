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

| Sprint | Dates | Focus | Primary Outcome |
|--------|-------|-------|-----------------|
| Sprint 1 | {YYYY-MM-DD to YYYY-MM-DD} | {focus} | {outcome} |

| MVP Gate | Target Date | Meaning |
|----------|-------------|---------|
| {Foundation Baseline Complete / MVP Build Complete} | {YYYY-MM-DD} | {meaning} |

## 4. Dated Release Plan

| Release or Milestone | Dates | Scope | Exit Standard | Primary Owner |
|----------------------|-------|-------|---------------|---------------|
| {Release 0: Foundation Baseline} | {dates} | {scope} | {exit standard} | {owner} |

Readiness status model: Drafted -> Scope Locked -> In Build -> QA Ready -> UAT Ready -> Go-Live Ready -> Live -> Hypercare -> Stable.

## 5. Capability Waves and Planning Logic

| Wave | Dates | Planning workshop | Workstream A Scope | Workstream B Scope |
|------|-------|-------------------|--------------------|--------------------|
| {Wave 1: MVP} | {dates} | {workshop and what it shapes} | {scope} | {scope} |

| Cross-Workstream Dependency | Why It Matters | Dependent Waves |
|-----------------------------|----------------|-----------------|
| {shared identity, telemetry, templates, support readiness} | {reason} | {waves} |

## 6. One-Year Roadmap by Milestone

| Milestone | Date | Portfolio Meaning | Workstream A Focus | Workstream B Focus |
|-----------|------|-------------------|--------------------|--------------------|
| {Milestone 1} | {YYYY-MM-DD} | {meaning} | {focus} | {focus} |

## 7. Visual Timeline

Replace sample dates with real values so the chart renders.

```mermaid
gantt
    title Portfolio Roadmap
    dateFormat YYYY-MM-DD
    section MVP
    Sprint 1 Foundation :s1, 2026-01-05, 2026-01-16
    Sprint 2 Intake     :s2, 2026-01-19, 2026-01-30
    section Release
    UAT                 :uat, 2026-03-02, 2026-03-27
    Pilot Go-Live       :milestone, m4, 2026-04-06, 1d
```

## 8. Quality Gates

| Gate | Entry / Minimum Standard | Exit Standard |
|------|--------------------------|---------------|
| {Sprint N / UAT / Pilot Go-Live} | {entry} | {exit} |

Go-live readiness: business sign-off, training, support owner, communications, monitoring, KPIs, security and compliance evidence. Every production release names a rollback owner, triggers and last known good state; no new breadth wave until the current release exits Hypercare as Stable.

## 9. Workstream Mapping

- {Workstream}: MVP {scope}; Release 2 {scope}; Release 3 {scope}; Release 4 {scope}

## 10. Notes for the Product Manager

Keep in sync with PRDs, ADRs, UX artifacts and release-readiness evidence; update dates and status when scope or sequencing changes.

## Appendix A: Roadmap Diagrams (v8.4.43+)

{Optional: Now/Next/Later, theme -> initiative -> release, inter-release dependencies, OKR alignment table (Objective | Key Result | Initiatives | Confidence | Owner).}

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional Mermaid visuals: release timeline, capacity allocation, release branch strategy.}
