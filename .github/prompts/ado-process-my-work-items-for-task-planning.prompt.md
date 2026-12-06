---
name: 'ADO: Plan My Work Items'
description: 'Retrieve work items assigned to the current user and recommend a prioritized task plan.'
---

Build a task plan from the current user's assigned Azure DevOps work items.

1. Retrieve assigned, non-completed items via Azure DevOps CLI or REST.
2. Group by sprint (current, upcoming, backlog); sort by priority, then effort.
3. Flag items missing estimates, acceptance criteria or a parent; split large items into sub-tasks.
4. Write the plan to `.copilot-tracking/workitems/current-work/planning-log.md`.
5. Present the recommended order with reasons and a daily focus allocation.
