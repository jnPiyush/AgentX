---
name: 'ADO Interaction Templates'
description: 'Work item description and comment templates for Azure DevOps API calls -- Markdown and HTML formats.'
applyTo: '**/.copilot-tracking/workitems/**'
---

# Azure DevOps Interaction Templates

Use these for descriptions, acceptance criteria and comments in ADO write calls.
Templates are Markdown; when `ado-wit-planning.instructions.md` detects HTML,
convert with its Format Conversion table (plain lines become `<p>`). No emoji in
any field. Imperative mood for titles and criteria, present tense for
descriptions.

## Description Templates (A-series)

A1: User Story Description

```markdown
## Overview
As a {{persona}}, I want {{capability}} so that {{outcome}}.
## Context
{{background}}
## Technical Notes
{{technical_notes}}
```

A2: User Story Acceptance Criteria

```markdown
## Acceptance Criteria
* {{criterion_1}}
* {{criterion_2}}
## Out of Scope
* {{out_of_scope_1}}
```

A3: Bug Description

```markdown
## Summary
{{short_description}}
## Repro Steps
1. {{step_1}}
2. {{step_2}}
## Expected Behavior
{{expected}}
## Actual Behavior
{{actual}}
## Environment
* Component: {{component}}
* Version: {{version}}
* OS / Browser: {{environment}}
```

A4: Task Description

```markdown
## Objective
{{objective}}
## Approach
{{approach}}
## Definition of Done
* {{done_criterion_1}}
```

A5: Epic Description

```markdown
## Business Goal
{{business_goal}}
## Scope
### In Scope
* {{in_scope_1}}
### Out of Scope
* {{out_of_scope_1}}
## Success Metrics
* {{metric_1}}
## Dependencies
* {{dependency_1}}
```

A6: Feature Description

```markdown
## Overview
{{overview}}
## User Impact
{{user_impact}}
## Technical Approach
{{technical_approach}}
## Acceptance Criteria
* {{criterion_1}}
```

## Comment Templates (B-series)

Plain text, posted through the Azure CLI or REST comment path.

| ID | Use | Template |
|----|-----|----------|
| B1 | Status Update | `Status Update - {{date}}` / `Progress: {{progress_summary}}` / `Completed:` list / `Next:` list / `Blockers: {{blockers_or_none}}` |
| B2 | State Transition | `Transitioning work item from {{old_state}} to {{new_state}}.` / `Reason: {{reason}}` / `{{conditional_notes}}` |
| B3 | Duplicate Closure | `Closing as duplicate of #{{original_id}}.` / `Reason: {{reason}}` / `Original: {{original_id}}` |
| B4 | Blocking Issue | `Blocking issue identified.` / `Blocked by: {{blocking_item}}` / `Impact: {{impact_description}}` / `Resolution path: {{resolution_path}}` |
| B5 | Request for Information | `Requesting clarification.` / `Questions:` numbered list / `Needed by: {{date_or_asap}}` |
| B6 | Sprint Rollover | `Rolling over to {{new_sprint}}.` / `Reason: {{reason}}` / `Remaining work: {{remaining_estimate}}` |
| B7 | PR Linked | `Pull request linked.` / `PR: {{pr_url}} - {{pr_title}}` / `Status: {{pr_status}}` |

`/` separates lines; leave a blank line between them.
