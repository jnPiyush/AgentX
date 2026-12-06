---
name: 'ADO: Execute Work Item Updates'
description: 'Process a finalized handoff file to create, update, and link Azure DevOps work items.'
---

Execute the current planning handoff per
#file:.github/instructions/ado/ado-update-wit-items.instructions.md.

1. Load the newest `handoff.md` under `.copilot-tracking/workitems/`.
2. Apply content sanitization guards before every ADO API call.
3. Process (Create) entries, then (Update) entries, then relationships; comment on updated items with the interaction templates.
4. Record created ADO IDs in `planning-log.md`; write an execution summary to `handoff.md`.
