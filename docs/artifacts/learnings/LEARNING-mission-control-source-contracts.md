# Mission Control Source Contracts

- 2026-12-02: Stage grouping requires stage identities in both the data adapter
  and renderer. Passing an empty stage list to the plan parser permanently loses
  grouping; a UI-only change cannot recover it.
- 2026-12-02: A fallback list must retain each record's source-qualified identity
  so detail navigation uses the same source. Reopening a local issue number
  through the configured remote provider breaks the offline fallback contract.
- 2026-12-02: Do not infer request identity from the newest plan or implementation
  completion from minimum loop iterations. Artifact association, task completion
  and quality-gate progress are separate facts.
- 2026-12-02: Audit transcript classification against actual tool names and
  argument fields. The current transcript contains `apply_patch` inputs that the
  9.9.1 classifier does not count as edits or include in input token estimates.

Evidence and validation limits:
[Mission Control 9.9.1 review](../reviews/REVIEW-mission-control-9.9.1.md).

- 2026-12-02: Preparing a terminal command with `sendText(..., false)` is not an
  installation. Installer actions need consent, actual bounded process execution,
  visible failures and post-install discovery. The extension host's startup PATH
  may omit uv's user bin even after a successful install.
- 2026-12-02: A shared horizontal search-field flex basis becomes its height when
  reused directly inside a column section. Browser checks caught a 320px-tall
  Visuals field and an overflowing Skills toolbar; keep column fields bounded
  and let toolbars wrap. Use actual VS Code theme tokens in external previews.
- 2026-12-02: Task-bundle hierarchy is persisted as an exact `- Parent Issue: #N`
  body line, not necessarily a numeric JSON field. Exercise that real adapter
  format in renderer regressions. Local progress must pass source, model and
  renderer gates independently of CLI availability; a parser-only test misses it.
- 2026-12-02: Long-running confirmed installs need separate in-flight cancellation,
  not just modal decline. Pass an abort signal to the child and check cancellation
  before subsequent bootstrap phases; never emit success after cancellation.

Repair evidence and limits:
[Functional repair plan](../../execution/plans/EXEC-PLAN-mission-control-functional-repairs.md).