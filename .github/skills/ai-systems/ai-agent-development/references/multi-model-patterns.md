# Multi-Model Agent Patterns

## Environment

`.env` for local development (in `.gitignore`); commit only `.env.example`. Use
`DefaultAzureCredential` (RBAC) rather than API keys outside local runs.

```env
# Read by FoundryChatClient and the examples in these references
FOUNDRY_PROJECT_ENDPOINT=https://<resource>.services.ai.azure.com/api/projects/<project>
FOUNDRY_MODEL=<evaluated-deployment-id>
# Read by the bundled scripts (scaffold-agent.py, run-model-comparison.py)
FOUNDRY_ENDPOINT=https://<resource>.services.ai.azure.com
FOUNDRY_API_KEY=<local only>
# Tiers
MODEL_DEPLOYMENT_NAME=<balanced-deployment-id>
MODEL_FAST=<fast-deployment-id>
MODEL_REASONING=<reasoning-deployment-id>
MODEL_EMBEDDING=<embedding-deployment-id>
APPLICATIONINSIGHTS_CONNECTION_STRING=
```

## Routing and Fallback

| Tier | Deployment var | Use for | Rule |
|---|---|---|---|
| fast | `MODEL_FAST` | Classification, summarization, routing | Default; must meet the low-cost budget |
| standard | `MODEL_DEPLOYMENT_NAME` | Code generation, general work | Best measured quality/cost |
| reasoning | `MODEL_REASONING` | Architecture review, complex analysis | Only when eval gains justify cost |

Unknown task types route to `standard`. Fall back only on throttling or outage, never on invalid
requests or content-filter blocks (the same input fails everywhere).

```python
import openai
from agent_framework import Agent, AgentResponse
from agent_framework.exceptions import ChatClientContentFilterException, ChatClientException

RETRYABLE = (openai.RateLimitError, openai.APIConnectionError, openai.InternalServerError)


async def run_with_fallback(agents: list[Agent], query: str) -> AgentResponse:
    """agents: one Agent per deployment, in preference order (for example fast, standard)."""
    last_error: Exception | None = None
    for agent in agents:
        try:
            return await agent.run(query)
        except ChatClientContentFilterException:
            raise
        except ChatClientException as error:
            if not isinstance(error.__cause__, RETRYABLE):
                raise
            last_error = error
    raise RuntimeError("All deployments in the fallback chain failed") from last_error
```

Cache deterministic prompts and track token usage per model through tracing
([tracing-and-evaluation.md](tracing-and-evaluation.md)).
