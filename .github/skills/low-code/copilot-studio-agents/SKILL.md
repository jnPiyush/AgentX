---
name: "copilot-studio-agents"
description: 'Design Copilot Studio agents (topics, knowledge, actions, auth, channels) that ship as a Bot component in a solution; use when authoring or reviewing conversational agent source.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x"]
  platforms: ["power-platform", "copilot-studio", "power-virtual-agents", "dataverse"]
---

# Copilot Studio Agents

## When to Use
- Building a conversational agent (support, FAQ, task automation) over Dataverse and enterprise knowledge.
- Adding topics, generative answers, actions (flows, connectors, MCP) or channels to an agent.

## Why This Is a Skill
Gives the topic YAML node model, the Bot component layout and routing rules. The on-disk schema is newer and less stable than Dataverse or canvas source, so treat shapes as guidance.

## Prerequisites
- A solution export of a real agent to verify YAML shapes against. `pac copilot` is preview; export, import and maker-portal edits are maker-run, never by the agent.

## Decision Guide
- Deterministic or compliance-bound path: authored classic topic (trigger phrases + dialog tree).
- Open-ended assistant with many tools: generative orchestration (LLM picks topics, actions, knowledge). Most agents combine both.
- Read or write Dataverse or external systems: flow action, see [power-automate-flow-json](../power-automate-flow-json/SKILL.md).
- Packaging: [solution-anatomy](../solution-anatomy/SKILL.md).

## Core Rules
```text
src/bots/<schemaname>/                        bot.xml configuration.json
src/botcomponents/<schemaname>.topic.<Name>/  botcomponent.xml data   # data = topic YAML
src/botcomponents/<schemaname>.gpt.default/   botcomponent.xml data   # agent instructions
```
- The Bot is a Dataverse component (its own RootComponent) plus `botcomponent` rows for topics, actions and knowledge; copy a real export's `bot.xml` and `botcomponent.xml` shapes.
- Topic: `kind: AdaptiveDialog`; `beginDialog.kind: OnRecognizedIntent`; `intent.triggerQueries` list; `actions` list of nodes.
- Nodes: `Question` (`prompt`, `property: Topic.X`, `entity` e.g. `NumberPrebuiltEntity`), `SendActivity` (`activity`, interpolate `{Topic.X}`), `InvokeFlowAction` (`flowId`, `inputs` as `=Topic.X`, `outputs`), `InvokeConnectorAction`, `ConditionGroup`, `BeginDialog`, `SearchAndSummarizeContent` (generative answers).
- Knowledge: public URL, SharePoint/OneDrive, Dataverse tables, uploaded files, custom search. Authored topics win over generative answers when a trigger matches; scope sources tightly and enable in-domain-only answers.
- Auth: none, Microsoft Entra ID (user identity flows to actions) or manual OAuth; use Entra when actions act as the signed-in user. Channels: Teams, Microsoft 365 Copilot, custom website, Direct Line (secure its secret).
- Flow, connector and MCP actions declare typed inputs/outputs and use least-privilege connections.

## Workflow
1. Choose the mode per path; write distinct, specific trigger phrases.
2. Author the bot, topic `data` YAML and knowledge components; wire flow, connector or MCP actions.
3. Compare shapes with a real export, then run `pac solution pack` locally.
4. Hand the maker the import, test-pane and per-channel publish steps.

## Checklist
- Trigger phrases do not overlap across topics.
- Generative answers grounded in scoped sources; compliance steps are explicit topics.
- Every action has typed inputs/outputs and least privilege.

## Pitfalls
- Ungrounded generative answers over the open web: hallucination and data-leak risk.
- Hand-edited exported YAML not re-validated: the preview schema drifts.

## Troubleshooting
- Wrong topic fires: narrow overlapping trigger phrases or make the path an authored topic.
- Bot or topics missing after import: confirm the Bot RootComponent and `botcomponent` rows round-trip in an export.
