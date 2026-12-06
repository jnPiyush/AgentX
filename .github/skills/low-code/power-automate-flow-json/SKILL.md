---
name: "power-automate-flow-json"
description: 'Author Power Automate cloud flow JSON (Workflows/<prefix>_<FlowName>-<GUID>.json plus .data.xml) for unpacked solutions; use when generating or reviewing triggers, actions, connection references and runAfter error handling.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-automate", "power-platform", "dataverse"]
---

# Power Automate Cloud Flow JSON

## When to Use
- A PRD specifies automation: notify on row create, scheduled job, webhook, email or Teams message.
- Adding a flow to a solution or reviewing one before packing.

## Why This Is a Skill
Pins the file name and GUID convention, the solution flow JSON envelope, Dataverse trigger and action identifiers, connection reference wiring and runAfter error handling.

## Prerequisites
- `pac` CLI for local `pac solution pack`. Connections are bound at import, by the maker.

## Decision Guide
- Row added: `OpenApiConnectionWebhook` (`SubscribeWebhookTrigger`, scope=4). Row modified: same plus `filteringAttributes`. Row deleted: same with `message=Delete`.
- Scheduled: `Recurrence` (`frequency`, `interval`). User or test run: `Request`/`Button`. External caller: `Request`/`Http` with body `schema`.
- Never poll Dataverse with `Until`; use the webhook trigger.
- Endpoints, recipients and secrets: [environment-variables](../environment-variables/SKILL.md).

## Core Rules
- Files: `src/Workflows/<prefix>_<FlowName>-<GUID>.json` plus sidecar `<prefix>_<FlowName>-<GUID>.json.data.xml` (`<Workflow WorkflowId="{guid}" Name="...">` with `JsonFileName` `/Workflows/<file>.json`, `Type` 1, `Category` 5, `Scope` 4, `StateCode` 1, `StatusCode` 2, `PrimaryEntity` none, `LocalizedNames`); copy a real export's sidecar for the full element list. `<GUID>` is generated once and kept stable; `<FlowName>` is PascalCase verb + object (`NotifyOnIssueCreated`).
- Register `<RootComponent type="29" id="{<guid>}" behavior="0" />` in Solution.xml.
- Envelope: `{"properties": {"connectionReferences": {}, "definition": {"$schema": "https://schema.management.azure.com/providers/Microsoft.Logic/schemas/2016-06-01/workflowdefinition.json#", "contentVersion": "1.0.0.0", "parameters": {}, "triggers": {}, "actions": {}}}, "schemaVersion": "1.0.0.0"}`; `definition` is Logic Apps Workflow Definition Language.
- Never hardcode a connection: `"shared_office365": {"connection": {"connectionReferenceLogicalName": "agx_sharedoffice365"}, "api": {"name": "shared_office365"}, "runtimeSource": "embedded"}` under `connectionReferences`; declare each logical name in Customizations.xml `<connectionreferences>` with its connector id.
- Actions: `OpenApiConnection` with `GetItem` (plural `entityName`, `recordId`), `CreateRecord` (`item`), `UpdateRecord` (changed columns only); `shared_office365`/`SendEmailV2`; `shared_teams`/`PostMessageToConversation`; `Http`, `If`, `Foreach`, `Compose`, `InitializeVariable` (never inside a loop), `Scope`, `Terminate` (`Succeeded`, `Failed`, `Cancelled`).
- Expressions: `@triggerOutputs()?['body/agx_severity']`, `@outputs('Get_Issue')?['body/agx_name']`, `@utcNow()`, `@concat(...)`, `@if(equals(...), 'High', 'Normal')`; environment variable `@parameters('agx_NotificationEmail')`. No hardcoded emails, URLs or environment values.
- Every action has `runAfter` with outcomes `Succeeded`, `Failed`, `Skipped`, `TimedOut`. Try/catch: risky work in a `Scope`, plus a sibling `Scope` `Handle_Errors` with `"runAfter": {"<scope>": ["Failed", "TimedOut"]}`.

## Workflow
1. Generate the GUID once and name the file.
2. Write the trigger, actions, connection references and runAfter handlers.
3. Add environment variable definitions for endpoints and recipients, declare connection references in Customizations.xml, write the `.data.xml` sidecar, add the type 29 RootComponent.
4. Run `pac solution pack` locally.

## Checklist
- GUID unchanged and identical in file name, sidecar `WorkflowId` and RootComponent `id`.
- Every connector goes through a connection reference; a failure handler exists.

## Pitfalls
- Changing the GUID on regeneration: duplicate flow on import, original orphaned.

## Troubleshooting
- Pack succeeds but the flow fails on import: filename GUID differs from `properties.workflowId`; match them or omit `workflowId`.
- Flow broken in another environment: replace inline connections and literals with connection references and environment variables.
- Error on the second loop iteration: move `InitializeVariable` out of the loop.
