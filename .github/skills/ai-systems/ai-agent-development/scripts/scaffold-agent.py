#!/usr/bin/env python3
"""Scaffold an AI agent project with Agent Framework boilerplate.

Generates a production-ready agent project structure with:
- Agent Framework client setup (Python or .NET)
- OpenTelemetry tracing configuration
- Evaluation harness template
- Environment variable template (.env)
- Project configuration (pyproject.toml or .csproj)

Usage:
 python scaffold-agent.py --name my-agent
 python scaffold-agent.py --name my-agent --runtime dotnet
 python scaffold-agent.py --name my-agent --pattern multi-agent
 python scaffold-agent.py --name my-agent --with-eval --with-mcp
"""

import argparse
import os
import sys
from pathlib import Path
from datetime import datetime


def create_file(path: Path, content: str) -> None:
    """Create a file with content, making parent directories as needed."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    print(f" Created: {path}")


def scaffold_python_agent(
    root: Path, name: str, pattern: str, with_eval: bool, with_mcp: bool
) -> None:
    """Generate Python agent project structure."""

    # pyproject.toml
    deps = [
        '"agent-framework-foundry>=1.16.0"',
        '"azure-identity>=1.19.0"',
        '"opentelemetry-exporter-otlp-proto-grpc>=1.30.0"',
        '"python-dotenv>=1.0.0"',
    ]
    if pattern in ("multi-agent", "sequential"):
        deps.append('"agent-framework-orchestrations>=1.4.0"')
    if with_eval:
        deps.append('"azure-ai-evaluation>=1.0.0"')
    if with_mcp:
        deps.append('"mcp>=2.2.0,<3"')

    deps_str = ",\n ".join(deps)

    create_file(
        root / "pyproject.toml",
        f"""[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"

[project]
name = "{name}"
version = "0.1.0"
description = "AI Agent built with Microsoft Agent Framework"
requires-python = ">=3.11"
dependencies = [
 {deps_str},
]

[project.optional-dependencies]
dev = [
 "pytest>=8.0",
 "pytest-asyncio>=0.23.0",
 "ruff>=0.4.0",
]

[tool.ruff]
target-version = "py311"
line-length = 120

[tool.ruff.lint]
select = ["E", "F", "I", "UP", "B", "SIM"]

[tool.pytest.ini_options]
asyncio_mode = "auto"
testpaths = ["tests"]
""",
    )

    # .env template
    create_file(
        root / ".env.template",
        f"""# Copy to .env. Auth is keyless: DefaultAzureCredential (az login locally,
# managed identity in Azure).
FOUNDRY_PROJECT_ENDPOINT=https://<resource>.services.ai.azure.com/api/projects/<project>
FOUNDRY_MODEL=<evaluated-deployment-id>

# OpenTelemetry (optional) - read by configure_otel_providers()
OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4317
OTEL_SERVICE_NAME={name}
"""
        + (
            """
# Judge model for evaluation/evaluate.py
EVAL_AZURE_OPENAI_ENDPOINT=https://<resource>.openai.azure.com
EVAL_MODEL=<judge-deployment-id>
"""
            if with_eval
            else ""
        ),
    )

    # .env (gitignored placeholder)
    create_file(
        root / ".gitignore",
        """# Environment
.env
.env.local

# Python
__pycache__/
*.py[cod]
*.egg-info/
dist/
build/
.venv/
venv/

# IDE
.vscode/
.idea/

# Traces and outputs
traces/
outputs/
""",
    )

    # Main agent module
    if pattern == "single":
        agent_code = _python_single_agent(name)
    elif pattern == "multi-agent":
        agent_code = _python_multi_agent(name)
    elif pattern == "sequential":
        agent_code = _python_sequential_workflow(name)
    else:
        agent_code = _python_single_agent(name)

    package = root / "src" / name.replace("-", "_")
    create_file(package / "__init__.py", "")
    create_file(package / "client.py", _python_client(name))
    create_file(package / "agent.py", agent_code)

    create_file(
        package / "tracing.py",
        f"""\"\"\"OpenTelemetry tracing for {name}.\"\"\"

from agent_framework.observability import configure_otel_providers


def setup_tracing() -> None:
    \"\"\"Configure OpenTelemetry providers; Agent Framework spans are emitted by default.

    Exporters come from OTEL_* environment variables such as OTEL_EXPORTER_OTLP_ENDPOINT.
    Call this before creating agents.
    \"\"\"
    configure_otel_providers()
""",
    )

    # Main entry point
    create_file(
        root / "src" / name.replace("-", "_") / "main.py",
        f"""\"\"\"Entry point for {name} agent.\"\"\"

import asyncio
import os

from dotenv import load_dotenv

from .tracing import setup_tracing
from .agent import run_agent

async def main() -> None:
 \"\"\"Initialize and run the agent.\"\"\"
 load_dotenv()
 setup_tracing()

 query = os.getenv("AGENT_QUERY", "Hello! What can you help me with?")
 result = await run_agent(query)
 print(f"\\nAgent response:\\n{{result}}")

if __name__ == "__main__":
 asyncio.run(main())
""",
    )

    # Tests
    create_file(root / "tests" / "__init__.py", "")
    create_file(
        root / "tests" / "test_agent.py",
        f"""\"\"\"Tests for {name} agent.\"\"\"

import pytest

@pytest.mark.asyncio
async def test_agent_responds():
 \"\"\"Agent should return a non-empty response.\"\"\"
 from {name.replace("-", "_")}.agent import run_agent

 # Note: Requires valid credentials in .env
 # For CI, mock the client or use a test endpoint
 # result = await run_agent("Hello")
 # assert result is not None
 # assert len(result) > 0
 pytest.skip("Requires valid AI endpoint credentials")
""",
    )

    # Evaluation harness (optional)
    if with_eval:
        create_file(
            root / "evaluation" / "evaluate.py",
            f"""\"\"\"Evaluation harness for {name} agent.\"\"\"

import asyncio
import json
import os
from pathlib import Path

from azure.ai.evaluation import (
    CoherenceEvaluator,
    FluencyEvaluator,
    GroundednessEvaluator,
    RelevanceEvaluator,
    evaluate,
)
from dotenv import load_dotenv


def agent_target(query: str) -> dict:
    \"\"\"Run the agent for one dataset row; evaluate() maps the result to ${{target.response}}.\"\"\"
    from {name.replace("-", "_")}.agent import run_agent

    return {{"response": asyncio.run(run_agent(query))}}


def run_evaluation():
    \"\"\"Run the agent over test_dataset.jsonl and score it with AI-assisted evaluators.\"\"\"
    load_dotenv()
    dataset_path = Path(__file__).parent / "test_dataset.jsonl"
    model_config = {{
        "azure_endpoint": os.environ["EVAL_AZURE_OPENAI_ENDPOINT"],
        "azure_deployment": os.environ["EVAL_MODEL"],
    }}
    mapping = {{
        "query": "${{data.query}}",
        "context": "${{data.context}}",
        "response": "${{target.response}}",
    }}

    results = evaluate(
        data=str(dataset_path),
        target=agent_target,
        evaluators={{
            "coherence": CoherenceEvaluator(model_config=model_config),
            "fluency": FluencyEvaluator(model_config=model_config),
            "groundedness": GroundednessEvaluator(model_config=model_config),
            "relevance": RelevanceEvaluator(model_config=model_config),
        }},
        evaluator_config={{"default": {{"column_mapping": mapping}}}},
        output_path="evaluation/results.json",
    )
    print(json.dumps(results.get("metrics", results), indent=2))


if __name__ == "__main__":
    run_evaluation()
""",
        )

        create_file(
            root / "evaluation" / "test_dataset.jsonl",
            """{"query": "What is the capital of France?", "ground_truth": "Paris", "context": "France is a country in Europe."}
{"query": "What is 2 + 2?", "ground_truth": "4", "context": "Basic arithmetic question."}
""",
        )

    # MCP server (optional): exposes the agent itself as an MCP tool over stdio
    if with_mcp:
        create_file(
            package / "mcp_server.py",
            f"""\"\"\"Expose the {name} agent as an MCP server over stdio.\"\"\"

from datetime import datetime, timezone
from typing import Annotated

import anyio
from agent_framework import Agent, tool
from mcp.server.stdio import stdio_server

from .client import build_client


@tool(approval_mode="never_require")
def get_timestamp() -> Annotated[str, "Current UTC timestamp in ISO 8601."]:
    return datetime.now(timezone.utc).isoformat()


async def serve() -> None:
    agent = Agent(
        client=build_client(),
        name="{name}",
        description="Answers questions for {name}.",
        tools=[get_timestamp],
    )
    server = agent.as_mcp_server()
    async with stdio_server() as (read_stream, write_stream):
        await server.run(read_stream, write_stream, server.create_initialization_options())


if __name__ == "__main__":
    anyio.run(serve)
""",
        )

    # README
    create_file(
        root / "README.md",
        f"""# {name}

AI Agent built with [Microsoft Agent Framework](https://github.com/microsoft/agent-framework).

## Setup

```bash
# Create virtual environment
python -m venv .venv
source .venv/bin/activate # Linux/Mac
# .venv\\Scripts\\activate # Windows

# Install dependencies
pip install -e ".[dev]"

# Configure environment (keyless auth: run `az login` locally)
cp .env.template .env
```

## Run

```bash
python -m {name.replace("-", "_")}.main
```
{"" if not with_mcp else chr(10) + "MCP server (stdio): `python -m " + name.replace("-", "_") + ".mcp_server`" + chr(10)}
## Test

```bash
pytest
```
{"## Evaluate" if with_eval else ""}
{"```bash" if with_eval else ""}
{"python evaluation/evaluate.py" if with_eval else ""}
{"```" if with_eval else ""}

## Architecture

- **Pattern**: {pattern}
- **Runtime**: Python 3.11+, Microsoft Agent Framework with `FoundryChatClient`
- **Tracing**: OpenTelemetry via `configure_otel_providers()`
{"- **MCP**: agent exposed as an MCP server" if with_mcp else ""}
""",
    )


def _python_client(name: str) -> str:
    """Generate the shared Foundry chat client factory."""
    return f"""\"\"\"Foundry chat client for {name}. Keyless auth via DefaultAzureCredential.\"\"\"

import os

from agent_framework.foundry import FoundryChatClient
from azure.identity import DefaultAzureCredential


def build_client() -> FoundryChatClient:
    return FoundryChatClient(
        project_endpoint=os.environ["FOUNDRY_PROJECT_ENDPOINT"],
        model=os.environ["FOUNDRY_MODEL"],
        credential=DefaultAzureCredential(),
    )
"""


_FINAL_TEXT = '''

def _final_text(outputs: list) -> str:
    """Return the text of the last workflow output (AgentResponse or list of Message)."""
    if not outputs:
        return ""
    last = outputs[-1]
    if isinstance(last, list):
        last = last[-1] if last else ""
    return getattr(last, "text", str(last))
'''


def _python_single_agent(name: str) -> str:
    """Generate single agent pattern code."""
    return f"""\"\"\"Single agent implementation for {name}.\"\"\"

from agent_framework import Agent

from .client import build_client

INSTRUCTIONS = \"\"\"You are a helpful AI assistant.

TASK: Answer the user's question accurately and concisely.

CONSTRAINTS:
- Be factual and cite sources when possible
- Say "I don't know" if uncertain
- Keep responses under 500 words
\"\"\"


async def run_agent(query: str) -> str:
    \"\"\"Run the agent with a single query.\"\"\"
    agent = Agent(client=build_client(), name="{name}", instructions=INSTRUCTIONS)
    response = await agent.run(query)
    return response.text
"""


def _python_multi_agent(name: str) -> str:
    """Generate multi-agent (group chat) pattern code."""
    return f"""\"\"\"Group chat orchestration for {name}.\"\"\"

from agent_framework import Agent
from agent_framework.orchestrations import GroupChatBuilder, GroupChatState

from .client import build_client

MAX_MESSAGES = 7  # user task + two researcher/writer/reviewer rounds


def round_robin(state: GroupChatState) -> str:
    names = list(state.participants.keys())
    return names[state.current_round % len(names)]


async def run_agent(query: str) -> str:
    \"\"\"Run researcher, writer and reviewer in a round-robin group chat.\"\"\"
    client = build_client()
    researcher = Agent(
        client=client,
        name="Researcher",
        instructions="You research topics thoroughly. Provide factual information with sources.",
    )
    writer = Agent(
        client=client,
        name="Writer",
        instructions="You write clear, engaging content based on the research provided.",
    )
    reviewer = Agent(
        client=client,
        name="Reviewer",
        instructions="You review content for accuracy, clarity and completeness. Suggest improvements.",
    )
    workflow = GroupChatBuilder(
        participants=[researcher, writer, reviewer],
        selection_func=round_robin,
        termination_condition=lambda conversation: len(conversation) >= MAX_MESSAGES,
    ).build()
    result = await workflow.run(query)
    return _final_text(result.get_outputs())
""" + _FINAL_TEXT


def _python_sequential_workflow(name: str) -> str:
    """Generate sequential workflow pattern code."""
    return f"""\"\"\"Sequential workflow for {name}.\"\"\"

from agent_framework import Agent
from agent_framework.orchestrations import SequentialBuilder

from .client import build_client


async def run_agent(query: str) -> str:
    \"\"\"Run agents in sequence: research -> analyze -> summarize.\"\"\"
    client = build_client()
    researcher = Agent(client=client, name="Researcher", instructions="Gather comprehensive information about the topic.")
    analyzer = Agent(client=client, name="Analyzer", instructions="Identify key insights and patterns in the research.")
    summarizer = Agent(client=client, name="Summarizer", instructions="Write a concise executive summary of the analysis.")
    workflow = SequentialBuilder(participants=[researcher, analyzer, summarizer]).build()
    result = await workflow.run(query)
    return _final_text(result.get_outputs())
""" + _FINAL_TEXT

def scaffold_dotnet_agent(root: Path, name: str, pattern: str, with_eval: bool) -> None:
    """Generate .NET agent project structure (single-agent pattern)."""
    safe_name = name.replace("-", ".")

    create_file(
        root / f"{safe_name}.csproj",
        """<Project Sdk="Microsoft.NET.Sdk">

  <PropertyGroup>
    <OutputType>Exe</OutputType>
    <TargetFramework>net10.0</TargetFramework>
    <ImplicitUsings>enable</ImplicitUsings>
    <Nullable>enable</Nullable>
  </PropertyGroup>

  <ItemGroup>
    <PackageReference Include="Microsoft.Agents.AI.Foundry" Version="1.*" />
    <PackageReference Include="Azure.Identity" Version="1.*" />
    <PackageReference Include="OpenTelemetry.Exporter.OpenTelemetryProtocol" Version="1.*" />
  </ItemGroup>

</Project>
""",
    )

    create_file(
        root / "Program.cs",
        f"""using Azure.AI.Projects;
using Azure.Identity;
using Microsoft.Agents.AI;
using OpenTelemetry;
using OpenTelemetry.Trace;

const string SourceName = "{name}";

// OTLP exporter reads OTEL_EXPORTER_OTLP_ENDPOINT.
using var tracerProvider = Sdk.CreateTracerProviderBuilder()
    .AddSource(SourceName)
    .AddOtlpExporter()
    .Build();

var endpoint = Environment.GetEnvironmentVariable("FOUNDRY_PROJECT_ENDPOINT")
    ?? throw new InvalidOperationException("FOUNDRY_PROJECT_ENDPOINT is not set.");
var model = Environment.GetEnvironmentVariable("FOUNDRY_MODEL")
    ?? throw new InvalidOperationException("FOUNDRY_MODEL must name an evaluated deployment.");

// Keyless auth. In production prefer ManagedIdentityCredential over DefaultAzureCredential.
AIAgent agent = new AIProjectClient(new Uri(endpoint), new DefaultAzureCredential())
    .AsAIAgent(model: model, instructions: "You are a helpful AI assistant.", name: "{name}")
    .AsBuilder()
    .UseOpenTelemetry(sourceName: SourceName)
    .Build();

Console.WriteLine(await agent.RunAsync("Hello! What can you help me with?"));
""",
    )

    create_file(
        root / ".gitignore",
        """bin/
obj/
.vs/
*.user
.env
""",
    )

    create_file(
        root / "README.md",
        f"""# {name}

AI agent built with [Microsoft Agent Framework](https://github.com/microsoft/agent-framework) (.NET 10).

## Setup

Set `FOUNDRY_PROJECT_ENDPOINT` (Foundry project endpoint) and `FOUNDRY_MODEL` (evaluated
deployment). Auth is keyless via `DefaultAzureCredential`; run `az login` locally.
Optional: `OTEL_EXPORTER_OTLP_ENDPOINT` for traces.

## Run

```bash
dotnet run
```

Pattern: single agent. Multi-agent and sequential scaffolds are Python-only.
""",
    )

def main():
    parser = argparse.ArgumentParser(
        description="Scaffold an AI agent project with Agent Framework"
    )
    parser.add_argument("--name", required=True, help="Project name (kebab-case)")
    parser.add_argument(
        "--runtime",
        choices=["python", "dotnet"],
        default="python",
        help="Runtime platform (default: python)",
    )
    parser.add_argument(
        "--pattern",
        choices=["single", "multi-agent", "sequential"],
        default="single",
        help="Agent pattern (default: single)",
    )
    parser.add_argument(
        "--with-eval",
        action="store_true",
        help="Include evaluation harness template",
    )
    parser.add_argument(
        "--with-mcp",
        action="store_true",
        help="Include MCP server template (Python only)",
    )
    parser.add_argument(
        "--output",
        type=str,
        default=None,
        help="Output directory (default: ./<name>)",
    )

    args = parser.parse_args()
    root = Path(args.output or args.name).resolve()

    if root.exists() and any(root.iterdir()):
        print(f"Error: Directory '{root}' already exists and is not empty.")
        sys.exit(1)

    print(f"\nScaffolding AI agent project: {args.name}")
    print(f" Runtime: {args.runtime}")
    print(f" Pattern: {args.pattern}")
    print(f" Output: {root}\n")

    if args.runtime == "python":
        scaffold_python_agent(
            root, args.name, args.pattern, args.with_eval, args.with_mcp
        )
    else:
        scaffold_dotnet_agent(root, args.name, args.pattern, args.with_eval)

    print(f"\n[OK] Agent project scaffolded at: {root}")
    print(f"\nNext steps:")
    if args.runtime == "python":
        print(f" cd {args.name}")
        print(f" python -m venv .venv && .venv/Scripts/activate")
        print(f" pip install -e '.[dev]'")
        print(f" cp .env.template .env # Set FOUNDRY_PROJECT_ENDPOINT and FOUNDRY_MODEL; az login")
        print(f" python -m {args.name.replace('-', '_')}.main")
    else:
        print(f" cd {args.name}")
        print(f" # Set FOUNDRY_PROJECT_ENDPOINT and FOUNDRY_MODEL env vars; az login")
        print(f" dotnet run")


if __name__ == "__main__":
    main()
