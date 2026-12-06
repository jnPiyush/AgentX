---
title: Quality loop operations
description: Prepare loops faster without weaker gates, handle advisory lint, and recover evidence verification.
---

## Faster loop preparation without weaker gates

VS Code: **Frontier: Iterative Loop** menu (`preflight`, `review-packet`,
`boundary-review`, `timing`). MCP: `frontier_loop_prepare` with that action.

```powershell
.\.frontier\runtime\frontier.ps1 loop preflight --json
.\.frontier\runtime\frontier.ps1 loop review-packet --stage boundary --requirements docs\contract.md
.\.frontier\runtime\frontier.ps1 loop review-packet --requirements docs\contract.md
.\.frontier\runtime\frontier.ps1 loop reviewer-check --packet <generated-packet-path> --reviewer <id>
.\.frontier\runtime\frontier.ps1 loop timing --phase implementation
.\.frontier\runtime\frontier.ps1 loop timing --phase waiting
.\.frontier\runtime\frontier.ps1 loop timing --stop
.\.frontier\runtime\frontier.ps1 loop timing --json
```

- `docs\contract.md` stands for any existing workspace-relative requirements file.
  Preparation writes only under the selected Frontier state root.
- Preflight runs built-in non-test checks (PowerShell/JSON parse, JS/TS syntax,
  Mocha declaration placement, TypeScript typecheck, one advisory scrub; in a
  Frontier source checkout also install-manifest and doc-mirror checks before final
  review). It never installs dependencies, edits source or runs suites. Missing
  tools, parse failures and timeouts never count as passing; UI/runtime behavior
  needs separate evidence.
- Receipts are reused only for identical file bytes, checker identity and
  workspace/loop identity, keeping their original timestamp. `--force` reruns.
- Review packets carry the full final scope, receipts, requirements and prior
  findings. Prioritizing changed files never inherits approval; the final reviewer
  scores the complete final scope.
- Run `loop reviewer-check` in the real reviewer host. It proves file/diff access
  for that caller only, not model identity. A reviewer without usable tools must
  say so before reviewing. Boundary packets are for the high-risk design
  checkpoint, not an extra approval round.
- `loop timing` is attributed wall time, not CPU/model time.

## Advisory lint and optional cleanup

```powershell
pwsh .\.frontier\runtime\frontier.ps1 scrub -Path <changed-area> -Advisory
```

Read-only; cosmetic findings are LOW and do not block local completion. A scan
failure is still an error; exit 0 does not mean lint is clean. `-Advisory` cannot
be combined with `-Fix` or `-Production`. Ask before any cleanup; no answer means
no fixes, and approved cleanup is a separate task. Build/type errors and real
correctness, security, reliability or accessibility defects keep their severity.
CI, commit and production checks still apply.

## Recovering evidence verification

Loop audit subprocesses have a 30-second deadline and the code-quality evaluator
90 seconds (extension command limit: two minutes). A timeout or nonzero exit is a
failure, never approval.

| Symptom | Action |
|---------|--------|
| Checker timeout or startup failure | Fix the reported checker or dependency and retry; never disable verification. |
| Missing test count | Omit it while suites are deferred; regressed counts stay invalid. |
| Stale final evidence | Run a fresh scoped check after the review iteration. Never touch timestamps or copy old evidence. |
| Changed hashes or new findings | Refresh non-test checks and get a new review. |
| Commit rejected | Complete the loop; the commit hook rejects an active loop. |

Model routing: Engineer, Architect and UX Designer request GPT-6 Astra (Copilot
only, no silent substitution); other agents request Claude Opus 5.5 (adaptive
thinking, no sampling parameters). Cross-family review needs a separately invoked
reviewer; CLI self-review reuses the author's model.

Repository graph: `frontier context -q "<task>"` or `frontier context --sync`;
see [Repository graph context](REPOSITORY-CONTEXT.md). The lifecycle signal hook
stores event, session and tool metadata only, never prompts, arguments or results.

## Recording post-loop verification

`loop complete` means the reviewed change is done, not that suites passed. Record
the post-loop test decision on the completed loop:

```powershell
.frontier/runtime/frontier.ps1 loop verify --result passed -e test-output.log --command "pwsh tests/x.ps1"
.frontier/runtime/frontier.ps1 loop verify --result failed -e test-output.log
.frontier/runtime/frontier.ps1 loop verify --result declined
```

- `passed`/`failed` need a log written after completion; it is archived with its
  SHA-256, the commit and a dirty-worktree flag. `declined` means not run.
- `loop status` shows "Post-loop verification: not run" until recorded. A failed
  result needs a new fix/review loop.
- Each decision is appended to `verificationHistory`; `verification` shows the
  latest executed result, so a later decline cannot hide a failure. Inspect with
  `frontier loop status --json`.
- Records and logs last until the next `loop start`; save the status JSON and copy
  needed logs outside `loop-evidence` first.
