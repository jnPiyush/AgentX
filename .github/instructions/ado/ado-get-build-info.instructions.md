---
name: 'ADO Get Build Info'
description: 'Instructions for querying Azure DevOps build pipelines and linking build results to work items.'
applyTo: '**/.copilot-tracking/pr/**'
---

# Azure DevOps Build Information

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/pr/`.

1. **Context** to `planning-log.md`: build ID or pipeline, repository, branch,
   project, PR ID and work item IDs when known.
2. **Status** to `artifact-analysis.md` (Azure CLI, `web` tool or REST): result
   (succeeded, failed, running, canceled), stages and tasks, start, finish,
   duration, trigger (commit SHA, PR ID, manual).
3. **Failures**: failing stage and task, error messages, log preview, mapped
   source paths.
4. **Work items**: find items linked to or tagged with the branch or PR (WIQL on
   branch or feature name); record IDs in `planning-log.md`.
5. **Link** build artifacts to items through REST only when the user asks;
   Partial autonomy: confirm first. Record results in `planning-log.md`.
6. **Report** in `handoff.md`: status, duration, trigger, per-stage result,
   failure detail, associated items with status, next steps (re-run, fix code,
   update items).
