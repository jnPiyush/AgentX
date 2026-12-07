# Harness Pruning Rubric

When to simplify or remove harness constraints (quality loops, self-review
evaluator, contracts, stall detection, iteration floors) as models improve.

## When to Evaluate

| Trigger | Signal |
|---------|--------|
| Model upgrade | A new default model is adopted |
| Success plateau | First-attempt self-review approval above 90% over 30+ tasks |
| Latency | Harness overhead above 40% of session time |
| New capability | Model natively covers a harness function (tool verification, structured output, planning) |
| Cost | Harness mechanics above 25% of session tokens |

## Pruning Candidates

| Component | Prune when | Preserve when |
|-----------|------------|---------------|
| Minimum iterations | Already pruned (2026-12) to one feature-level review iteration | Reintroduce a floor only if first-pass approval drops below 85% |
| Stall detection (pivot prompt after `stallThreshold` failures) | Models self-correct earlier | Stalls still occur in production |
| Per-category verdicts | Granular feedback without category prompts | Evaluator skips categories or is vague |
| Calibration examples | PASS/FAIL judged correctly without them | Evaluator rubber-stamps or nitpicks |
| Bounded contracts | Coherent multi-phase delivery without slices | Partial or drifted results |
| Sprint decomposition | Full scope handled in one pass | Scope gating still needed |
| Research-first gate | Model reads context before editing | Premature edits still occur |

## Decision Checklist

1. Run at least 10 representative tasks with and without the component.
2. Name the failure the component prevents and show it no longer occurs.
3. Make sure it can be re-enabled by config alone.
4. Disable for one role first (for example Engineer), then expand.
5. Monitor approval rate, rework rate and reported quality for 2 weeks.

Do not prune on a single run, vendor claims, token savings alone or preference.

## Configuration Surface

Runner settings in `.frontier/config.json` (values shown are the defaults;
`maxIterations` is clamped to 1-50). A disabled component is skipped, not
removed, so re-enabling is a config change:

```json
{
  "harness": {
    "selfReview": {
      "minIterations": 1,
      "maxIterations": 3,
      "stallThreshold": 3,
      "enableCategoryVerdicts": true,
      "enableCalibrationExamples": true,
      "enableStallDetection": true
    },
    "researchFirstMode": "off"
  }
}
```

`researchFirstMode` accepts `off`, `advisory` or `enforced`.

## Pruning Log

| Date | Component | Decision | Evidence | Model |
|------|-----------|----------|----------|-------|
| (none yet) | - | - | - | - |

## Model Upgrade Trigger

On a model change, within the first few real tasks: record old and new model IDs
in the log (even with no decision); rerun one representative complex task
unchanged and capture iterations to first APPROVED, stall events, token cost and
evaluator/reviewer disagreements; compare with
[evaluation/baseline.json](../../evaluation/baseline.json); propose removals and
newly feasible additions. This is a process expectation, not a runtime gate.

---

**See Also**: [WORKFLOW.md](../WORKFLOW.md) | [EVALUATOR-CALIBRATION.md](EVALUATOR-CALIBRATION.md) | [tech-debt-tracker.md](../tech-debt-tracker.md)
