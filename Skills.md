description: 'Compressed skill index for AI agents. 63 skills across 10 categories. Load only relevant skills per task.'

# Skills Index

63 skills across 10 categories. Read a skill's SKILL.md only when the task matches; never load
all 63 skills. Path: `.github/skills/{category}/{skill}/SKILL.md` (optional `scripts/`,
`references/`, `assets/`). Background skills set `user-invocable: false` but stay loadable.

## Skills by Category

| Category | Skills |
|----------|--------|
| architecture | api-design, core-principles, cost-analysis, infra-governance, low-code-vs-pro-code, security |
| development | code-optimization, code-review, cowork-plugin-creator, cowork-skill-creator, documentation, iterative-loop, karpathy-guidelines, no-ai-slop, scrub, skill-creator, systematic-debugging, testing, token-optimizer |
| operations | yaml-pipelines |
| data | fabric-analytics, fabric-data-agent, fabric-forecasting, powerbi |
| ai-systems | agent-memory-systems, ai-agent-development, ai-safety-and-red-teaming, azure-foundry, cognitive-architecture, foundry-sdk, iterative-retrieval, mcp-apps-development, mcp-server-development, reasoning-models |
| design | anti-slop, design-system-reasoning, frontend-ui, impeccable-integration, prototype-audit, prototype-craft, usability-heuristics, ux-ui-design, working-prototype-app |
| domain | audit-assurance, financial-services, legal, oil-and-gas, tax |
| low-code | canvas-app-yaml, copilot-studio-agents, dataverse-plugins, dataverse-schema, environment-variables, model-driven-app, pac-cli, pcf-controls, power-automate-desktop, power-automate-flow-json, power-pages, security-roles, solution-anatomy |
| product | prd |
| diagrams | diagram-as-code |

## Task Routing

| Task | Skills |
|------|--------|
| API implementation | api-design, security, testing, documentation |
| Security feature or audit | security, testing |
| Bug fix | karpathy-guidelines, testing |
| Stalled or repeat-failure bug | systematic-debugging, karpathy-guidelines |
| Code optimization | code-optimization, karpathy-guidelines, core-principles, testing |
| Code review | code-review, karpathy-guidelines, security, testing |
| Quality loop | iterative-loop, karpathy-guidelines, testing, code-review |
| Documentation | documentation |
| Prose edit or AI-slop audit | no-ai-slop |
| New Frontier skill | skill-creator |
| Cowork skill or plugin package | cowork-skill-creator or cowork-plugin-creator, skill-creator |
| Token budget, scoped subagent reads | token-optimizer, iterative-retrieval |
| Cost estimate | cost-analysis, infra-governance |
| IaC review, resource naming, topology | infra-governance, security, cost-analysis |
| Low-code vs pro-code choice | low-code-vs-pro-code, core-principles |
| Power Platform solution | solution-anatomy, pac-cli, plus the matching low-code skill |
| CI/CD | yaml-pipelines |
| AI agent | ai-agent-development, cognitive-architecture, mcp-server-development |
| Foundry | azure-foundry, foundry-sdk, ai-agent-development |
| MCP app UI | mcp-apps-development, mcp-server-development, frontend-ui |
| Reasoning models, AI safety, agent memory | reasoning-models; ai-safety-and-red-teaming; agent-memory-systems, cognitive-architecture |
| Fabric data | fabric-analytics, then fabric-data-agent or fabric-forecasting |
| Power BI | powerbi, fabric-analytics |
| UX design or prototype | impeccable-integration, design-system-reasoning, anti-slop, ux-ui-design, prototype-craft, frontend-ui or working-prototype-app |
| Prototype validation | prototype-audit, usability-heuristics |
| PRD | prd |
| Diagram | diagram-as-code |
| Industry advisory | oil-and-gas, financial-services, audit-assurance, tax or legal, plus documentation |

## Workflow Chains

Format `scenario|skill->skill`; load only the skill for the active phase. For chains of 5+
skills, commit and test at each skill boundary.

```text
Design System|design-system-reasoning->ux-ui-design->prototype-craft->frontend-ui
Prototype Build|impeccable-integration->design-system-reasoning->ux-ui-design->prototype-craft->working-prototype-app->prototype-audit
Prototype Validation|prototype-audit->usability-heuristics
REST API|api-design->security->testing->code-review
Microservice|core-principles->api-design->testing->code-review
Full Feature|ux-ui-design->core-principles->api-design->security->testing
Cost-Aware Architecture|cost-analysis->infra-governance->core-principles->documentation
IaC Governance Gate|infra-governance->security->code-review
Prototype Topology Selection|infra-governance->cost-analysis->api-design->testing
Fabric ETL|fabric-analytics->testing->code-review
Fabric Agent|fabric-analytics->fabric-data-agent->code-review
Forecasting|fabric-analytics->fabric-forecasting->testing->code-review
Power BI Report|powerbi->fabric-analytics->documentation->code-review
AI Agent|ai-agent-development->testing->code-review
Agent Memory System|agent-memory-systems->cognitive-architecture->testing
Foundry SDK App|foundry-sdk->azure-foundry->ai-agent-development->code-review
MCP Server|mcp-server-development->testing->code-review
Code Optimization|scrub->code-optimization->testing->code-review
New Skill|skill-creator->documentation->testing->code-review
Security Audit|security->testing->code-review
Advisory Brief|{domain skill}->documentation
```

See also: [AGENTS.md](AGENTS.md) | [agentskills.io](https://agentskills.io/specification)
