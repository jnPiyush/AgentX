---
name: 'ADO: Get Build Info'
description: 'Query Azure DevOps build pipeline status and failure details, optionally linking results to work items.'
---

Report build pipeline information for a build ID, pipeline name, PR or branch per
#file:.github/instructions/ado/ado-get-build-info.instructions.md.

1. Get status, stage timeline and duration; extract failure details if failed.
2. Find associated work items; link build artifacts only after user confirmation.
3. Write the build report to `.copilot-tracking/pr/handoff.md`.
