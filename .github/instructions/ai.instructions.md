---
description: 'AI and ML specific coding instructions for building AI agents, LLM integrations, and intelligent workflows.'
applyTo: '**/*agent*, **/*llm*, **/*model*, **/*workflow*, **/agents/**, **/*ai*'
---

# AI and Agent Development

Skill: [ai-agent-development](../skills/ai-systems/ai-agent-development/SKILL.md).
Loop gates follow [AGENT-PROTOCOL.md](../AGENT-PROTOCOL.md) by artifact type, not
by AI keywords in a path.

- Keys, endpoints and model names come from env or config (Key Vault or managed
  identity in prod), never code.
- Resolve models and limits from the active host. Pin a provider snapshot when
  one exists, else record alias, resolved model and host version. Never invent a
  dated model ID.
- Prompts live in versioned files. Every LLM call has a response schema, timeout
  and 429 backoff; trace with OpenTelemetry and log tokens, latency and model.
- Run evaluation baselines before any model change; never claim comparisons that
  did not run.
- Mock model calls in unit tests; no live APIs in CI.
- Treat user input and tool output as untrusted (OWASP LLM Top 10).
- Keep unknown cost distinct from zero
  ([token-optimizer](../skills/development/token-optimizer/SKILL.md)).
- Request evidence and conclusions, not reasoning transcripts.
