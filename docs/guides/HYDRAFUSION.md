---
title: HydraFusion execution engine
description: Opt-in, experimental candidate generation with Frontier-owned isolation, budgets, validation and acceptance.
---

Opt-in, experimental candidate generator: GitHub picks the Single, Cascade or
Critique workflow; Frontier owns isolation, budgets, validation and acceptance.
Native stays the default. Bounded read/edit tasks only; not for deployment, shell
automation or replacing independent review.

- Authorization: native runs need `--interaction autonomous`; MCP uses client form
  elicitation. `executionEngine=hydrafusion` alone grants nothing.
- Requires Copilot CLI 1.0.89+, a supported Copilot account, Git, PowerShell, an
  initialized workspace and an active owner quality loop. Auth only via the
  process environment (`COPILOT_GITHUB_TOKEN` or Frontier's GitHub-token helper).
- Budget in `.frontier/config.json` (example values, not a cost estimate):

```json
{
  "executionEngine": "native",
  "hydrafusion": {
    "maxAiCredits": 60,
    "timeoutMinutes": 15,
    "maxAttempts": 2
  }
}
```

```powershell
.\.frontier\runtime\frontier.ps1 engine
.\.frontier\runtime\frontier.ps1 loop start -p "Implement the login form"
.\.frontier\runtime\frontier.ps1 run engineer "Implement the login form" --engine hydrafusion --max 12
```

`engine` checks CLI version and capabilities without a model call (not account
entitlement).

## Candidate lifecycle

1. Snapshot working-tree bytes (dirty and untracked included) into a separate
   repository outside the checkout.
2. Run with read/search/edit tools only (no shell, web, MCP or nested agents;
   extra `allowTools` grants are rejected) for one bounded attempt.
3. Audit the whole candidate filesystem; save a patch and hashes.
4. Return `candidate_ready`, exit code `3`; the checkout is unchanged. `watch`,
   `sprint` and MCP treat it as pending; `ship` refuses to advance.
5. A separate reviewer reviews the frozen candidate; the owner records the review
   and accepts. Promotion re-verifies baseline, bytes, policy and approval.
6. State becomes `applied_pending_verification`: verify the real source and get a
   fresh independent review before `loop complete`.

Records, process receipts and the budget ledger live in
`.frontier/state/hydrafusion/` and survive loss of the temporary snapshot (which
blocks acceptance, not discard).

```powershell
.\.frontier\runtime\frontier.ps1 engine inspect <candidate-id> --json
.\.frontier\runtime\frontier.ps1 engine discard <candidate-id>
```

Discard only candidates that never started promotion. Only the latest settled
candidate can be accepted. A discarded task still needs an independent source
review before loop completion.

## Independent review and promotion

Score the candidate with the canonical code-quality rubric. The report also needs
`verdict` and a `candidate` object with the exact `runId`, `baselineSha256`,
`patchSha256`, `responseSha256`, `manifestSha256` and `policySha256` from
`engine inspect`. Never synthesize scores or treat the worker's response as
approval. The report MUST be under the source workspace's `.frontier/state/`:

```powershell
.\.frontier\runtime\frontier.ps1 loop iterate -s "Independent candidate review" -e .frontier\state\candidate-review.json --verdict approved --reviewer <reviewer-id> --high 0 --medium 0 --low 0
.\.frontier\runtime\frontier.ps1 engine accept <candidate-id> --review .frontier\state\candidate-review.json
```

The report digest must match archived owner-loop evidence and every candidate
binding must match. Promotion needs a quiescent checkout; drift or conflicts
reject it, and a partial apply becomes `recovery_required`. Promotion does not
stage or commit.

## Interrupted execution recovery

If the host killed the owner mid-run, use `engine recover <candidate-id>`, then
`engine discard <candidate-id>`. Recover stops the recorded child (PID plus
process-start identity), reconciles the ledger and marks billing unknown; it never
promotes and is safe to repeat. With no process receipt, confirm shutdown
externally and cancel the owner loop; never guess a PID.

For `applying` or `recovery_required`: stop, inspect the candidate manifest and
source, finish the named changes or restore their recorded preimages, then cancel
the owner loop, start a new one with `--include-existing-changes` citing the run
ID, verify and get a fresh independent review. Do not repeat `accept` or delete
records to bypass this.

## Bounded refinement and budgets

- No automatic retries or fallbacks. `maxAttempts` default 2, range 1-3.
- Attempt two needs recorded `changes-requested` feedback for attempt one with a
  nonempty `feedback` string: rerun with `--feedback <report.json>`. Repeating any
  earlier patch (including A-B-A) stops as `no_progress`.
- One locked owner-loop ledger tracks attempts, calls, credits and time; a new run
  ID cannot reset it. Unknown usage blocks another attempt.
- `--max` caps observed model-call starts (soft, like Copilot's credit cap).
- `maxAiCredits`: explicit integer 30-100000. `timeoutMinutes`: 1-120 across
  attempts. MCP adds its ten-minute transport deadline.
- `harness.tokenBudget`, `--model`, native-session resume and extra tool grants
  are rejected; use `--engine native` for those.

## Isolation limits and pilot qualification

Snapshot limits: 20000 files, 32 MiB per file, 512 MiB total, 100000 filesystem
entries. Secrets, links, generated/vendor output, mutable Frontier state and
executable discovery config are excluded; if needed context is excluded, use
native. Hook errors deny, but hook timeouts are fail-open: this is
application-level isolation, not an OS sandbox. Expanding the pilot needs matched
comparisons against native with the same checks and an explicit budget.

References: [HydraFusion announcement](https://github.blog/ai-and-ml/github-copilot/project-hydrafusion-frontier-quality-via-multi-model-orchestration/),
[Copilot CLI command reference](https://docs.github.com/en/copilot/reference/cli-command-reference),
[custom agent tool aliases](https://docs.github.com/en/copilot/reference/custom-agents-configuration#tool-aliases).
