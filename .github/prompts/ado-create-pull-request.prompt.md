---
name: 'ADO: Create Pull Request'
description: 'Create an Azure DevOps pull request with a structured description and linked work items.'
---

Create an Azure DevOps PR for the current branch per
#file:.github/instructions/ado/ado-create-pull-request.instructions.md.

1. Gather source/target branch, project and repository; validate the branch; check for open PRs.
2. Resolve reviewers via the Azure CLI or REST flow in the instruction file.
3. Description sections: Summary / Related Work Items / Testing.
4. Get approval, create the PR, link work items and add a B7 comment on each.
5. Write the PR URL and details to `.copilot-tracking/pr/new/handoff.md`.
