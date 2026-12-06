---
name: ai-agent-development
description: 'Build production AI agents with Microsoft Foundry and Agent Framework. Use when creating agents, choosing models, orchestrating multi-agent workflows, or adding tracing and evaluation.'
metadata:
  version: "1.0.0"
---

# AI Agent Development

## When to Use
- Building agents with Microsoft Foundry or Agent Framework: model choice, orchestration, tracing, evaluation.

## Why This Is a Skill
- Frontier contract: prompts as files, Capability Class selection, pinned models with eval-gated changes, bundled scripts.

## Prerequisites
- Microsoft Foundry project with a deployed model; current stable Agent Framework SDK (resolve package names and versions from the official docs at implementation time and pin them in the lock file; never copy preview flags from this skill).
- VS Code AI Toolkit for `AI Toolkit: Deploy Model`, `Model Catalog`, `Open Trace Viewer`, `Model Playground` (Ctrl+Shift+P).

## Decision Guide
- Simple request-response -> single agent with tools.
- Multi-step reasoning -> reasoning model with tuned effort plus planner.
- Several specialized domains -> multi-agent orchestration (sequential, group chat, concurrent, fan-out/fan-in; see [github.com/microsoft/agent-framework](https://github.com/microsoft/agent-framework)).
- Human approval needed -> human-in-the-loop workflow.
- High reliability -> reflection and self-correction loop.

Select a **Capability Class** before a concrete model:

| Capability Class | Use When | Required Evidence |
|---|---|---|
| Fast | Classification, extraction, short tool turns | Meets latency and minimum quality |
| Balanced | General agent work | Best quality/cost on the representative eval set |
| Deep reasoning | Architecture, hard debugging, complex planning | Measured gain over Balanced justifies cost |
| Coding agent | Long repo edits and test loops | Tool accuracy, patch quality, completion rate |
| Multimodal | Images, diagrams, audio or video inputs | Modalities verified in the active host |

Discover concrete models, limits and prices from the live provider catalog; record source and date. Never keep price or ranking tables in skill prose.

## Core Rules
- Never embed prompts or output templates as inline strings: system prompts in `prompts/{agent-name}.md`, output templates in `templates/`, model matrix in `config/models.yaml`. Inline text max one sentence.
- Pin the deployed model ID/version in config, overridable by environment variable; keep an eval baseline per model.
- Agents are model-agnostic: test primary plus a fallback from a different provider; CI gates deploys on thresholds (weekly and on model config change).
- Any model switch needs an A/B eval, structured-output and tool-calling checks, and a changelog entry; alert on score drops > 10% from baseline.
- No hardcoded keys or endpoints (env vars or Key Vault); RBAC on Foundry resources; no GitHub Models in production.
- OpenTelemetry tracing from day one: Agent Framework is instrumented by default; call `agent_framework.observability.configure_otel_providers()` once at startup to set exporters.

## Workflow
1. Scaffold: `python scripts/scaffold-agent.py --name my-agent [--pattern multi-agent] [--with-eval]`.
2. Pick the Capability Class, deploy and pin the model, write prompts and templates as files.
3. Build tools with validated inputs, retries with backoff, `max_turns` limits.
4. Evaluate on a dataset; compare models: `python scripts/run-model-comparison.py --config config/models.yaml --dataset evaluation/core.jsonl`.
5. Validate: `./scripts/validate-agent-checklist.ps1 [-Path ./my-agent] [-Strict]` and `./scripts/check-model-drift.ps1 [-Path ./my-agent] [-Strict]`.

## Checklist
- [ ] Prompts in `prompts/`, templates in `templates/`, none inline
- [ ] Model pinned, eval baseline saved, fallback model validated
- [ ] Comparison report (JSON + readable) with cost and latency evaluators
- [ ] Tracing, alerts, rollback plan, cost monitoring

## Pitfalls
- Mutable model aliases; one monolithic agent for every domain.

## Troubleshooting
- Model not found: verify the deployment in the Foundry portal and the endpoint URL.
- No traces: instrument before agent creation.
- Agent loops forever: set `max_turns` and explicit termination conditions.

## References
- [tracing-and-evaluation.md](references/tracing-and-evaluation.md)
- [evaluation-guide.md](references/evaluation-guide.md)
- [multi-model-patterns.md](references/multi-model-patterns.md)
- [orchestration-patterns.md](references/orchestration-patterns.md)
- [model-drift-judge-patterns.md](references/model-drift-judge-patterns.md)
- [model-change-test-automation.md](references/model-change-test-automation.md)
