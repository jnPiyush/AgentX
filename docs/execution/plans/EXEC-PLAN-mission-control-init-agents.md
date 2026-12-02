# Mission Control Initialization and Chat Progress

## Purpose / Big Picture
Resume ask `20261202-1255-fix-mission-control-init-agents` from F2. Preserve
F1 initialization changes and make Mission Control reflect agent-produced work.

## Progress
- [x] Recover approved ask, branch and active quality loop.
- [x] Implement F2 chat-driven fallback and author its dedicated regression check.
- [x] Implement F3 Progress view with backlog, plan and loop progress.
- [x] Implement F4 editor-only Mission Control launcher.
- [x] Implement F5 workspace agent deduplication.
- [x] Complete independent review, non-test gates and release documentation.
- [ ] Offer scoped post-loop tests and record the actual result.

## Decision Log
- Preserve explicit task records; absence of one is not absence of work.
- Infer progress only from issues, local execution plans and quality-loop data,
  not from arbitrary chat transcripts. Plan presence does not prove approval.
- Preserve the existing active quality loop; no nested or replacement loop.
- The saved F2 pass flag predates its source implementation and is not fresh
  verification evidence. Use the requested dedicated chat check after consent.
- Watch work artifacts only while the dashboard is open, debounce changes,
  resolve private state, and rebind watchers when the selected root changes.

## Plan of Work
Implement each remaining feature locally, compile after source edits, then run
advisory scrub and independent review. Document behavior in existing release
notes and extension documentation. Keep test suites outside the quality loop.

## Validation and Acceptance
Validation command: direct TypeScript compiler on `vscode-extension/tsconfig.json`.
F2 suite: `out/test/views/missionControlChat.test.js` using the existing mocked
VS Code Mocha runner. F3-F5 use their focused view and command regression files.
Test execution requires post-loop user consent; authored tests are not passes.

## Artifacts and Notes
Approved scope and feature checks live in the ask plan and project feature list.
Final compile exit: 0. Independent final review: approved, zero HIGH/MEDIUM,
one LOW duplication advisory. Required iteration preflight: passed, seven checks
executed and one reused; suites not run. A local test fixture named `context`
was renamed to avoid ambiguity with Mocha registration during static checks.
Optional repository graph sync was unavailable because this checkout is not
registered for the context capability; no initialization was performed.
No commit, push, dependency addition or extension installation is authorized.