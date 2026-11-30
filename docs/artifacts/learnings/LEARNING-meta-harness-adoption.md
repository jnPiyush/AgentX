# Learning: Comparing Related Harnesses

Date: 2026-11-27
Scope: Comparison, adoption planning and the P0 inventory; no live certification.

## Verified Findings

- Pin both repositories and distinguish dirty release metadata from local HEAD.
  This comparison used upstream `e11ce15526eca1d17e60c1ad10937ae9659d0dc3`
  and local `2b6fedf9a9122300f278bd19089dae05c7df589b` plus inspected worktree files.
- Related branding does not imply equivalent enforcement or license permission.
  Upstream extension metadata declares `UNLICENSED`; redistribution needs a
  file-level permission and third-party attribution check.
- The [pinned inventory](../../execution/plans/meta-harness-inventory.json) pairs
  source paths with Git blob IDs and indexes tracked notices. An example pack or
  imported skill can carry a separate notice even when the extension manifest
  itself is unlicensed. Inspect those records before selecting code for reuse.
- Check controlling source when documentation conflicts. Upstream README says
  2,000 skill tokens, but its pinned categories configuration sets 32,000;
  its comparison sorter reports cost without using cost as a ranking key.
- Distinguish recommendation from enforcement. Frontier recovery advice already
  implements R0-R7; a printed escalation message is not proof of a native pause.
- Budget actual host payloads. Frontier's compact-summary estimate in skill
  ranking is not proof that a later full-body skill read consumes only 25%.
- External activity is observation, not authorization or verification. Tolerant
  Copilot-log parsing is appropriate for views, not authoritative loop records.
- Preserve Frontier's separate post-loop test consent when adapting an upstream
  feature loop that executes locked test commands internally.
- When graph context rejects an uninitialized checkout, report that limitation
  and inspect source; do not initialize a workspace merely to satisfy an example.

## Evidence

[Comparison and phased adoption plan](../../execution/plans/EXEC-PLAN-meta-harness-adoption.md)
contains current local owner links and immutable upstream source references.

## Increment P1/P3: Task Records and Full-Body Skill Accounting

Date: 2026-11-27
Scope: branch `feat/meta-harness-p1-p3` (worktree `.worktrees/mh-p1p3`, base 2b6fedf9);
quality loop complete, independent review r2 approved at 86/100; suites not run.

- Isolate feature work from a dirty release checkout with a worktree from a
  pinned HEAD. Install manifests, loop fingerprints and code-quality scopes then
  see only the feature's changes. A fresh worktree lacks gitignored build inputs;
  restore them offline (`npm ci --offline --ignore-scripts`, then `copy-assets.js`)
  before delivery preflight.
- Match the hash convention already committed in `install-manifest.json`. At
  2b6fedf9 the entries hash raw working-tree bytes (CRLF under autocrlf). An
  LF-snapshot regeneration rehashed 364 entries; in-place `generate` changed
  only the edited files and one already-stale entry. Diff added, removed and
  changed entries against HEAD before keeping a regenerated manifest.
- An MCP tool's `inputSchema` is not a security boundary here: the call handler
  passes raw arguments to `build()`. Enforce the allowed actions, keys and value
  patterns inside `build()`. PowerShell also reads U+2013, U+2014 and U+2015 as
  parameter prefixes, so reject them along with `-` and leading whitespace.
- Review evidence must be the rubric JSON with `dimensions`; a verdict-only file
  breaks `loop review-packet`. Two reviewer sub-agents returned nothing; a
  bounded, write-first brief with explicit read ranges produced the review.
- Design RC lists are the regression contract: every error code in the design
  table needs a case. Expensive caps can be seeded with hand-written valid
  records (a full journal, 500 copies), which also proves manual recovery edits
  stay readable.
- PowerShell variables are case-insensitive. A check prelude variable collided
  with a caller's variable; use distinctive names and a `trap` for temp cleanup.
- The ask contract's `paths.evidence` (`<ask>/loop/evidence`) is loop state.
  Keep self-run stage evidence under `<ask>/<stage>/` instead.

Evidence: `docs/execution/plans/EXEC-PLAN-meta-harness-p1-p3.md` (on the branch until it
merges), [TEST-STRATEGY-meta-harness-p1-p3.md](../../testing/TEST-STRATEGY-meta-harness-p1-p3.md),
and the ask's `build/review.md`.