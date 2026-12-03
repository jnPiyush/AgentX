# Mission Control Functional Repairs

## Purpose / Big Picture
Repair R1-R7 from the Mission Control 9.9.1 review and the reported graphify
detection/install failure. Keep the existing six-tab design and command safety.
No release version bump, commit, tag, publication or workstation install is part
of this request.

## Progress
- [x] Reuse source-grounded review and start the required quality loop.
- [x] Repair graph tool discovery and confirmed installation.
- [x] Preserve selected plan identity and stage/task grouping.
- [x] Add source-aware backlog details and completed-work data.
- [x] Repair journey evidence, telemetry and unavailable states.
- [x] Add regression cases and complete implementation checks.

Independent review and loop completion are recorded in the runtime evidence,
after these implementation milestones; test execution remains a separate offer.

## Decision Log
- Alternative: infer the active plan from modification time. Rejected because
  unrelated file changes silently switch request identity. Prefer persisted
  active bindings, otherwise offer explicit plan selection.
- Alternative: only prepare a graphify command in a terminal. Rejected because
  Install promises an action that never runs. Use a confirmed process with
  progress/errors, discover user tool locations, and recheck after installation.
- Preserve the existing graphify version pin and provider/trust boundaries.
- Backlog details stay in Mission Control, retain source identity and show
  associated child records when persisted relationships are available.
- Test suites remain separate from loop validation and require explicit consent
  after successful completion. Browser verification uses the real renderer;
  unavailable extension-host prerequisites must be disclosed.

## Plan of Work
Implement narrowly scoped adapter, provider and renderer repairs, extending the
existing Mission Control test files. Validate each slice with the extension
typecheck or browser-script parsing before proceeding. Recheck all tab states,
perform independent review, then complete the loop and offer the focused suite.

## Validation and Acceptance
Validation command: portable Node running TypeScript with
`-p vscode-extension/tsconfig.json --noEmit --pretty false`.
Required outcomes: stage groups without CLI tasks; stable explicit plan identity;
source-aware issue details including local fallback; visible closed Done work;
no fabricated build completion; current patch-tool accounting; actionable
unavailable states; graph discovery independent of startup PATH; install progress
and real error reporting, never an unexecuted terminal command.

## Artifacts and Notes
Requirements: `docs/artifacts/reviews/REVIEW-mission-control-9.9.1.md`.
Compound Capture will extend the existing source-contract learning before final
review. Evidence belongs under `build/mission-control-repairs/`, not loop state.

Implementation checks: TypeScript compile passed. A browser preview using the
production scripts exercised plan selection, stage tasks, local issue/child
details, graph-node navigation, all six tabs and no-folder states. At 390px,
the discovered search-height and toolbar-overflow defects were repaired. An axe
WCAG A/AA audit was performed with explicit light-theme fixture colors.
The preview uses labeled fixture issue/telemetry/graph data and inert host actions;
it is not a live extension-host or real graphify installation certification.
Suites have not run during the loop. No version, package, tag or commit changed.

Initial independent review requested five repairs: actual body-based parent
metadata, CLI-independent local-plan integration, provider mock key, stale journey
fixtures, and in-flight installation cancellation. These were addressed with
compiled regressions. A read-only compiled-adapter probe returned no-runtime,
local stages, no task/loop data and zero CLI calls; the browser displayed the same
no-runtime stage path. Final review results remain in runtime evidence.