---
name: "reasoning-models"
description: 'Use reasoning models (GPT-6 Astra, Claude Opus 5.5, DeepSeek R1, Gemini Thinking) well. Use when choosing reasoning vs fast models, setting effort, prompting reasoners or controlling their cost.'
metadata:
  author: "Frontier"
  version: "1.2.0"
  created: "2026-04-30"
  updated: "2026-09-29"
compatibility:
  frameworks: ["openai", "anthropic", "azure-foundry", "deepseek", "gemini"]
  languages: ["python", "typescript", "csharp"]
---

# Reasoning Models

## When to Use
- Choosing a reasoning model or a fast model, or setting effort (`low`/`medium`/`high`, plus `xhigh`/`max` where supported).
- Prompting reasoners, pairing a reasoner with a fast executor, or diagnosing reasoning cost and latency.

## Why This Is a Skill
- Provider-specific effort parameters and rejected options for GPT-6 and Opus 5.5 that post-date model training.

## Prerequisites
- API access to the target provider and an eval set to measure effort changes.

## Decision Guide
- Routine extraction, summarization, classification, or < 2s latency budget -> fast model or lowest passing effort (claude-haiku-4.5, gpt-6-luna).
- Hard multi-step reasoning, planning, cross-file refactors, ambiguous specs -> reasoning model.
- Fast feedback -> effort `low`/`medium`; quality over latency -> `high`; `xhigh`/`max` only after a measured gain.
- Tool-heavy loops with short turns -> fast model with strong scaffolding, or reasoner as planner/judge with a fast executor.

## Core Rules
- OpenAI GPT-6: `reasoning.effort` in the Responses API; Astra has no `none` (use `low`) and rejects `temperature`/`top_p` while reasoning; tool calling needs Responses.
- Anthropic Opus 5.5: `output_config.effort` only (default `medium`, which matches Opus 5 at `high`); thinking is always adaptive; `budget_tokens`, disabled thinking, non-default sampling, forced `tool_choice` and prefill are rejected; `max_tokens` covers thinking plus answer.
- Azure Foundry: model-specific `reasoning_effort`. Gemini: `thinking_config.thinking_budget`.
- Effort names are not comparable across versions; re-measure after every upgrade. Set effort explicitly and cap output tokens in production.
- Give the goal and constraints, not the procedure. No "think step by step": it doubles work and Opus 5.5 may refuse it as `reasoning_extraction`. Few-shot sparingly; no self-critique loops.
- Use Structured Outputs (`response_format: json_schema`); never parse free text. With Anthropic, select `text` blocks by type and skip `thinking` blocks.

## Workflow
1. Classify the task with the Decision Guide.
2. Start at the default or lowest effort that passes evals.
3. For agents, use planner (reasoner) -> executor (fast model, N tool turns) -> judge (reasoner: done, replan or abort).
4. Cap output tokens, log usage, re-run evals after model or effort changes.

## Checklist
- [ ] Effort explicit and justified by evals; output token cap set
- [ ] Structured Outputs used; thinking traces not logged by default

## Pitfalls
- Old effort level carried to a new model; long few-shot blocks; many tool calls per reasoner turn; logging thinking traces (PII).

## Troubleshooting
- Cost runaway: hidden reasoning tokens (often 5-50K) exceed visible output; lower effort, cap tokens, move tool turns to an executor.
- 400 on Opus 5.5: remove `budget_tokens`, sampling params, forced `tool_choice` or prefill.
- Latency 2x-30x a fast model: drop effort or route easy cases to a fast model.
- Docs: [OpenAI latest model](https://developers.openai.com/api/docs/guides/latest-model), [Opus 5.5 prompting](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-5).
