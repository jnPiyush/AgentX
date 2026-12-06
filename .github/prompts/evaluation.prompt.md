---
name: "AI Evaluation Setup"
agent: "Frontier Engineer"
description: "Set up evaluation for an AI agent or application using Azure AI Evaluation SDK."
inputs:
 issue_number:
 description: "Issue number for the evaluation work"
 required: true
 default: ""
---

# AI Evaluation Setup

Add evaluation for the AI agent or app in issue {{issue_number}}. First read the
Evaluation section of `.github/skills/ai-systems/ai-agent-development/SKILL.md` and the
agent's inputs and outputs.

1. Dataset `tests/eval/dataset.jsonl`: at least 10 queries (happy path, edge, adversarial);
   fields `query`, `ground_truth` (if known), `context` (if RAG).
2. Built-in evaluators (`azure-ai-evaluation`): `RelevanceEvaluator`, `CoherenceEvaluator`,
   `GroundednessEvaluator` (RAG), `SimilarityEvaluator` (vs ground truth), `FluencyEvaluator`;
   custom evaluators under `tests/eval/evaluators/`.
3. Runner `tests/eval/run_eval.py`:

```python
import os
from azure.ai.evaluation import evaluate, RelevanceEvaluator, CoherenceEvaluator
from app import answer  # callable(query) -> {"response": ...}

model_config = {
    "azure_endpoint": os.environ["AZURE_OPENAI_ENDPOINT"],
    "azure_deployment": os.environ["AZURE_OPENAI_DEPLOYMENT"],
}
results = evaluate(
    data="tests/eval/dataset.jsonl",
    target=answer,
    evaluators={
        "relevance": RelevanceEvaluator(model_config),
        "coherence": CoherenceEvaluator(model_config),
    },
    evaluator_config={
        "default": {"column_mapping": {"query": "${data.query}", "response": "${target.response}"}}
    },
)
```

4. Pass thresholds: relevance >= 4.0/5, coherence >= 4.0/5; custom metrics per project.
   Optionally run in CI to catch regressions.

Output: `## Evaluation Setup Summary` with dataset size and path, evaluators, thresholds,
files created and a baseline table (Metric | Score | Threshold | [PASS]/[FAIL]).
