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

| Level | Size | Owner | Lifecycle |
|-------|------|-------|-----------|
| Epic | Months | Product Manager | Vision -> Discovery -> Delivery -> Done |
| Feature | Weeks | Architect | Backlog -> Ready -> In Progress -> Done |
| User Story | Days | Engineer | Backlog -> Ready -> In Progress -> In Review -> Done |
| Task / Sub-task | Hours | Engineer | Open -> Done |
| Bug | Hours-days | Engineer | Reported -> In Progress -> Verified -> Closed |
| Spike | Days (time-boxed) | Architect | Open -> Findings -> Closed |

## 3. Prioritization Framework

Primary framework: <RICE (default) | WSJF | MoSCoW | Kano | ICE>; rationale: <why>. RICE = (Reach x Impact x Confidence) / Effort.

| ID | Title | Reach | Impact (0.25-3) | Confidence (0-1) | Effort (person-weeks) | RICE | Rank |
|----|-------|-------|-----------------|------------------|----------------------|------|------|
| F-001 | <feature> | | | | | | |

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

<blocking chains, e.g. S-001 -> S-002; external: <API> -> S-002>

## 10. Release Plan

| Release | Features | Target dates |
|---------|----------|--------------|
| <Release N> | <F-001, F-002> | <YYYY-MM-DD> |

## 11. Flow Metrics (sankey)

<optional Mermaid `sankey-beta` of state transitions (Backlog -> Ready -> In Progress -> In Review -> Done)>

## 12. Workflow State Machine

Backlog -> Ready (refined + DoR) -> In Progress -> In Review -> Validating (reviewer approved) -> Done (DoD met). In Review or Validating can return to In Progress; Backlog -> Closed (won't do).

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
