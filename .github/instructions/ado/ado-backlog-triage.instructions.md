---
name: 'ADO Backlog Triage'
description: 'Step-by-step instructions for running an Azure DevOps backlog triage workflow.'
applyTo: '**/.copilot-tracking/workitems/triage/**'
---

# Azure DevOps Backlog Triage

Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.

State lives in `.copilot-tracking/workitems/triage/{YYYY-MM-DD}/`.

1. **Query**: items in state `New` with no area path (WIQL). Skip items that
   already have both `Priority` and `AreaPath`. Record full details in
   `artifact-analysis.md` keyed by WI[NNN].
2. **Classify** into `work-items.md`:
   - Type: recommend a change when content does not match (bug, story, task).
   - Priority: P1 production-blocking, security or data loss; P2 user-facing
     regression or contract violation; P3 degraded experience or tech debt;
     P4 minor improvement.
   - Area Path: map from component, team or module keywords; else flag for
     manual assignment.
   - Tags: append keywords from title and description.
3. **Duplicates**: search with keywords from the title and first two sentences
   of the description and assess similarity per the planning spec. For Match,
   propose "Close as Duplicate" and record the target ID in
   `artifact-analysis.md`.
4. **Stale**: propose a `stale` tag when `System.ChangedDate` is over 90 days
   old; flag `Active` items with no sprint or remaining work.
5. **Report** in `handoff.md`: total triaged, type and priority changes,
   duplicates with target IDs, stale items, items needing manual area paths.
   Partial autonomy: wait for approval before any field update. Full autonomy:
   apply all non-duplicate updates, then report.
