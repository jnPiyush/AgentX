---
name: 'ADO Create Pull Request'
description: 'Instructions for validating a branch and creating an Azure DevOps pull request with linked work items.'
applyTo: '**/.copilot-tracking/pr/**'
---

# Azure DevOps Pull Request Creation

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/pr/new/`.

1. **Context** to `planning-log.md`: source branch, target branch (default
   main or develop), repository, project, title (default from branch name),
   work item IDs (from `planning-log.md` or the user), reviewers.
2. **Validate** to `artifact-analysis.md`: source exists and has commits not on
   target; no open PR for the same pair; present options on conflict.
3. **Reviewers**: resolve identity GUIDs through REST when required; record them
   in `planning-log.md`.
4. **Description** from commits, changed files and linked items, in the detected
   content format:

   ```markdown
   ## Summary
   {{summary_of_changes}}

   ## Related Work Items
   * #{{work_item_id}} - {{work_item_title}}

   ## Testing
   {{testing_notes}}

   ## Notes
   {{additional_notes}}
   ```

5. **Create**: Partial autonomy: present title, description, reviewers and
   linked items and wait for approval. Create through REST or the MCP PR tool,
   link work items at creation (else REST), write PR URL and ID to `handoff.md`.
6. **After**: comment on each linked item with template B7 (PR Linked); add to
   `handoff.md` the linked items, reviewers, branches and draft status.
