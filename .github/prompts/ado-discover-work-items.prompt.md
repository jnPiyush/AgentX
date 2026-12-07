---
name: 'ADO: Discover Work Items'
description: 'Search for Azure DevOps work items matching a topic, keyword set, or user request.'
---

Find existing Azure DevOps work items for the current request per
#file:.github/instructions/ado/ado-wit-discovery.instructions.md.

1. Extract keyword groups from the input or attached document.
2. Search via Azure CLI or WIQL; fetch full details for candidates.
3. Group by type, state and area; write the discovery report to `.copilot-tracking/workitems/discovery/`.
4. Present findings and next steps.
