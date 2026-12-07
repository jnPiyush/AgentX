---
name: "AI Agent Builder"
agent: "Frontier Engineer"
description: "Scaffold and build an AI agent application using Microsoft Agent Framework and AI Toolkit."
inputs:
 issue_number:
 description: "Issue number for the agent work"
 required: true
 default: ""
---

# AI Agent Builder

Build the AI agent for issue {{issue_number}}. Before coding, read
`.github/skills/ai-systems/ai-agent-development/SKILL.md`,
`docs/artifacts/adr/ADR-{{issue_number}}.md` (if present) and
`.github/instructions/ai.instructions.md`.

1. Use the simplest pattern: single agent (one task, 1-3 tools), multi-agent, or pipeline.
2. Per agent: system prompt in a separate `.md` or `.txt` file, typed tools, model config (deployment, temperature, max tokens), retries, timeouts and fallback.
3. Tracing from day one: OpenTelemetry; local debugging in AI Toolkit Trace Viewer (`Ctrl+Shift+P` -> `AI Toolkit: Open Trace Viewer`); log tokens and latency per call.
4. Before done: dataset of at least 10 representative queries, evaluators (relevance, correctness, safety), thresholds met.
5. No hardcoded credentials (env vars or Key Vault); validate user input; filter model output; least-privilege tool access.

## Output

`## Agent Implementation Summary` with pattern, model deployment, tools, files created
(e.g. `src/agents/<name>.py`, `src/prompts/<name>-system.md`, `src/tools/<name>.py`,
`tests/test_<name>.py`) and evaluation results (query count, pass rate, key metrics).
