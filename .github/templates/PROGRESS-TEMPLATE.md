---
inputs:
  issue_title:
    description: "Issue title"
    required: true
    default: ""
  agent_role:
    description: "Agent role (PM, UX, Architect, Engineer, Reviewer)"
    required: true
    default: ""
  session_date:
    description: "Session date"
    required: false
    default: "${current_date}"
---

# Progress Log: ${issue_title}

> Each agent appends a session entry before handoff or context refresh. See [Skills.md](../../Skills.md).

## Status

| Field | Value |
|-------|-------|
| Type | <!-- type:story / type:bug / type:feature --> |
| Agent | ${agent_role} |
| Status | <!-- In Progress / In Review / Done --> |
| Started | ${session_date} |
| Last Updated | ${session_date} |

```mermaid
gantt
  title Done vs remaining
  dateFormat YYYY-MM-DD
  section Phases
  Research and planning :done, p1, 2026-01-05, 1d
  Implementation :active, p2, after p1, 3d
  Testing (80% coverage) :p3, after p2, 2d
  Documentation :p4, after p3, 1d
  Review ready :milestone, p5, after p4, 0d
```

- [ ] GenAI (if applicable): prompts, eval dataset, pinned model, guardrails, LLM-judge thresholds, tracing
- [ ] MCP (if applicable): JSON Schema tools, resources, host end-to-end test, security review

## Checkpoint Log

### CP-001

| Field | Value |
|-------|-------|
| Status | Pending <!-- Pending / Completed --> |
| Phase / Skill | <!-- e.g., Implementation / testing --> |
| Files Changed | <!-- count --> |

**Summary**: <!-- completed before this checkpoint -->
**Decision Needed**: <!-- question or options for user -->
**User Response**: <!-- fill after user responds -->

## Session 1 - ${agent_role} (${session_date})

- **Accomplished**: {deliverables, code and doc changes}
- **Testing & Verification**: {tests, coverage, manual checks}
- **Issues & Blockers**: {problems, open decisions, dependencies}
- **Next Steps**: {files and features, prerequisites}
- **Context for Next Agent**: {what the next agent must know}

## Session 2 - ${agent_role} (${current_date})

- **Previous Session Review**: {verified prior work still functions}
- **Accomplished / Testing / Blockers / Next Steps / Context**: {as Session 1}

## Completion Summary

**Final Status**: In Progress | Ready for Review | Completed
**Sessions**: {n} | **Checkpoints**: {n} | **Coverage**: {%} | **Ready for Handoff**: Yes | No

```mermaid
pie title Completion (replace counts)
  "Done" : 1
  "In progress" : 1
  "Remaining" : 1
```

| Artifact | Path | Description |
|----------|------|-------------|
| <!-- e.g., Component --> | <!-- src/... --> | <!-- brief --> |

## Appendix A: Progress Diagrams (v8.4.43+)

```mermaid
stateDiagram-v2
  [*] --> Backlog
  Backlog --> InProgress
  InProgress --> InReview
  InReview --> InProgress: changes requested
  InReview --> Validating
  Validating --> Done
  Done --> [*]
```

| Slice | Planned | Actual | Drift | Status |
|-------|---------|--------|-------|--------|
| {S1} | {effort} | {effort} | {+/-} | {state} |

## Appendix B: Rich Visual Diagrams (v8.4.43+)

```mermaid
timeline
  title Sessions and checkpoints
  Session 1 : {agent role} : CP-001 {decision}
  Session 2 : {agent role} : {checkpoint}
```
