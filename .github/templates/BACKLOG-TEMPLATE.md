<!-- Inputs: {project_name}, {owner}, {date}, {planning_horizon} -->

# Product Backlog: {project_name}

> **Owner**: {owner} | **Last updated**: {date} | **Planning horizon**: {planning_horizon}
> **Source of truth**: this file in Local Mode (mirrored to `.frontier/issues/*.json`); GitHub Projects V2 / ADO Boards in remote mode (this file is then a rollup).

## 1. Vision and North Star

- **Vision**: <one sentence: what, for whom, why>
- **North Star metric**: <single value metric>
- **Strategic outcomes** (12-18 months): <3-5 bullets>
- **Non-goals**: <out of scope>

## 2. Backlog Hierarchy

Epic (months, PM) > Feature (weeks, Architect) > Story (days, Engineer) > Task (hours). Bugs and time-boxed spikes attach where they surface.

```mermaid
flowchart TD
    E1["E-001 Epic: {title}"] --> F1["F-001 Feature: {title}"]
    E1 --> F2["F-002 Feature: {title}"]
    F1 --> S1["S-001 Story: {title}"]
    F1 --> S2["S-002 Story: {title}"]
    F2 --> S3["S-003 Story: {title}"]
    S1 --> T1["Task: {title}"]
    S2 -.-> B1["B-001 Bug: {title}"]
    F2 -.-> K1["K-001 Spike: {question}"]
```

## 3. Prioritization Framework

Primary framework: <RICE (default) | WSJF | MoSCoW | Kano | ICE>; rationale: <why>. RICE = (Reach x Impact x Confidence) / Effort.

| ID | Title | Reach | Impact (0.25-3) | Confidence (0-1) | Effort (person-weeks) | RICE | Rank |
|----|-------|-------|-----------------|------------------|----------------------|------|------|
| F-001 | <feature> | | | | | | |

Plot features by value (score) and effort (0-1); rename points to IDs.

```mermaid
quadrantChart
    title Value vs effort
    x-axis Low effort --> High effort
    y-axis Low value --> High value
    quadrant-1 Plan carefully
    quadrant-2 Quick wins
    quadrant-3 Fill in
    quadrant-4 Avoid
    F-001: [0.3, 0.8]
    F-002: [0.7, 0.7]
    F-003: [0.6, 0.2]
```

## 4. INVEST Quality Gate (per Story)

Every story is Independent, Negotiable, Valuable, Estimable, Small (<= 1 sprint, ideally 1-3 days) and Testable before entering `Ready`.

## 5. Definition of Ready (DoR)

- [ ] Title follows `[Story|Bug|Spike] <imperative phrase>`
- [ ] Story format: `As a <persona>, I want <capability>, so that <outcome>`
- [ ] Acceptance criteria in Given/When/Then (3+ scenarios incl. an edge case)
- [ ] INVEST satisfied; dependencies unblocked or tracked
- [ ] Estimate recorded; owner assigned
- [ ] Labels: `type:*`, `priority:*`, optional `needs:*`

## 6. Definition of Done (DoD)

- [ ] Merged to main with passing CI
- [ ] Tests written and passing (>=80% diff coverage)
- [ ] Reviewer approval recorded in `docs/artifacts/reviews/`; no HIGH or MEDIUM findings open
- [ ] Docs updated (README, ADR, Spec, runbook as applicable)
- [ ] Issue closed with a closing keyword in commit/PR
- [ ] Compound capture resolved (learning written or skip rationale recorded)

## 7. Active Backlog

| ID | Type | Parent | Title | Priority / Points | Status | Owner | Issue / Link |
|----|------|--------|-------|-------------------|--------|-------|--------------|
| E-001 | Epic | - | <title> | P0 | Discovery | <owner> | <PRD link> |
| S-001 | Story | F-001 | <title> | 3 | In Progress | <owner> | #42 |

IDs: E- epic, F- feature, S- story, B- bug, K- spike.

## 8. Capacity and Velocity

| Member | Capacity (pts) | Committed | Available |
|--------|----------------|-----------|-----------|
| <name> | | | |

Velocity (last 3 sprints): <pts>, <pts>, <pts>.

## 9. Dependency Graph

Solid = blocks; dashed = external. Keep in sync with the Parent column above.

```mermaid
flowchart LR
    S1["S-001"] --> S2["S-002"]
    S2 --> S3["S-003"]
    X1["External: {API / team}"] -.-> S2
```

## 10. Release Plan

Replace sample dates; one section per release, one bar per feature.

```mermaid
gantt
    title Release plan
    dateFormat YYYY-MM-DD
    section Release 1
    F-001 {feature} :r1a, 2026-01-05, 21d
    F-002 {feature} :r1b, after r1a, 14d
    Release 1 :milestone, m1, after r1b, 0d
    section Release 2
    F-003 {feature} :r2a, after m1, 21d
```

## 11. Flow Metrics (sankey)

<optional Mermaid `sankey-beta` of state transitions (Backlog -> Ready -> In Progress -> In Review -> Done)>

## 12. Workflow State Machine

```mermaid
stateDiagram-v2
    [*] --> Backlog
    Backlog --> Ready: refined + DoR
    Backlog --> Closed: won't do
    Ready --> InProgress
    InProgress --> InReview
    InReview --> InProgress: changes requested
    InReview --> Validating: reviewer approved
    Validating --> InProgress: defect found
    Validating --> Done: DoD met
    Done --> [*]
    Closed --> [*]
```

## 13. Refinement Cadence

| Ceremony | Frequency | Outcome |
|----------|-----------|---------|
| Backlog refinement | <weekly> | Top 10 stories meet DoR |
| Sprint planning / review / retro | <per sprint> | Goal + commitment; demo; 1-3 improvements |

## 14. Local Mode Wiring (Frontier)

Add the row above, create the issue, record the returned number, and keep Status in sync:

```powershell
.\.frontier\runtime\frontier.ps1 issue create -t "[Story] <title>" -l "type:story,priority:p1" -b "<body or path to spec>"
.\.frontier\runtime\frontier.ps1 issue update -n <num> -s "In Progress"
.\.frontier\runtime\frontier.ps1 issue close  -n <num>
```

With a GitHub remote, Frontier syncs `.frontier/issues/` to GitHub Issues + Projects V2; the tracker becomes authoritative for status.

## 15. Self-Review Checklist (before sharing)

- [ ] No orphan stories; each story passes INVEST and DoR; one declared prioritization framework
- [ ] Dependencies, blockers and capacity are current; Mermaid renders; ASCII only
