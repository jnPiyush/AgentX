---
name: 'ADO Update Work Items'
description: 'Instructions for executing work item create and update operations from a finalized handoff file.'
applyTo: '**/.copilot-tracking/workitems/execution/**'
---

# Azure DevOps Work Item Execution

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/workitems/execution/{YYYY-MM-DD}/`. Checkbox
state in `handoff.md` makes execution resumable.

1. **Load**: read `handoff.md` (user-given or most recent), confirm project and
   repository match, resolve optional AreaPath and IterationPath from
   `work-items.md`, apply the sanitization guards, detect content format. Record
   context in `planning-log.md`.
2. **Create** each unchecked `(Create)` entry in order: build `fields` from
   `ado-interaction-templates.instructions.md`, create with Azure CLI, record the
   new ID in `planning-log.md`, check the box. Partial autonomy: present each
   create first.
3. **Update** each unchecked `(Update)` entry: confirm the item still exists,
   patch changed fields only, check the box. Partial autonomy: present state
   changes first.
4. **Link** each `Relationships` entry in `work-items.md` using the ID map in
   `planning-log.md`; record linked pairs.
5. **Comment** with B-series templates from
   `ado-interaction-templates.instructions.md`.
6. **Summary** in `handoff.md`: created IDs with links, updated IDs with fields,
   linked pairs, skipped items with reasons, errors. On failure, record the error
   and continue with the remaining items.
