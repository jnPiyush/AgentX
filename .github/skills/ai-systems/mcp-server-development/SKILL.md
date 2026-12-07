---
name: "mcp-server-development"
description: 'Build Model Context Protocol servers that expose tools, resources and prompts to AI agents. Use when creating MCP servers in TypeScript or Python, defining tools or resources, or configuring them in VS Code.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
compatibility:
 languages: ["typescript", "python", "csharp"]
 frameworks: ["mcp-sdk"]
 platforms: ["windows", "linux", "macos"]
---

# MCP Server Development

## When to Use
- Exposing an API, database or service as agent-callable tools for Copilot, Claude or other MCP clients.
- Sharing prompt templates or read-only resources through MCP.

## Why This Is a Skill
- Pins the SDK entry points, VS Code config files and the skill-first rule that keeps knowledge out of MCP servers.

## Prerequisites
- TypeScript: `npm install @modelcontextprotocol/sdk zod`. Python: `pip install mcp`. Test with `npx @modelcontextprotocol/inspector node dist/server.js`.

## Decision Guide
- Read-only data -> Resource (URI-based, set `mimeType`, URI templates like `db://users/{id}`, cursor pagination).
- Actions or side effects -> Tool (typed input, structured output).
- Reusable parameterized prompts -> Prompt.
- Knowledge only (conventions, workflows) -> write a SKILL.md, not a server; hybrid -> skill orchestrates, MCP executes. Full MCP tool schemas can cost 23K-50K context tokens vs 200-500 for a skill.
- Transport: stdio for local tools and VS Code; SSE for remote multi-client; Streamable HTTP for production APIs.
- Interactive UI in the host -> `mcp-apps-development`.

## Core Rules
- TypeScript: `McpServer` from `@modelcontextprotocol/sdk/server/mcp.js`, `StdioServerTransport` from `.../server/stdio.js`; `server.tool(name, zodShape, handler)`, `server.resource(name, uri, handler)`, then `await server.connect(transport)`.
- Python: `from mcp.server.fastmcp import FastMCP`; decorate with `@mcp.tool()` and `@mcp.resource("config://app")`; docstrings become descriptions.
- Tools return `{ content: [{ type: "text", text }] }`; on failure return `isError: true` with a clear message instead of throwing.
- One tool, one action; descriptive names (`search-issues`); typed inputs (Zod, Pydantic, JSON Schema), never `any`.
- Validate all agent input, expose least privilege, filter secrets from responses, rate-limit and audit-log calls.
- Keep servers stateless; put session state in external stores.

## Workflow
1. Choose primitives and transport with the Decision Guide.
2. Implement with the SDK; project layout `src/server.ts`, `src/tools/`, `src/resources/`, `src/prompts/`.
3. Configure: `.vscode/mcp.json` (workspace, overrides) or `.mcp.json` at repo root (team-shared), shape `{"servers": {"name": {"command", "args", "env"}}}`; secrets via `${input:varName}`.
4. Test in MCP Inspector, then with `Client` from `@modelcontextprotocol/sdk/client/index.js`.

## Checklist
- [ ] Every tool has a description and typed input
- [ ] Errors return `isError: true`
- [ ] No hardcoded secrets; `${input:...}` in config
- [ ] Inspector run succeeds

## Pitfalls
- Mega-tools switching on a "command" string; servers built only to teach conventions.

## Troubleshooting
- Server not listed in VS Code: check `mcp.json` path, `command` and `args`, and that the build output exists.
- Agent ignores a tool: improve its name and description.
- Tool call crashes the session: catch exceptions and return `isError: true`.
