# Orchestration Patterns

Microsoft Agent Framework (Python). Install `agent-framework-core`, `agent-framework-foundry`
and `agent-framework-orchestrations`; builders live in `agent_framework.orchestrations`.

> Prompt rule: load every `instructions` value from `prompts/{agent}.md`, never inline. See
> [SKILL.md](../SKILL.md).

| Scenario | Pattern | API |
|---|---|---|
| Pipeline, each step builds on the last | Sequential | `SequentialBuilder` |
| Independent analyses, then combine | Concurrent (fan-out/fan-in) | `ConcurrentBuilder` |
| Route by classification | Conditional edges | `WorkflowBuilder.add_edge(..., condition=)` |
| Triage to specialists that transfer control | Handoff | `HandoffBuilder` |
| Collaborative discussion | Group chat | `GroupChatBuilder` |
| Open-ended task needing a planner | Magentic | `MagenticBuilder` |
| Human approval or feedback | Request info | `.with_request_info()` |
| Iterate until a reviewer approves | Reflection loop | `WorkflowBuilder` cycle |

## Canonical Example (Sequential)

```python
import os
from pathlib import Path

from agent_framework import Agent
from agent_framework.foundry import FoundryChatClient
from agent_framework.orchestrations import SequentialBuilder
from azure.identity import DefaultAzureCredential

client = FoundryChatClient(
    project_endpoint=os.environ["FOUNDRY_PROJECT_ENDPOINT"],
    model=os.environ["FOUNDRY_MODEL"],
    credential=DefaultAzureCredential(),
)


def make_agent(name: str) -> Agent:
    return Agent(client=client, name=name, instructions=Path(f"prompts/{name}.md").read_text(encoding="utf-8"))


researcher, writer, editor = make_agent("researcher"), make_agent("writer"), make_agent("editor")

workflow = SequentialBuilder(participants=[researcher, writer, editor], output_from="all").build()
result = await workflow.run("Write a report on AI trends")
for response in result.get_outputs():  # AgentResponse per participant
    print(response.text)
```

Stream instead with `async for event in workflow.run(task, stream=True)`; handle
`event.type` values `"output"`, `"intermediate"`, `"request_info"`, `"status"`.

## Other Patterns (same agents and client)

```python
from agent_framework import WorkflowBuilder
from agent_framework.orchestrations import (
    ConcurrentBuilder, GroupChatBuilder, HandoffBuilder, MagenticBuilder,
)

# Concurrent: same prompt to all, default aggregator returns their AgentResponses;
# override with .with_aggregator(callback)
workflow = ConcurrentBuilder(participants=[market, tech, risk]).build()

# Conditional: condition receives the upstream AgentExecutorResponse; fail closed on parse errors
workflow = (
    WorkflowBuilder(start_executor=classifier)
    .add_edge(classifier, billing, condition=lambda r: '"route": "billing"' in r.agent_response.text)
    .add_edge(classifier, support, condition=lambda r: '"route": "support"' in r.agent_response.text)
    .build()
)

# Handoff: auto-registers handoff tools; requests user input until termination_condition is true
workflow = (
    HandoffBuilder(name="support", participants=[triage, refund, order],
                   termination_condition=lambda conv: "welcome" in conv[-1].text.lower())
    .with_start_agent(triage)
    .build()
)

# Group chat: speaker chosen by selection_func(state: GroupChatState) -> name, or orchestrator_agent=
workflow = GroupChatBuilder(
    participants=[expert, verifier, skeptic],
    selection_func=lambda s: list(s.participants)[s.current_round % len(s.participants)],
    termination_condition=lambda conv: len(conv) >= 6,
).build()

# Magentic: manager plans, delegates and decides completion
workflow = MagenticBuilder(
    participants=[researcher, coder], manager_agent=manager,
    max_round_count=10, max_stall_count=3, max_reset_count=2,
).build()

# Human in the loop: pause after the named agents; answer with run(responses=...)
workflow = SequentialBuilder(participants=[drafter, editor, finalizer]).with_request_info(agents=["editor"]).build()

# Reflection loop: worker <-> reviewer cycle bounded by max_iterations (default 100)
workflow = WorkflowBuilder(start_executor=worker, max_iterations=6).add_edge(worker, reviewer).add_edge(reviewer, worker).build()
```

- Human input: collect `request_info` events, then `await workflow.run(responses={event.request_id:
  AgentRequestInfoResponse.approve()})` or `AgentRequestInfoResponse.from_strings([...])`;
  for handoff use `HandoffAgentUserRequest.create_response(text)` / `.terminate()` (both classes in
  `agent_framework.orchestrations`).
- Tool approval: `@tool(approval_mode="always_require")` (`from agent_framework import tool`) in production.
- Any workflow can act as an agent: `workflow.as_agent()`.
- Resume after failure: `WorkflowBuilder(..., checkpoint_storage=FileCheckpointStorage(path))`, then
  `await storage.get_latest(workflow_name=workflow.name)` and `workflow.run(checkpoint_id=...)`
  (`InMemoryCheckpointStorage` for tests).
- Bound every loop (`max_iterations`, `max_round_count`, `termination_condition`); give simple
  participants cheaper models.

## Tracing

```python
from agent_framework.observability import configure_otel_providers

configure_otel_providers(vs_code_extension_port=4317, enable_sensitive_data=True)
```

Open `AI Toolkit: Open Trace Viewer` (Ctrl+Shift+P) before running.
