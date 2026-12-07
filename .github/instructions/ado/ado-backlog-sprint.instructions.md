---
name: 'ADO Backlog Sprint Planning'
description: 'Instructions for running an Azure DevOps sprint planning workflow for a team iteration.'
applyTo: '**/.copilot-tracking/workitems/sprint/**'
---

# Azure DevOps Sprint Planning

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/workitems/sprint/{iteration-kebab}/`.

1. **Team context**: list team iterations, pick the target (current or
   user-specified), get items already in it. Take capacity from an existing
   `planning-log.md`, else ask. Record iteration path, dates and capacity in
   `planning-log.md`.
2. **Candidates**: get the priority-ordered backlog and full details for the top
   items; drop items with unresolved blockers or no acceptance criteria. Record
   Priority, Story Points or Effort, AreaPath, AssignedTo and Blocked in
   `artifact-analysis.md`.
3. **Dependencies**: flag children of unresolved parents, Related and Blocking
   links, and items with no estimate.
4. **Plan**: by priority within capacity, propose committed and stretch items,
   compare total effort with capacity, and write entries with
   `System.IterationPath` updates to `work-items.md`. Partial autonomy: wait for
   confirmation.
5. **Execute**: apply iteration path updates, comment on each committed item with
   template B1 (Status Update), and write `handoff.md`: sprint name and dates,
   committed items with IDs and estimates, stretch items, committed points vs.
   capacity, deferred items with reasons.
