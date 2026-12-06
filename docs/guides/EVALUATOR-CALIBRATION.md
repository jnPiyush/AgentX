# Evaluator Calibration Examples

Reference set for the self-review evaluator. `Invoke-SelfReviewLoop` in
`.frontier/runtime/agentic-runner-self-review.ps1` embeds three abbreviated
examples in its review prompt (toggle: `harness.selfReview.enableCalibrationExamples`).
The evaluator gives per-category verdicts and must neither rubber-stamp the
agent's claim nor fail work over style.

## Examples by role

| Role | Agent claim | Evaluator evidence | Verdict |
|------|-------------|--------------------|---------|
| Engineer | "Retry logic with full test coverage" | `src/retry.ts` has 4 branches; `tests/retry.test.ts` covers 2 | Testing FAIL; [HIGH] timeout and permanent-error paths untested (50%, below 80%) |
| Engineer | "Search endpoint with input validation" | `search.ts:42` concatenates input into SQL; no parameterized query | Security FAIL; [HIGH] use a parameterized query |
| Engineer | "Refactored utility, all tests pass" | 3 test files still import removed `oldHelper` | Regressions FAIL; [HIGH] |
| Engineer | "Health endpoint with tests and docs" | 4 tests incl. error path, no secrets, README updated | All PASS, APPROVED: true; [LOW] optional nit allowed |
| Architect | "ADR with two options" | `ADR-42.md` has 2 options | Completeness FAIL; [HIGH] minimum is 3 |
| Architect | "Spec complete" | `SPEC-42.md` has 2 `typescript`/`python` fences | Consistency FAIL; [HIGH] specs use only diagrams and tables |
| Reviewer | "Code looks clean, approving" | `REVIEW-42.md` never verifies the covered work's loop status/evidence | Completeness FAIL; [HIGH] a review-only or unrelated loop does not count |
| UX / Prototype Auditor | "Polished, modern styling" | Screenshot: purple-pink gradient card, stock icons, default shadcn buttons; 7 matches for `from-purple\|to-pink\|backdrop-blur` | Originality FAIL (floor 50, observed ~25); [HIGH] replace library-default look with deliberate choices |
| UX / Prototype Auditor | "Prototype looks great" | No `browser_navigate`/screenshot in the audit log | Completeness FAIL; [HIGH] run the page: one screenshot per primary route plus an axe-core scan |
| UX / Prototype Auditor | Deliberate design | Custom palette and hierarchy, axe-core 0 serious/critical, consistent per-route screenshots | All PASS, APPROVED: true |

## Contract-criterion findings

When the Engineer works against a `CONTRACT-<issue>-<topic>.md`, write each
finding against a contract criterion, citing the code location and a concrete fix:

| Contract criterion | Evaluator finding |
|-------------------|-------------------|
| `PUT /frames/reorder` reorders animation frames | FAIL -- route declared after `/{frame_id}` in `routes.py:88`, so `reorder` parses as a frame ID (422). Move the literal route above the parameterized one. |

## Per-iteration reflection

After `APPROVED: false`, the generator's next response SHOULD open with one line,
for example `Reflection: REFINE -- findings narrowing (3 -> 1) in one area` or
`Reflection: PIVOT -- third fail in the same category; dropping the helper-class
approach`. It is informational only. The runtime injects a stronger
pivot-vs-refine prompt after `stallThreshold` (default 3) consecutive failures.

## Adding examples

Add the example to the table above with concrete paths, lines and tool output.
If it is a common failure pattern, also add an abbreviated version to the inline
prompt in `Invoke-SelfReviewLoop`.

---

**See Also**: [WORKFLOW.md](../WORKFLOW.md) | [engineer.agent.md](../../.github/agents/engineer.agent.md) | [reviewer.agent.md](../../.github/agents/reviewer.agent.md)
