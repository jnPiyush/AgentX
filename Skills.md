---
description: 'Compressed skill index for AI agents. 54 skills across 10 categories. Load only relevant skills per task.'
---

# Skills Index

54 skills across 10 categories. Read a skill's SKILL.md only when the task matches; never load
all 54 skills. Path: `.github/skills/{category}/{skill}/SKILL.md` (optional `scripts/`,
`references/`, `assets/`). Background skills set `user-invocable: false` but stay loadable.
General engineering practice (design principles, debugging, documentation, API and
frontend basics) needs no skill; skills hold Frontier contracts and precise domain facts.

## Skills by Category

| Category | Skills |
|----------|--------|
| architecture | cost-analysis, infra-governance, low-code-vs-pro-code, security |
| development | code-review, cowork-plugin-creator, cowork-skill-creator, iterative-loop, no-ai-slop, scrub, skill-creator, testing, token-optimizer |
| operations | yaml-pipelines |
| data | fabric-analytics, fabric-data-agent, fabric-forecasting, powerbi |
| ai-systems | agent-memory-systems, ai-agent-development, ai-safety-and-red-teaming, azure-foundry, cognitive-architecture, foundry-sdk, mcp-apps-development, mcp-server-development |
| design | anti-slop, design-system-reasoning, impeccable-integration, prototype-audit, prototype-craft, usability-heuristics, ux-ui-design, working-prototype-app |
| domain | audit-assurance, financial-services, legal, oil-and-gas, tax |
| low-code | canvas-app-yaml, copilot-studio-agents, dataverse-plugins, dataverse-schema, environment-variables, model-driven-app, pac-cli, pcf-controls, power-automate-desktop, power-automate-flow-json, power-pages, security-roles, solution-anatomy |
| product | prd |
| diagrams | diagram-as-code |

## Task Routing

| Task | Skills |
|------|--------|
| Security feature or audit | security, testing |
| Code review or quality loop | code-review, iterative-loop, testing |
| Code hygiene before review | scrub |
| Prose edit or AI-slop audit | no-ai-slop |
| New Frontier skill | skill-creator |
| Cowork skill or plugin package | cowork-skill-creator or cowork-plugin-creator, skill-creator |
| Token budget | token-optimizer |
| Cost estimate | cost-analysis, infra-governance |
| IaC review, resource naming, topology | infra-governance, security, cost-analysis |
| Low-code vs pro-code choice | low-code-vs-pro-code |
| Power Platform solution | solution-anatomy, pac-cli, plus the matching low-code skill |
| CI/CD | yaml-pipelines |
| AI agent | ai-agent-development, cognitive-architecture, mcp-server-development |
| Foundry | azure-foundry, foundry-sdk, ai-agent-development |
| MCP app UI | mcp-apps-development, mcp-server-development |
| AI safety, agent memory | ai-safety-and-red-teaming; agent-memory-systems, cognitive-architecture |
| Fabric data | fabric-analytics, then fabric-data-agent or fabric-forecasting |
| Power BI | powerbi, fabric-analytics |
| UX design or prototype | impeccable-integration, design-system-reasoning, anti-slop, ux-ui-design, prototype-craft or working-prototype-app |
| Prototype validation | prototype-audit, usability-heuristics |
| PRD | prd |
| Diagram | diagram-as-code |
| Industry advisory | oil-and-gas, financial-services, audit-assurance, tax or legal |

## Workflow Chains

Format `scenario|skill->skill`; load only the skill for the active phase.

```text
Prototype Build|impeccable-integration->design-system-reasoning->ux-ui-design->prototype-craft->working-prototype-app->prototype-audit
Prototype Validation|prototype-audit->usability-heuristics
Fabric Agent|fabric-analytics->fabric-data-agent->code-review
Forecasting|fabric-analytics->fabric-forecasting->testing->code-review
Foundry SDK App|foundry-sdk->azure-foundry->ai-agent-development->code-review
New Skill|skill-creator->testing->code-review
```

See also: [AGENTS.md](AGENTS.md) | [agentskills.io](https://agentskills.io/specification)