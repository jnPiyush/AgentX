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

- [ ] Research & planning
- [ ] Implementation
- [ ] Testing (80% coverage)
- [ ] Documentation
- [ ] Review ready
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

| Artifact | Path | Description |
|----------|------|-------------|
| <!-- e.g., Component --> | <!-- src/... --> | <!-- brief --> |

## Appendix A: Progress Diagrams (v8.4.43+)

{Optional: session timeline, status flow (Backlog -> In Progress -> In Review -> Validating -> Done), checkpoint chain.}

| Slice | Planned | Actual | Drift | Status |
|-------|---------|--------|-------|--------|
| {S1} | {effort} | {effort} | {+/-} | {state} |

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional Mermaid visuals: velocity, status distribution, loop sequence.}
