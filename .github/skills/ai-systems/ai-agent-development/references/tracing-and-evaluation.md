# AI Agent Tracing and Evaluation

## Tracing (OpenTelemetry)

Agent Framework is natively instrumented; configure where telemetry goes once at startup, before
any agent runs.

```python
from agent_framework.observability import configure_otel_providers

# AI Toolkit trace viewer (gRPC 4317); open it BEFORE running the agent
configure_otel_providers(vs_code_extension_port=4317, enable_sensitive_data=True)
```

- Open the viewer: Ctrl+Shift+P -> `AI Toolkit: Open Trace Viewer`.
- `configure_otel_providers()` with no arguments reads `OTEL_EXPORTER_OTLP_*`; the port can also
  come from `VS_CODE_EXTENSION_PORT`; `enable_console_exporters=True` prints locally.
- Call it once; never call it twice in one process.
- Foundry + Application Insights: `await client.configure_azure_monitor(enable_sensitive_data=True)`
  on a `FoundryChatClient` (needs `azure-monitor-opentelemetry>=1.8.10,<2`).

## Evaluation

Dataset format, built-in evaluator names and data mappings, the canonical run, custom evaluators
and thresholds: [evaluation-guide.md](evaluation-guide.md). Multi-model comparison:
[model-change-test-automation.md](model-change-test-automation.md). Judge design and drift:
[model-drift-judge-patterns.md](model-drift-judge-patterns.md).
