# Lightweight AI Evaluation

File-based evaluation: prompts, datasets, rubrics, baselines and reports are plain
repository files, reviewed and regression-checked like code. Use project-owned
metrics and rubrics, not another tool's assertion DSL or provider semantics.

## Layout

```text
prompts/                         versioned Markdown prompts
evaluation/
  frontier.eval.yaml
  baseline.json                  accepted comparison point
  datasets/                      regression inputs
  rubrics/                       judge criteria
.copilot-tracking/
  eval-reports/                  regression evidence
```

## Workflow

1. Edit or add a prompt in `prompts/`.
2. Run it against a fixed regression dataset.
3. Score against explicit rubrics and thresholds.
4. Compare with `evaluation/baseline.json`.
5. Promote a new baseline only when quality improves or tradeoffs are documented.

Each AI change needs: the prompt diff; a dataset with happy-path, edge-case and
adversarial rows; one rubric per judged metric; blocking and warning thresholds;
and the baseline. `scripts/run-ai-eval-sample.ps1` is a small deterministic
sample runner (issue-classification example); replace it with a
project-specific evaluator once real prompts and datasets exist.

Metrics: `correctness`, `task-completion`, `groundedness`, `safety`; track
`latency` and `cost` without letting them replace quality metrics.

Ownership: Data Scientist (datasets, baselines, thresholds, comparison), Prompt
Engineer (prompts, rubric wording, few-shot examples), Engineer (execution,
evidence, CI), Reviewer (prompt diffs, rubric clarity, baseline deltas, failure
slices).
