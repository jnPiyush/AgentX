---
name: "foundry-sdk"
description: 'Write code against Microsoft Foundry SDKs (azure-ai-projects). Use when coding Foundry project clients, agents, evaluations, datasets, indexes, connections, tracing or SDK tool wiring.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2026-04-04"
 updated: "2026-04-04"
compatibility:
 frameworks: ["microsoft-foundry-sdk", "azure-ai-projects", "azure-identity", "openai"]
 languages: ["python", "csharp", "typescript", "java"]
 platforms: ["windows", "linux", "macos"]
prerequisites: ["Microsoft Foundry project", "Entra ID authentication", "SDK docs for target language", "Azure AI Projects Python SDK 2.0.1+ for Python examples"]
---

# Foundry SDK

## When to Use
- Creating agents, wiring Foundry tools (file search, MCP, Azure AI Search, Azure Functions), or running evals, datasets and indexes from code.
- Validating model deployments and project connections, or enabling SDK tracing to Azure Monitor.

## Why This Is a Skill
- Current client surface (`azure-ai-projects` 2.0.1+) plus auth, validation and tracing rules that portal-first habits get wrong.

## Prerequisites
- Foundry project endpoint in `AZURE_AI_PROJECT_ENDPOINT`, Entra ID role assignment, `az login` locally; Python: `azure-ai-projects` 2.0.1+ and `azure-identity`. Docs: [Azure AI Projects for Python](https://learn.microsoft.com/en-us/python/api/overview/azure/ai-projects-readme?view=azure-python).

## Decision Guide
- Architecture or model strategy only -> `azure-foundry`.
- SDK clients, evals, datasets, indexes, connections -> this skill.
- Agent Framework abstractions -> combine with `ai-agent-development`.
- Portal or deployment operations -> Azure MCP alongside this skill.

## Core Rules
- Authenticate with `DefaultAzureCredential` and the project endpoint; no long-lived keys where credentials work.
- Client surface: `project_client.agents` (lifecycle), `project_client.get_openai_client()` (responses, conversations, evals, fine-tuning), `.deployments`, `.connections`, `.datasets`, `.indexes`.
- Validate deployment names (`deployments.list()` / `deployments.get()`) and connection IDs at startup; fail fast on missing env vars or connections.
- Prompts, agent definitions and tool schemas live in repo files, not in client-construction code. Record which connection IDs each agent needs; separate built-in from connection-backed tools.
- Version datasets, testing criteria and baselines; run evals against pinned agent/model versions and compare to the accepted baseline before rollout.
- Configure tracing before creating clients; content recording and baggage propagation are opt-in after a privacy review.

## Workflow
1. Open the client:
```python
from azure.ai.projects import AIProjectClient
from azure.identity import DefaultAzureCredential

with DefaultAzureCredential() as credential, AIProjectClient(
    endpoint=os.environ["AZURE_AI_PROJECT_ENDPOINT"], credential=credential
) as project_client:
    for d in project_client.deployments.list():
        print(d.name)
```
2. Validate deployments and connections.
3. Create agents and tools from repo-stored definitions.
4. Run evals against the baseline; enable tracing as policy allows.

## Checklist
- [ ] Endpoint and credential path explicit; deployments and connections validated
- [ ] Prompts and schemas in repo files; eval artifacts versioned
- [ ] Tracing privacy-reviewed

## Pitfalls
- Relying on manual portal state; assuming a deployment exists everywhere.

## Troubleshooting
- Auth fails locally: check `az login`, role assignment and the `DefaultAzureCredential` chain.
- Works in portal, not in code: recheck deployment names, connection IDs and passed tool definitions.
- `HttpResponseError`: log status, reason and correlation ID; separate transient errors from bad config or unsupported tools.
- Missing traces: enable tracing before client creation and confirm Azure Monitor settings.
