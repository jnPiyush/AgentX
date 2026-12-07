---
name: 'ADO: Triage Work Items'
description: 'Classify un-triaged Azure DevOps backlog items with priority, area path, and duplicate detection.'
---

Triage the current ADO project backlog per
#file:.github/instructions/ado/ado-backlog-triage.instructions.md.

1. Query items in New state missing priority or area path.
2. Classify type, priority and area path; flag high-confidence duplicates for closure and stale items (unchanged > 90 days).
3. Write the triage report to `.copilot-tracking/workitems/triage/`.
4. Apply changes only after approval (Partial autonomy).
