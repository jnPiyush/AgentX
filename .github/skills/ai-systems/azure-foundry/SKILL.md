---
name: azure-foundry
description: 'Design AI agents on Azure AI Foundry: lifecycle, model choice, evaluation, guardrails and deployment. Use when designing Foundry agent architecture, choosing models, planning evals or defining guardrails.'
metadata:
  version: "1.0.0"
---

# Azure AI Foundry

## When to Use
- Designing agents on Azure AI Foundry or Azure AI Agent Service.
- Choosing models (GitHub Models, Azure AI model catalog), eval strategy, guardrails or deployment pattern.

## Why This Is a Skill
- Fixes Frontier design defaults: span names, eval targets, error-handling thresholds and deployment routing, and points operational work to the Azure MCP Extension.

## Prerequisites
- Azure subscription with a Foundry project. For operations (create, deploy, invoke, trace, RBAC, quota) install the Azure MCP Extension `ms-azuretools.vscode-azure-mcp-server`; it also adds the Azure Skills plugin (`microsoft/azure-skills`) and Foundry MCP. Force it at Frontier install with `-Azure` / `--azure`.

## Decision Guide
- Design and architecture -> this skill; SDK code -> `foundry-sdk`; operations -> Azure MCP Extension.
- Standard workload, auto-scaling -> managed endpoint.
- Custom models, GPU -> AKS + vLLM.
- Low volume, experiments -> serverless pay-per-token.
- Predictable high volume -> provisioned throughput.

## Core Rules
- Every agent call emits OpenTelemetry spans `agent.plan`, `agent.tool_call`, `agent.llm_call` (model, tokens, latency), `agent.response`; export to Application Insights via `APPLICATIONINSIGHTS_CONNECTION_STRING`.
- Tools: unique `name`, `description` used for selection, JSON Schema `parameters` with required fields marked.
- Guardrails: safety instructions in the system prompt, content filters on all endpoints, PII detection on input, per-turn token budget, RAG grounding.
- Errors: exponential backoff on 429/503; circuit breaker at >50% errors over 1 min; fallback chain primary -> secondary -> cached response; log correlation ID and model version.

## Workflow
1. Design capabilities, tool schemas and system prompts.
2. Build with Azure AI Agent Service or Semantic Kernel.
3. Evaluate before every deployment (targets below).
4. Deploy using the Decision Guide pattern.
5. Monitor with Application Insights + OpenTelemetry; iterate on prompts and models.

Eval targets: groundedness > 0.8 and relevancy > 0.8 (RAGAS), coherence > 0.9 (LLM-as-judge), toxicity < 0.05 (Content Safety API), p95 latency < 5s (Application Insights).

## Checklist
- [ ] Model cost/quality tradeoff documented
- [ ] Safety instructions, content filters, per-turn token limits
- [ ] Tracing configured; eval pipeline gates deployment
- [ ] Fallback model chain defined

## Pitfalls
- Deploying without the eval gate, or with content filters off on any endpoint.

## Troubleshooting
- Spans missing in Application Insights: check `APPLICATIONINSIGHTS_CONNECTION_STRING` and that tracing starts before agent calls.
- Sustained 429s: confirm backoff and the circuit breaker, then consider provisioned throughput.
- Eval below target: improve RAG grounding or prompts before switching models.
