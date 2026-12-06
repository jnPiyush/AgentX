# Loop Patterns

Patterns for the [iterative-loop skill](../SKILL.md). `loop start` flags: `-p|--prompt`,
`-m|--max` (default 20), `-c|--criteria` (default `TASK_COMPLETE`), `-i|--issue`.
The criteria string is a label; only `loop complete` ends a loop. No pattern runs test
suites, coverage, mutation, property or fuzz runs inside the loop.

## 1. Test-Aware Authoring

```powershell
.\.frontier\runtime\frontier.ps1 loop start `
  -p "Implement the feature and author regression cases; defer suites." `
  -m 20 -c "IMPLEMENTATION_REVIEWED" -i 42
```

Iterations: map acceptance criteria and write regression cases -> implement ->
non-test checks and boundary inspection -> independent review with fresh evidence.
After `loop complete`, ask whether to run the suite; report tests as not run until then.

## 2. Quality (Build-Check-Fix)

```powershell
.\.frontier\runtime\frontier.ps1 loop start `
  -p "Fix TypeScript strict mode errors in src/" -m 15 -c "ZERO_TYPE_ERRORS"
```

Run the non-test check (build, typecheck, lint), fix one file at a time, rerun until zero
errors; attach the clean output as evidence.

## 2b. High-Risk Adversarial Review

Before independent review, inspect security-, data- and release-critical failure paths
(invariants, malformed input, concurrency, timeouts, partial failure). Write the relevant
cases without executing them:

| Changed surface | Proposed tests (run only after approval) |
|-----------------|------------------------------------------|
| Pure security/correctness-critical logic | Property tests for stated invariants |
| Security/correctness-critical branches | Mutation testing on changed lines |
| Parser, deserializer, schema or LLM-output handler | Fuzzing with structured and random inputs |
| Public endpoint or exported boundary | Malformed, boundary and authorization/error-path tests |
| Stateful external dependency flow | Timeout and partial-failure injection |

Mark non-applicable rows `not applicable` with the reason. Evidence for
`loop iterate -e`: inspected paths, findings, proposed cases, non-test check output,
with deferred execution labelled. Never report mutation scores or test outcomes before
an approved run.

## 3. Phased

```powershell
.\.frontier\runtime\frontier.ps1 loop start `
  -p "Build cart: data model, API, regression cases and review; defer suites." `
  -m 50 -c "IMPLEMENTATION_PHASES_REVIEWED"
```

State each phase with a binary done condition; track progress in
`docs/execution/progress/ISSUE-<id>-log.md`; one `loop iterate` per phase.

## 4. Review

```powershell
.\.frontier\runtime\frontier.ps1 loop start `
  -p "Review and improve error handling in src/services/" -m 5 -c "NO_REVIEW_FINDINGS"
```

List findings as `file:line`, fix, re-review. Self-review never closes the loop: the
final iterate still needs an independent reviewer with `--verdict approved --high 0 --medium 0`.
