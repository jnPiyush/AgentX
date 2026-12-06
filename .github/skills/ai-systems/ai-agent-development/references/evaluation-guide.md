# Evaluation Guide

Microsoft Foundry evaluations through `azure-ai-projects` (`pip install "azure-ai-projects>=2.8.0"
azure-identity`). Flow: JSONL dataset -> upload -> evaluators -> eval -> run -> report.

## Dataset (JSONL)

```jsonl
{"query": "What is the capital of France?", "expected_response": "Paris"}
{"query": "Summarize the benefits of AI", "response": "AI improves efficiency..."}
```

## Built-in Evaluators

| Evaluator | Checks | `data_mapping` fields |
|---|---|---|
| `builtin.intent_resolution` | Intent identified | query, response, tool_definitions (opt) |
| `builtin.task_adherence` | Instructions followed | query, response, tool_definitions (opt) |
| `builtin.task_completion` | Task done end to end | query, response, tool_definitions (opt) |
| `builtin.tool_call_accuracy` | Tools called correctly | query, response, tool_calls, tool_definitions |
| `builtin.tool_selection` | Right tools chosen | query, response, tool_calls, tool_definitions |
| `builtin.coherence` | Natural flow | query, response |
| `builtin.fluency` | Grammar | response |
| `builtin.groundedness` | Claims supported (RAG) | query, response, context |
| `builtin.relevance` | Answers key points | query, response |

## Canonical Run

```python
import os
import time

from azure.ai.projects import AIProjectClient
from azure.identity import DefaultAzureCredential
from openai.types.eval_create_params import DataSourceConfigCustom
from openai.types.evals.create_eval_jsonl_run_data_source_param import (
    CreateEvalJSONLRunDataSourceParam,
    SourceFileID,
)

endpoint = os.environ["FOUNDRY_PROJECT_ENDPOINT"]
judge_deployment = os.environ["MODEL_DEPLOYMENT_NAME"]


def criterion(name: str, fields: list[str]) -> dict:
    return {
        "type": "azure_ai_evaluator",
        "name": name,
        "evaluator_name": f"builtin.{name}",
        "data_mapping": {f: "{{item." + f + "}}" for f in fields},
        "initialization_parameters": {"deployment_name": judge_deployment},
    }


with (
    DefaultAzureCredential() as credential,
    AIProjectClient(endpoint=endpoint, credential=credential) as project_client,
    project_client.get_openai_client() as openai_client,
):
    dataset = project_client.datasets.upload_file(name="eval-data", version="1", file_path="data.jsonl")

    evaluation = openai_client.evals.create(
        name="agent-eval",
        data_source_config=DataSourceConfigCustom(
            type="custom",
            item_schema={
                "type": "object",
                "properties": {"query": {"type": "string"}, "response": {"type": "string"}},
                "required": ["query", "response"],
            },
            include_sample_schema=True,
        ),
        testing_criteria=[
            criterion("coherence", ["query", "response"]),
            criterion("relevance", ["query", "response"]),
        ],
    )

    run = openai_client.evals.runs.create(
        eval_id=evaluation.id,
        name="eval-run",
        data_source=CreateEvalJSONLRunDataSourceParam(
            type="jsonl", source=SourceFileID(type="file_id", id=dataset.id)
        ),
    )
    while run.status not in ("completed", "failed"):
        time.sleep(5)
        run = openai_client.evals.runs.retrieve(run_id=run.id, eval_id=evaluation.id)

    items = list(openai_client.evals.runs.output_items.list(run_id=run.id, eval_id=evaluation.id))
    print(run.status, run.report_url)
```

## Custom Evaluators

Register a version, then reference it by name as `evaluator_name` in `testing_criteria`. Custom
code and prompt evaluators are preview and need the `Foundry-Features: Evaluations=V1Preview` header.

```python
from azure.ai.projects.models import EvaluatorCategory, EvaluatorDefinitionType

project_client.evaluators.create_version(
    name="response_length_check",
    evaluator_version={
        "name": "response_length_check",
        "categories": [EvaluatorCategory.QUALITY],
        "definition": {
            "type": EvaluatorDefinitionType.CODE,
            "code_text": (
                "def grade(sample, item) -> float:\n"
                "    n = len(item.get('response', ''))\n"
                "    return 1.0 if 100 <= n <= 500 else 0.5\n"
            ),
            "data_schema": {
                "type": "object",
                "properties": {"item": {"type": "object", "properties": {"response": {"type": "string"}}}},
                "required": ["item"],
            },
            "init_parameters": {
                "type": "object",
                "properties": {"deployment_name": {"type": "string"}, "pass_threshold": {"type": "number"}},
                "required": ["deployment_name", "pass_threshold"],
            },
            "metrics": {"result": {"type": "continuous", "desirable_direction": "increase", "min_value": 0.0, "max_value": 1.0}},
        },
    },
    headers={"Foundry-Features": "Evaluations=V1Preview"},
)
```

- Code: `grade(sample, item)` returns a float 0.0-1.0; all data is in `item` (for a model or agent
  target, generated text is `item.get("sample", {}).get("output_text")`). Sandbox: no network,
  under 256 KB code, 2 minutes per call. In `testing_criteria`, pass `initialization_parameters`
  `{"deployment_name": ..., "pass_threshold": 0.5}` (required even though no LLM is called).
- Prompt (subjective): `"type": EvaluatorDefinitionType.PROMPT`, `prompt_text` with `{{query}}` and
  `{{response}}` placeholders and a per-level rubric, output JSON `{"result": <1-5>, "reason": "..."}`,
  `data_schema` over the fields, an `init_parameters` schema (for example `deployment_name`,
  `threshold`), and an ordinal metric 1-5.

## Thresholds

| Metric | Minimum | Target | Scale |
|---|---|---|---|
| Coherence | 3.5 | 4.0+ | 1-5 |
| Fluency | 4.0 | 4.5+ | 1-5 |
| Relevance | 3.5 | 4.0+ | 1-5 |
| Task completion | 0.7 | 0.9+ | 0-1 |
| Tool accuracy | 0.8 | 0.95+ | 0-1 |

## Troubleshooting

- Upload fails: validate the JSONL line by line.
- Evaluator not found: use the exact `builtin.*` name or the registered custom name.
- Custom evaluator rejected: add the preview header.
- Timeouts: split the dataset into batches.
