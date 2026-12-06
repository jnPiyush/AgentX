# Model Change Test Automation

Prove every agent on at least two concrete deployments (primary plus a fallback from a
different provider) before production; re-run weekly and on every model config change.

## Test Matrix

Slots: primary (production), challenger (next candidate from the live catalog), fallback
(different provider), budget (cheaper; does it pass?), reasoning (only if measured gain justifies
cost). Same prompt, dataset and evaluators for every model. Evaluators: `builtin.task_completion`,
`builtin.coherence`, `builtin.relevance` ([evaluation-guide.md](evaluation-guide.md)) plus
code-based `format_compliance` (output schema), `tool_accuracy`, `latency_check`, `cost_check`.

| Dataset | Size | Refresh |
|---|---|---|
| Core regression (required) | 50-100 cases | Per release |
| Edge cases | 20-30 | Monthly |
| Production sample (anonymized) | 50 | Weekly |
| Adversarial (jailbreak, injection, off-topic) | 10-20 | Quarterly |

## config/models.yaml

Single source of truth for the matrix, read by `scripts/run-model-comparison.py`;
`thresholds` keys match the script's defaults.

```yaml
models:
  primary:    {name: <primary-model-id>,    deployment: <primary-deployment>,    provider: azure, role: primary}
  challenger: {name: <challenger-model-id>, deployment: <challenger-deployment>, provider: azure, role: challenger}
  fallback:   {name: <fallback-model-id>,   deployment: <fallback-deployment>,   provider: azure, role: fallback}
thresholds:
  task_completion: 0.85
  coherence: 3.5
  relevance: 3.5
  format_compliance: 0.95
  tool_accuracy: 0.90
  max_latency_ms: 5000
  max_cost_per_1k: 15.00
  max_regression_pct: 10   # max drop from baseline
evaluation:
  datasets:
    - {name: core-regression, path: evaluation/core-regression.jsonl, required: true}
    - {name: edge-cases, path: evaluation/edge-cases.jsonl, required: false}
  evaluators: [builtin.task_completion, builtin.coherence, builtin.relevance, custom.format_compliance, custom.tool_accuracy]
```

## Running the Comparison

```bash
python scripts/run-model-comparison.py --config config/models.yaml --dataset evaluation/core-regression.jsonl
python scripts/run-model-comparison.py --results-dir evaluation/results/ --skip-eval
python scripts/run-model-comparison.py --results-dir evaluation/results/ --check-gates --fail-on-regression [--baseline evaluation/baseline.json]
```

- Other flags: `--output-dir` (default `evaluation`), `--system-prompt <text or file>`.
- Per-model results: `evaluation/results/<model>.json` with `model`, `role`, `provider`,
  `timestamp`, `dataset_size`, `results[]` (`index`, `query`, `response`, `expected`,
  `latency_ms`, `tokens_used`, `error`). Write this shape from your own runner and use `--skip-eval`.
- Reports: `<output-dir>/comparison-report.json` and `comparison-report.md`.
- `--check-gates` exits 1 if any model misses a threshold; `--fail-on-regression` exits 1 if the
  primary drops more than `max_regression_pct` from the baseline (default lookup:
  `evaluation/baseline.json`, `baseline.json`, `evaluation/results/baseline.json`).

CI: full matrix weekly and on `workflow_dispatch` or pushes touching `config/models.yaml` or
`evaluation/**`, primary-only regression on push, daily canary smoke test; run every model even
if one fails; upload `evaluation/` and post `comparison-report.md` on the PR. The built-in runner
reads `FOUNDRY_PROJECT_ENDPOINT` and authenticates with `DefaultAzureCredential`; in CI use OIDC
(`azure/login`) so no API key is stored.

## Model Injection (canonical)

The model is configuration, never code. One runner serves every slot.

```python
import os
import time
from dataclasses import dataclass
from pathlib import Path

from agent_framework import Agent
from agent_framework.foundry import FoundryChatClient
from azure.identity import DefaultAzureCredential


@dataclass(frozen=True)
class ModelConfig:
    name: str
    deployment: str

    @classmethod
    def from_env(cls, prefix: str = "AGENT") -> "ModelConfig":
        return cls(name=os.environ[f"{prefix}_MODEL"], deployment=os.environ[f"{prefix}_DEPLOYMENT"])


def build_agent(config: ModelConfig, tools: list) -> Agent:
    client = FoundryChatClient(
        project_endpoint=os.environ["FOUNDRY_PROJECT_ENDPOINT"],
        model=config.deployment,
        credential=DefaultAzureCredential(),
    )
    return Agent(
        client=client,
        name="my-agent",
        instructions=Path("prompts/my-agent.md").read_text(encoding="utf-8"),
        tools=tools,
    )


async def run_case(agent: Agent, config: ModelConfig, query: str) -> dict:
    start = time.perf_counter()
    response = await agent.run(query)
    usage = response.usage_details or {}
    return {
        "model": config.name,
        "query": query,
        "response": response.text,
        "latency_ms": round((time.perf_counter() - start) * 1000),
        "tokens_used": usage.get("total_token_count") or 0,
    }
```

Packages: `agent-framework-core`, `agent-framework-foundry`, `azure-identity` (pin versions in the lock file).

## Cost

Cost per run = price per 1M tokens x avg tokens per query x dataset size / 1,000,000. Resolve the
price per deployment just before the run and store source and timestamp with the report; never
reuse example prices.

## Switching the Primary

Switch only if the candidate: scores higher on `task_completion`; passes every threshold;
keeps `format_compliance` >= 0.95 (else adjust prompts first); costs <= 2x the current (else
premium tier only); has latency <= 1.5x (else async/batch only). Then run a 48-hour canary.

Lifecycle: CANDIDATE -> TESTING -> QUALIFIED (passes thresholds) -> CANARY (5-10% traffic) ->
PRIMARY -> DEPRECATED -> RETIRED (removed from matrix). Record every switch with its eval results.

## Related

- [multi-model-patterns.md](multi-model-patterns.md) - routing and fallback in production
- [model-drift-judge-patterns.md](model-drift-judge-patterns.md) - degradation over time
