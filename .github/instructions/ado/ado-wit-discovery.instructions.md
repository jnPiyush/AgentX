---
name: 'ADO Work Item Discovery'
description: 'Instructions for discovering and summarizing Azure DevOps work items from search terms, documents, or user requests.'
applyTo: '**/.copilot-tracking/workitems/discovery/**'
---

# Azure DevOps Work Item Discovery

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/workitems/discovery/{scope-name}/`.

1. **Queries**: one keyword group per concept from the request or document;
   build `searchText` per the Search Keyword Protocol in
   `ado-wit-planning.instructions.md`; scope by `project` and optional `state` or
   `workItemType`. Record groups and scope in `planning-log.md`.
2. **Search** each group (WIQL-backed Azure CLI, review about 50 items), dedupe
   by ID, write raw results to `artifact-analysis.md`.
3. **Details** per unique item: Title, Type, State, AreaPath, IterationPath,
   AssignedTo, Tags, description preview, relationship counts.
4. **Group** by type, state and (if several) area path, with count, related-item
   cross-references and average age in days.
5. **Report** in `handoff.md`: scope (keywords, project, filters), type x state
   matrix, top matches with field preview, items needing review or with
   incomplete data, next steps (triage, sprint plan, execution). Route requested
   actions through the ADO Backlog Manager routing table.
