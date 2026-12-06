---
name: "dataverse-plugins"
description: 'Build Dataverse C# plugins (IPlugin) and custom workflow activities with SdkMessageProcessingStep registration; use when low-code cannot enforce a transactional server-side rule.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "dataverse", "dotnet", "csharp"]
---

# Dataverse Plugins (Server-Side .NET)

## When to Use
- A rule must block a save, set derived values in the same transaction, or commit-or-rollback with the record.
- Adding a reusable custom workflow activity.

## Why This Is a Skill
Pins pipeline stage numbers, the IPlugin contract, the step registration layout and when low-code should win over a plugin.

## Prerequisites
- .NET SDK to build a signed assembly. Registration against an environment (`pac plugin push`, Plugin Registration Tool) is maker-run.

## Decision Guide
- Form logic: business rule. Derived value: calculated or rollup column.
- Async, non-blocking or external calls: Power Automate, see [power-automate-flow-json](../power-automate-flow-json/SKILL.md).
- Must block a save or be transactional: synchronous plugin. Background work: asynchronous step.

## Core Rules
- Stages: PreValidation `10` (before the transaction, cheap blocking checks), PreOperation `20` (in transaction, mutate inbound `Target`), PostOperation `40` (in transaction, after save, write related rows).
- Mode: Synchronous (blocks; throw to roll back) or Asynchronous (cannot block the user).
- `Execute(IServiceProvider)`: get `IPluginExecutionContext`, `IOrganizationServiceFactory` (`CreateOrganizationService(context.UserId)`) and `ITracingService` via `GetService(typeof(...))`; read `context.InputParameters["Target"]` as `Entity`.
- Classes are stateless (one instance serves many requests): no per-request instance fields.
- Throw `InvalidPluginExecutionException` for a user-facing error that rolls back a sync step.
- Guard `context.Depth` against self-triggering recursion; log via `ITracingService` (plugin trace log).
- Layout: `src/PluginAssemblies/<AssemblyName>/` (signed .dll + metadata), `src/SdkMessageProcessingSteps/<step>.xml` (message Create/Update, table, stage, mode, filtering attributes). Always set filtering attributes on Update steps.
- Custom workflow activity: `CodeActivity` with `InArgument`/`OutArgument`, same assembly, registered as a workflow activity, not a step.

## Workflow
1. Confirm business rules, calculated columns and flows cannot meet the requirement.
2. Write the class; choose message, table, stage and mode.
3. Emit the assembly folder and step XML with filtering attributes.
4. Run `dotnet build -c Release`; it must compile and be signed.
5. Document `pac plugin push` for the maker to register in a dev environment.

## Checklist
- No instance state; `Depth` guarded; tracing present.
- Update steps filtered; sync steps make no long external calls.

## Pitfalls
- Long or external HTTP calls in a sync step: blocks the user and risks the 2-minute timeout.
- Re-implementing a business rule or flow in C#: unjustified pro-code cost.

## Troubleshooting
- Recursion or depth errors: guard `context.Depth` and narrow filtering attributes.
- Timeouts: move the work to an async step or a flow.
- Unexpected data: read the plugin trace log written by `ITracingService`.
