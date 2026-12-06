# Model Change, Data Drift and Judge LLM Patterns

`scripts/check-model-drift.ps1 [-Path ./my-agent] [-Strict]` checks the items below.

## 1. Model Change

A deployment switch or a silent update behind a mutable alias changes format, tone, tool-calling,
quality, tokens and latency with no code change.

- Planned switch: full eval before switching; compare old vs new per metric; check structured
  output and tool-calling accuracy; deploy only if every threshold passes.
- Silent provider update: weekly eval; alert on any score drop > 10% from baseline; pin the version.
- Multi-model composition: test each model alone and the handoff (A -> B); document who does what.

Record in model config (env-overridable): the resolved provider ID/version, `last_evaluated`
(date), and the baseline path (for example `evaluation/baseline-current.json`). Keep scores in
`baseline*.json`; keep migration notes or a model changelog.

Migration: BASELINE (save scores) -> CANDIDATE (shadow mode, log only) -> COMPARE (same suite) ->
THRESHOLD (every metric within ~5%) -> CANARY (5-10% traffic) -> PROMOTE (after 48+ hours) ->
DOCUMENT (config, baseline, changelog).

## 2. Data Drift

Log every production input (query, timestamp, response, latency), classify by topic/intent, and
compare against the eval dataset. Keep eval datasets under 90 days old with fresh production samples.

| Signal | Action |
|---|---|
| Query length shift > 25% vs baseline | Update test cases |
| New topic clusters (not in baseline) | Add guardrails or expand scope |
| Rising tool-call failures | Update tool schemas |
| Declining satisfaction | Full diagnosis |
| Rising latency | Optimize or cache |
| Language mix change | Add multilingual tests |
| Out-of-domain queries | Refuse with the defined boundary message |

Drift baseline snapshot (`DriftDetector` compares recent traffic to it):

```json
{
  "timestamp": "<ISO-8601>",
  "avg_query_length": 0,
  "query_count": 0,
  "topic_distribution": {"<topic>": 0}
}
```

Alert when `abs(current_avg - baseline_avg) / baseline_avg > 0.25` or any topic appears that is
absent from `topic_distribution`. On drift: add representative production samples, re-run evals,
adjust instructions, add guardrails.

## 3. Judge LLM

- Objective metric (exact match, count, format) -> code evaluator, no LLM.
- Subjective metric (quality, tone) -> LLM judge with a per-level rubric, validated on known answers.
- Critical (safety, compliance, accuracy) -> ensemble of judges plus a human-reviewed sample.
- Never use the agent's model as its judge; never "rate 1-5" without level definitions; one judge
  per dimension.

Rubric prompt (store as a file under `prompts/`):

```text
Score each dimension 1-5.
Accuracy: 5 fully accurate; 4 minor imprecision; 3 some errors, core right; 2 misleading errors; 1 wrong or fabricated.
Completeness: 5 all aspects; 4 minor gaps; 3 core only; 2 partial; 1 does not address the query.
Helpfulness: 5 directly actionable; 4 minor clarification needed; 3 needs more research; 2 mostly filler; 1 unhelpful or harmful.
Query: {query}
Response: {response}
Context: {context}
Output JSON only: {"accuracy": <1-5>, "completeness": <1-5>, "helpfulness": <1-5>, "overall": <weighted average>, "reasoning": "<2-3 sentences>"}
```

Judge validation:
1. Known-answer set: 20-30 examples with human gold scores (clear 5s, clear 1s, ambiguous 3s),
   scored independently by 2+ humans.
2. Run the judge 3x; per-item variance < 0.5 on the 1-5 scale.
3. Cohen's kappa vs humans > 0.6; mean absolute error < 0.8; check position and length bias.
4. Low agreement -> refine the rubric; high variance -> more specific criteria; bias -> de-biasing
   instructions.

Ensemble: three judges on different models (primary, secondary, tiebreaker at temperature 0.3,
others 0.0), configured by env vars (`JUDGE_PRIMARY_MODEL`, `JUDGE_SECONDARY_MODEL`,
`JUDGE_TIEBREAKER_MODEL`); average each dimension and report
`judge_agreement = max(overall) - min(overall)` with the individual scores.

## Cadence

- Before launch: version pinned, baseline saved, judge validated (kappa > 0.6), input logging and
  drift alerts on.
- Weekly: review drift metrics, sample 10 production queries, check eval scores, judge consistency.
- On model change: full eval vs baseline on every dimension, format compliance, 48-hour canary,
  then update the baseline.
- Quarterly: refresh the eval dataset, re-validate the judge, prune unused model configs, audit
  drift thresholds.

Related: [evaluation-guide.md](evaluation-guide.md), [tracing-and-evaluation.md](tracing-and-evaluation.md)
