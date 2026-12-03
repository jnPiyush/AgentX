<!-- hve-document: {"kind": "testStrategy", "sha256": "e7ea944e19ead1ccadeb4fb9a2455a156b001fc9417663a1379c8072a2a3ec5d", "slug": "meta-harness-p1-p3", "source": "builtin:test-strategy@1"} -->
<!-- hve-template: testStrategy@1 -->
# Test Strategy

<!-- hve-section: context -->
## Context and Quality Objectives
- Product: Frontier (this repository), meta_harness adoption increment P1 (durable task
  records) and P3/C21 (full-body skill accounting). Code is on branch
  `feat/meta-harness-p1-p3` in worktree `.worktrees/mh-p1p3` (base 2b6fedf9), uncommitted.
- Owner: repository maintainer (signs off risk). Status: planned; feature checks executed;
  regression suites authored but not run (declined on 2026-11-27: no explicit consent).
- Linked: technical design `.aria/asks/20261127-1601-adopt-meta-harness-concepts/design/technical-design.md`
  (AC1-AC9, RC1-RC5); branch plan `docs/execution/plans/EXEC-PLAN-meta-harness-p1-p3.md`;
  parent plan `docs/execution/plans/EXEC-PLAN-meta-harness-adoption.md`.
- Quality objectives:
  - Every AC1-AC9 feature check exits 0 on the branch (met).
  - Code-quality rubric >= 80 with zero HIGH/MEDIUM findings (met: 86, review r2).
  - Strict install-manifest verify exits 0 (met; repeat after rebasing onto 9.9.0).
  - RC1-RC5 suites exit 0 on Windows with PowerShell 7.4+ before merge (open).
  - No command writes a schema-invalid task record (RC1 schema assertions).

<!-- hve-section: scope -->
## Test Scope and Exclusions
In scope:
- `scripts/task-records.ps1` and `scripts/task-records-store.ps1`: nine actions, exit codes
  0/1/2, the design's error codes and messages, compare-and-swap, store lock, caps,
  plan-path containment, fail-closed reads.
- Provenance `tasks` component; `frontier task` route; read-only MCP `frontier_task`.
- `scripts/recommend-skills.ps1` `-Basis full|summary`, measured tokens, SHA-256, deferral
  reasons and additive receipt fields.
- Registration: copy-assets bundle, core pack manifest, install manifest.

Exclusions:
- P2 and P4-P8: later asks.
- UI: this increment has none.
- MCP mutations: non-goal by design.
- Network or shared file systems: records are local state.
- More than 500 records: a hard cap.
- PowerShell binder errors (a flag without a value) exit 1 without JSON: a documented limitation,
  not tested as usage errors.

<!-- hve-section: risks -->
## Risk-Based Coverage
| Risk | Impact | Likelihood | Priority | Coverage |
|------|--------|------------|----------|----------|
| R1 lost update between concurrent writers | High | Medium | P1 | RC1 two-writer case; AC2 |
| R2 plan path escapes the workspace | High | Low | P1 | RC1 escape cases incl. junction; AC5 |
| R3 corrupt record rewritten or hidden | High | Low | P1 | RC1 corrupt case; AC5; RC3 provenance failed |
| R4 acceptance survives a plan edit | High | Medium | P1 | RC1 revision-bound and missing-plan cases; AC4 |
| R5 unbounded record growth | Medium | Medium | P2 | RC1 session, decision, stage and record caps; record-too-large |
| R6 MCP tool mutates or injects flags | High | Low | P1 | ac9 build() probe (incl. U+2013); repository test open (Q2) |
| R7 skill budget under-reported (C21) | Medium | High before fix | P1 | RC2 full basis, LF SHA-256, deferral reasons; AC7, AC8 |
| R8 default loadouts shrink silently | Low | High | P3 | FEATURES note; RC5 invariants |
| R9 installed layout drifts | Medium | Medium | P2 | ac9 -Manifest strict verify; copy-assets --check |

<!-- hve-section: levels -->
## Test Levels and Types
- Acceptance (feature checks): AC1-AC9 scripts in the ask's `verify/` folder; CLI-level,
  throwaway workspaces; owner: implementing engineer.
- Integration (behavior suites, process level through `pwsh -File`):
  - RC1 `tests/runtime/task-records-behavior.ps1` (18 cases);
  - RC2 `tests/skills/skill-accounting-behavior.ps1` (fixture registry);
  - RC3/RC4 `tests/harness/frontier-hve-adoption.test.cjs` (provenance tasks states, parity list);
  - RC5 `tests/skills/plugin-architecture.test.cjs` (unchanged, must still pass).
  Owner: engineer; the maintainer decides when they run.
- Unit: none; the scripts are thin CLIs and the suites exercise them end to end.
- Review: independent code review against `evaluation/rubrics/code-quality.md`
  (r2 approved).
- Exploratory: reviewer CLI probes (unknown stage, unavailable plan, decision eviction),
  recorded in the ask's `build/review.md`.

<!-- hve-section: environments -->
## Environments and Test Data
- Windows 11 with PowerShell 7.6 (7.4+ needed for `Test-Json` draft 2020-12), Node 24, and
  Git 2.44+.
- Repository-mode state goes under a temporary workspace. The two PowerShell suites remove
  `FRONTIER_STATE_*` and `FRONTIER_WORKSPACE_ROOT` for child processes only, never by
  setting them to empty.
- Test data is synthetic: generated ids, ASCII and U+00E9 text, hand-seeded valid records.
  No user data and no secrets.
- Isolation: every suite creates a GUID-named temporary workspace and removes it in
  `finally`. The junction or symlink case removes its link in its own `finally`.
- Linux and macOS: the suites are written to be portable (SymbolicLink instead of Junction)
  but have not been executed there.

<!-- hve-section: automation -->
## Automation and Execution
- Suites, run from the branch root:
  - `pwsh -NoProfile -File tests/runtime/task-records-behavior.ps1`
  - `pwsh -NoProfile -File tests/skills/skill-accounting-behavior.ps1`
  - `node --test tests/harness/frontier-hve-adoption.test.cjs tests/skills/plugin-architecture.test.cjs`
- Feature checks, run from the main checkout:
  `pwsh -NoProfile -File .aria/asks/20261127-1601-adopt-meta-harness-concepts/verify/acN.ps1`
  for N = 1..9; `ac9.ps1 -Manifest` adds the strict manifest check.
- CI: none of the three suites is registered in `.github/workflows/quality-gates.yml` yet
  (open question Q1).
- Reporting: suites print `[PASS]`/`[FAIL]` lines and exit non-zero on any failure.
- Runtime: the RC1 suite starts about 160 `pwsh` processes (the session cap alone needs 53;
  record-too-large needs about 30), so expect several minutes on Windows.
- Flaky handling: the two-writer race accepts `stale-revision` or `store-busy` for the losing
  writer and nothing retries. Treat a flaky result as a defect to debug, not a reason to rerun.

<!-- hve-section: nonfunctional -->
## Non-Functional Testing
- Security. Threshold: no escape succeeds, and every rejection exits 1 with its documented
  code. Scenarios:
  - plan-path containment: `../`, absolute, drive letter, backslash, junction;
  - device-name ids;
  - strict JSON: duplicate keys rejected, size caps;
  - MCP `build()` rejects non-read actions, unknown keys, bad ids, and requests that start
    with whitespace, `-` or U+2013 to U+2015.
- Resilience:
  - exactly one of two concurrent writers wins;
  - atomic replace leaves no `*.tmp`;
  - a corrupt record stays byte-identical after any command;
  - a lock held for more than 5 s gives `store-busy`.
- Performance: records are capped at 131,072 bytes and the store at 500 records, which
  bounds a scan at about 1-3 MiB (design estimate). No timing threshold is asserted
  (open question Q3).
- Accessibility: not applicable; this increment has no UI.

<!-- hve-section: gates -->
## Entry, Exit and Defect Criteria
- Entry: quality loop complete with independent approval, and feature checks pass. Both met:
  7 iterations, r2 approved at 86/100.
- Exit for merge:
  - all three suite commands exit 0 on Windows;
  - CI registration is decided (Q1);
  - the strict manifest verify exits 0 after rebasing onto the 9.9.0 commit.
- Severity:
  - HIGH: data loss, path escape, self-approval or wrong acceptance;
  - MEDIUM: contract deviation (exit code, error code or message) or a missing required
    regression case;
  - LOW: cosmetic, or a documented limitation.
  HIGH and MEDIUM block merge.
- Risk acceptance: the repository maintainer. Currently held as LOW advisories:
  - binder errors exit 1;
  - a symlinked record reports `internal` on show;
  - the store scan parses every `*.json`;
  - MCP `build()` is covered only by ac9;
  - scrub flags the comment wording at `tests/runtime/task-records-behavior.ps1:90`.

<!-- hve-section: traceability -->
## Traceability and Evidence
| AC | Planned regression (not run) | Executed evidence | Owner |
|----|------------------------------|-------------------|-------|
| AC1 durable identity | RC1 happy path, schema | ac1 exit 0 | Engineer |
| AC2 CAS and usage errors | RC1 usage, stale, two writers, create-exists | ac2 exit 0 | Engineer |
| AC3 advisory `where` | RC1 happy path (continue, new-task), corrupt (invalid count) | ac3 exit 0 | Engineer |
| AC4 revision-bound acceptance | RC1 acceptance, missing tasks/stages/plans | ac4 exit 0 | Engineer |
| AC5 containment, fail-closed | RC1 escapes, corrupt, ids, caps, record-too-large | ac5 exit 0 | Engineer |
| AC6 provenance `tasks` | RC3 provenance states in the cjs test | ac6 exit 0 | Engineer |
| AC7 full basis | RC2 full basis, oversized deferral, fixture CRLF/unreadable | ac7 exit 0 | Engineer |
| AC8 summary basis | RC2 summary basis, unknown basis | ac8 exit 0 | Engineer |
| AC9 registration, MCP, manifest | RC4 parity, RC5 unchanged | ac9 -Manifest exit 0 | Engineer |

- Executed evidence:
  - feature checks only: `.aria/asks/20261127-1601-adopt-meta-harness-concepts/test/regression-feature-checks.log`;
  - the loop completion log, archived under the worktree's `.frontier/state/loop-evidence/complete/`.
- Planned, not executed: the RC1-RC5 suites. They are recorded as declined, which is not a pass.
- Open questions:
  - Q1 (maintainer): register the two PowerShell suites and the cjs tests in CI.
  - Q2 (engineer): add a repository regression test for the `frontier_task` `build()` boundary.
  - Q3 (architect): set a scan-time threshold if real counts approach the caps.