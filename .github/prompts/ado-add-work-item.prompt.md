---
name: 'ADO: Add Single Work Item'
description: 'Create a single Azure DevOps work item from a user description with the appropriate type and fields.'
---

Create one Azure DevOps work item from the user description, composing fields with
#file:.github/instructions/ado/ado-interaction-templates.instructions.md.

1. Pick the type (Bug, User Story, Task, ...); confirm the ADO project and process template.
2. Check for duplicates via Azure CLI or WIQL discovery; stop if one exists.
3. Compose fields with the matching A-series template; detect Markdown vs HTML format.
4. Create via the Azure CLI ADO provider flow; return the work item ID and URL.
