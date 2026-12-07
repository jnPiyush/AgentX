---
name: "Bug Triage"
agent: "Frontier Engineer"
description: Analyze and triage bug reports for proper classification and routing
inputs:
 issue_number:
 description: "Issue number for the bug report"
 required: true
 default: ""
---

# Bug Triage

Triage bug Issue #{{issue_number}}. List any missing repro steps, expected/actual
behavior, environment or logs under "Additional context needed".

| Severity | Meaning | SLA |
|----------|---------|-----|
| Critical | System down, data loss, security breach | 4 hours |
| High | Major feature broken, no workaround | 1 day |
| Medium | Feature broken with workaround | 3 days |
| Low | Minor or cosmetic | 1 week |

| Complexity | Meaning | Effort |
|------------|---------|--------|
| Simple | Typo, config, obvious fix | < 2 hours |
| Medium | Logic change, one component | 2-8 hours |
| Complex | Several components, investigation | 1-3 days |
| Major | Architecture change | 3+ days |

Route to: Engineer (clear fix), PM (product decision), Architect (design review),
DevOps (infra or deploy), Security (possible vulnerability).

## Output

```markdown
## Bug Triage: Issue #{{issue_number}}
- Severity: Critical | High | Medium | Low; Priority: P0 | P1 | P2 | P3
- Category: Frontend | Backend | Database | Infra | External | Docs
- Complexity: Simple | Medium | Complex | Major
- Impact: users All | Some | Few; production blocking, data risk, security risk: Yes | No
- Root cause hypothesis:
- Route to: ; Labels: ; Milestone:
- Workaround:
- Additional context needed:
```
