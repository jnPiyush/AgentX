# Mission Control 9.9.1 Functional Review

Date: 2026-12-02
Reviewed source baseline: `3c97a021` (`v9.9.1`).
Scope: Progress stage tasks, backlog drill-down and the other five tabs.
Outcome: changes recommended. No implementation code was changed.

## Findings

### R1 - P1: Chat-driven progress cannot display stage-wise tasks

[The local reader](../../../vscode-extension/src/views/missionControlWorkflow.ts#L161)
calls `readWorkflow` with `stages: []`. The parser only assigns tasks to stage
names supplied by that array, so all checklist items become `unplaced` and no
stage records are created. [The renderer](../../../vscode-extension/media/mission-control/workflow.js#L102)
then explicitly flattens local checklist items. Stage disclosures are only used
when a CLI task snapshot exists. A plan with stage headings is insufficient.

Read-only inspection using the production compiled reader on this workspace
returned `stageCount: 0`, `unplacedTasks: 5`, `completed: 3`.
Fix direction: read the active request's persisted stage structure and map its
tasks to those stages; preserve that structure in the no-CLI-task renderer.

### R2 - P2: Progress and Overview can show an unrelated execution plan

[Plan selection](../../../vscode-extension/src/views/missionControlWorkflow.ts#L143)
scans all `docs/execution/plans/EXEC-PLAN*.md`, sorts by modification time and
returns the first checklist-bearing plan. There is no active-request, issue or
loop association. Touching an unrelated plan can silently switch the displayed
work. This workspace currently resolves to `EXEC-PLAN-release-9.9.1.md`, rather
than selecting work by an explicit active-request association.

Fix direction: prefer the active request/task/thread's bound artifact; if several
unbound plans remain, make selection explicit rather than infer identity from
modification time.

### R3 - P2: Backlog fallback records cannot reliably be drilled into

[Issue listing](../../../vscode-extension/src/views/missionControlSources.ts#L58)
falls back to local JSON when CLI/provider listing fails, but retains only number,
title and status. [Opening a row](../../../vscode-extension/src/views/missionControlProvider.ts#L230)
passes only its number to `frontier.showIssue`.
[That command](../../../vscode-extension/src/commands/showIssue.ts#L12) always
executes `issue get`; [the CLI](../../../.frontier/runtime/cli/issue-sync.ps1#L3)
then uses the configured provider, not the source of the displayed record.
With a disconnected provider, the list succeeds from local records but opening
one fails again. If identities differ, the same number can open a different
provider issue.

There is also no in-dashboard hierarchy drill-down: rows open an Output channel
with issue fields/body, and the dashboard model carries no parent/child relation.
Whether hierarchical expansion is the intended interaction needs confirmation
before implementation; the source-routing defect does not.

Fix direction: retain source-qualified issue identity, use the same source for
detail loading and expose loading/error/detail state rather than a context-free
number-only action.

### R4 - P2: Closed Done work disappears from the status board

[The source](../../../vscode-extension/src/views/missionControlSources.ts#L58)
filters `state === 'closed'` out of both provider and local records before
building the shared issue model. [The Progress board](../../../vscode-extension/media/mission-control/workflow.js#L83)
uses only that filtered array, although it includes a Done column. Closed Done
issues therefore vanish instead of appearing as completed work. Open issues with
a Done project status can appear, so the defect specifically concerns closed
records, not every possible Done issue.

Fix direction: distinguish an open backlog view from the board's lifecycle data;
retain closed records for completed-work reporting with appropriate limits.

### R5 - P2: Overview marks Build done without completed build tasks

[The local journey model](../../../vscode-extension/src/views/missionControlModel.ts#L110)
sets `built` from `iteration >= minIterations` whenever a loop is active,
ignoring unfinished checklist items in that branch. With an active loop at its
minimum and zero of several plan tasks complete, Overview still marks Build
done. Iteration count is not evidence that implementation work is complete.

Fix direction: use task/stage completion evidence, and present minimum loop
iterations as an independent review/quality gate rather than build completion.

### R6 - P2: Telemetry omits patch edits and their input size

[The tool classifier](../../../vscode-extension/src/views/missionControlTelemetry.ts#L33)
recognizes older replacement tools but not `apply_patch`. Such calls fall into
Other tools. [Input accounting](../../../vscode-extension/src/views/missionControlTelemetry.ts#L74)
also ignores the `input` field holding patch content.

Read-only metadata inspection of the current production transcript found 40
`apply_patch` calls. Parsing the same transcript with the production telemetry
reader returned no `edits` group. Patch content is also excluded from its token
estimate. This is a categorization/accounting defect even though all token
figures are clearly labeled estimates.

Fix direction: recognize the current patch tool and account for its input once;
cover both current and older tool schemas without double-counting.

### R7 - P2: Optional tabs remain loading forever with no workspace

[The no-workspace source branch](../../../vscode-extension/src/views/missionControlSources.ts#L115)
returns without telemetry, graph or library data. The
[Telemetry](../../../vscode-extension/media/mission-control/telemetry.js#L68),
[Visuals](../../../vscode-extension/media/mission-control/visuals.js#L174) and
[library](../../../vscode-extension/media/mission-control/packs.js#L62)
renderers interpret absent data only as loading. No later read can supply it
without a workspace, so these tabs show permanent spinners/messages instead of
an actionable unavailable state.

Fix direction: distinguish loading from unavailable/error and show the workspace
requirement consistently across tabs.

## Tab Coverage

| Tab | Review Result | Runtime Limit |
| --- | --- | --- |
| Overview | R2 and R5; traced plan, journey, next action, loop history and navigation | Live command execution not certified |
| Progress | R1-R4; traced stage parsing, local fallback, board and issue-open route | No live extension-host click-through |
| Telemetry | R6 and R7; parsed this session's real transcript with production reader | Session-picker/live refresh not browser-verified |
| Visuals | R7; inspected graph reader, drawing, search/selection and build/open routing | Did not install graphify or execute a graph build |
| Skills & packs | R7 in library; inspected filtering, file-open routing and plugin actions | Did not install, enable, disable or uninstall plugins |
| Setup | Traced facts, Refresh and workflow-command routing; no additional confirmed defect in that slice | Workspace initialization/commands not extension-host verified |

## Verification

- TypeScript: `tsc -p vscode-extension/tsconfig.json --noEmit --pretty false` passed.
- JavaScript: `node --check` passed for all eight Mission Control browser scripts.
- Production local-workflow reader and transcript reader were inspected against
  existing workspace data without changing that data or invoking suites.
- No unit, integration, coverage or E2E suite was run during this review.
- Browser tools do not expose the running VS Code extension webview; no visual,
  accessibility or end-to-end command certification is claimed.
- Repository graph lookup was unavailable because this checkout is not registered
  for that capability; current source was used instead, without initialization.

## Recommended Repair Order

1. Establish active-request/artifact identity and preserve stage/task structure.
2. Make backlog detail source-aware; agree on Output details versus hierarchical
   dashboard drill-down, and retain completed items for the status board.
3. Correct journey completion evidence and current telemetry tool classification.
4. Add explicit unavailable states for optional tabs; then verify all six tabs
   inside a real extension host, including commands and primary interactions.

Compound Capture: recorded in
[the source-contract learning](../learnings/LEARNING-mission-control-source-contracts.md).