---
name: "fabric-data-agent"
description: 'Build, configure and validate conversational Fabric Data Agents over Lakehouse data with the Data Agent SDK. Use when creating agents, writing few-shot SQL, or checking agent accuracy.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-07-13"
 updated: "2025-07-13"
compatibility:
 languages: ["python", "sql", "pyspark"]
 frameworks: ["microsoft-fabric", "fabric-data-agent-sdk"]
 platforms: ["windows", "linux", "macos"]
prerequisites:
 - "Microsoft Fabric workspace with active capacity"
 - "Fabric MCP Server (ms-fabric-mcp-server)"
 - "fabric-data-agent-sdk (pre-installed in Fabric environment)"
 - "Lakehouse with populated Delta tables"
---

# Fabric Data Agent

## When to Use
- Creating a natural-language Q&A agent over Gold Lakehouse tables.
- Adding few-shot examples, or validating an existing agent against known metrics.

## Why This Is a Skill
Encodes the Plan -> Create -> Validate phasing, the T-SQL dialect the agent's SQL endpoint
needs, SDK client names, and the artifact layout that makes agents reproducible.

## Prerequisites
- Fabric workspace on active capacity, Contributor role or higher.
- Fabric MCP Server (ms-fabric-mcp-server); `fabric_data_agent_sdk` (pre-installed in Fabric).
- Lakehouse with populated Gold Delta tables.

## Decision Guide
- New Lakehouse or schema changed -> Phase 1 Plan.
- Approved plan exists, or config tweak only -> Phase 2 Create.
- Agent published, needs proof -> Phase 3 Validate.
- Users want ad-hoc SQL -> Warehouse/SQL endpoint; dashboards -> Power BI; chat Q&A -> Data Agent.

## Core Rules
- One phase per conversation turn; stop at a checkpoint and get explicit approval before the next.
- Bind Gold fact/dim tables only; no Bronze, Silver, staging, system or large log tables.
- Few-shot SQL is T-SQL: `SELECT TOP N`, `DATEPART`, `FORMAT(d,'yyyy-MM')`, `CONVERT`, `ISNULL` (not `LIMIT`, `DATE_FORMAT`).
- Run every few-shot query on the SQL endpoint before adding it; cover the top 10 business questions.
- Keep agent instructions focused and under about 500 words.
- Reuse idle Livy sessions (cold start 3-6+ min); name them `data-agent-{lakehouse}-{timestamp}`; never close sessions you did not open.
- Ask before creating, modifying or deleting agents and before expensive queries; never hardcode credentials or assume relationships.

## Workflow
1. Plan: discover tables, row counts, keys and relationships; compute baseline metrics; write `implementation_plan.md`.
2. Create: `DataAgentManagementClient` -> create agent -> set instructions -> add datasource tables -> add validated examples -> publish; save `agent_creation.ipynb`.
3. Validate: `DataAgentQueryClient` runs plan questions; compare with baselines; write `validation_report.md` and `agent_validation.ipynb`.
4. Write all artifacts to `run/{timestamp}_{lakehouse}/` (never overwrite) and update `completion_report.md`.

## Checklist
- [ ] Plan approved; tables and relationships verified.
- [ ] Few-shots cover aggregations, time filters, joins and edge cases.
- [ ] Accuracy meets the 80% threshold; notebooks reproduce the agent.

## Pitfalls
- Spark SQL in few-shots, binding every table, monolithic instructions, skipping validation.

## Troubleshooting
- Agent creation fails: check workspace access and SDK version.
- Table not found: re-add datasource with the correct table list.
- Wrong answers: validate few-shot SQL syntax on the endpoint.
- Permission denied: needs Contributor or higher. Retry up to 3 times (diagnose, then alternative), then escalate.

## References
- [references/agent-sdk-patterns.md](references/agent-sdk-patterns.md) - SDK calls and validation code
- [references/instruction-templates.md](references/instruction-templates.md) - instruction templates by domain
- [assets/completion-report-template.md](assets/completion-report-template.md) - cross-phase handover
- [assets/sample-few-shot-queries.sql](assets/sample-few-shot-queries.sql) - few-shot T-SQL templates
