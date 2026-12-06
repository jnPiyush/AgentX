---
description: 'Prototype audit report format, failure handling and evidence handoff requirements.'
---

# Prototype Audit Report Template

MUST read when writing the audit report. Fill values only from actual evidence;
unexecuted checks are not passes or zero findings.

## Failure Handling

- Timeout, malformed detector output or unstable viewport -> mark the result
  `DEGRADED` with observed conditions. Never crop a desktop capture into a mobile baseline.
- Reproducible defect -> `BLOCKED` until fixed or accepted by the responsible reviewer.
- Never copy prefilled axe or PASS claims, suppress output, or stop the whole
  audit at the first failure. After three failed fixes, return the blocker and next action.
- Repair only owned prototype files, rerun affected checks, cap each pass at three
  cycles, and keep unchanged results without claiming reruns.
- Return findings, screenshots, executed commands and unavailable checks to the
  reviewer; approval is the reviewer's decision.

For fixes, MUST read [working prototypes](../../working-prototype-app/SKILL.md)
(route/build) and [craft](../../prototype-craft/SKILL.md) (contrast/motion).

## Report

```markdown
# Prototype Audit -- Issue <issue>

Prototype: <path or URL>
Auditor: prototype-auditor
Date: <yyyy-mm-dd>

## Summary
- Passes: <n>/10
- Fixed automatically: <count>
- Blocked: <count>

## Pass 0: Design-language conformance
- Status: PASS | FIXED | BLOCKED | DEGRADED
- Detector: <version> | not run
- Findings: <count by rule id>
- If DEGRADED, reason: <no network | binary unresolved | node <22.18 | other>

## Pass 1: Accessibility
...
## Pass 2: Performance
...
## Pass 3: Content
...
## Pass 4: Responsive
...
## Pass 5: Routes
...
## Pass 6: Build hygiene
...
## Pass 7: Usability heuristics
...
## Pass 8: Visual regression
...
## Pass 9: Anti-slop self-critique
- Philosophy: <score>/5 -- <one-line justification>
- Hierarchy: <score>/5 -- <one-line justification>
- Execution: <score>/5 -- <one-line justification>
- Specificity: <score>/5 -- <one-line justification>
- Restraint: <score>/5 -- <one-line justification>
- Forbidden tells found: <T-numbers or none>

## Blocked findings (escalate)
- <finding> -- owner: <agent> -- next action: <text>
```

Passes 1-8 use the per-pass block in the skill's Output section (Status, Cycles
used, Findings, Verification).
