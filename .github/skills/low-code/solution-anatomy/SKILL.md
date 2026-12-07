---
name: "solution-anatomy"
description: 'Structure unpacked Power Platform solutions (Solution.xml, publisher, prefix, RootComponents, folders); use when generating, extending or reviewing source that pac solution pack must accept.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "dataverse", "power-apps", "power-automate", "copilot-studio"]
---

# Power Platform Solution Anatomy

## When to Use
- Generating a new solution from a PRD, or adding a table, flow, app or agent to an unpacked one.
- Reviewing a solution before packing, or diffing two solutions per component.

## Why This Is a Skill
Pins the canonical source tree, Solution.xml fields, prefix and naming rules, RootComponent type codes and versioning that make `pac solution pack` and import succeed.

## Prerequisites
- `pac` CLI for local `pac solution pack`. Import is maker-run, see [pac-cli](../pac-cli/SKILL.md).

## Decision Guide
- Tables: [dataverse-schema](../dataverse-schema/SKILL.md). Flows: [power-automate-flow-json](../power-automate-flow-json/SKILL.md). Canvas: [canvas-app-yaml](../canvas-app-yaml/SKILL.md).
- Per-environment values and connections: [environment-variables](../environment-variables/SKILL.md).
- Platform fit: [low-code-vs-pro-code](../../architecture/low-code-vs-pro-code/SKILL.md).

## Core Rules
```text
<solution-root>/src/
  Other/Solution.xml         # UniqueName, Version, Publisher, Managed, RootComponents
  Other/Customizations.xml   # option sets, roles, sitemap, <connectionreferences>
  Other/Relationships.xml    # relationship index; definitions in Other/Relationships/<ReferencedEntity>.xml
  Entities/<prefix>_<entityname>/  Entity.xml FormXml/ SavedQueries/
  CanvasApps/<prefix>_<appname>_<DocumentUri>/  CanvasManifest.json Src/*.fx.yaml Assets/
  Workflows/<prefix>_<FlowName>-<GUID>.json  + .json.data.xml sidecar
  bots/<schemaname>/  bot.xml configuration.json
  botcomponents/<schemaname>.<kind>.<name>/  botcomponent.xml data
  environmentvariabledefinitions/<prefix>_<name>/  environmentvariabledefinition.xml
  Roles/ WebResources/
```
- Only `src/Other/Solution.xml` and `src/Other/Customizations.xml` are required.
- Solution.xml: `UniqueName` (lowercase, alphanumeric, underscores, tenant-unique, `<publisherprefix>_<short_solution_name>`), `LocalizedName`, `Description`, `Version` (`MAJOR.MINOR.BUILD.REVISION`), `Managed` `0`, inline `Publisher` (`UniqueName`, `LocalizedNames`, `CustomizationPrefix`, `CustomizationOptionValuePrefix`), `RootComponents` (`type` + `schemaName`, or `id="{guid}"` for GUID-keyed components such as flows), `MissingDependencies` (empty unless layered on another solution).
- One permanent prefix per publisher (`agentx` -> `agx`); every custom table, column, choice, flow, app and bot starts with `<prefix>_`. `CustomizationOptionValuePrefix` is a 5-digit integer (e.g. `10000`).
- RootComponent types: 1 table (`agx_issue`), 2 attribute (`agx_issue.agx_severity`), 9 option set (`agx_priority`), 20 security role (GUID), 29 flow (`id="{guid}"`), 60 system form (GUID), 61 web resource (`agx_/scripts/foo.js`), 80 model-driven app (AppModule), 300 canvas app (GUID), 371 connector, 380 environment variable definition (`agx_envvar`). Connection references get no RootComponent: declare them in Customizations.xml `<connectionreferences>` (`connectionreferencelogicalname`, `connectionreferencedisplayname`, `connectorid`, `iscustomizable`, `statecode` 0, `statuscode` 1). Emit only what exists.
- Names: table `agx_issue`, column `agx_severity`, choice `agx_priority`, flow `agx_NotifyOnIssueCreated`, canvas app `agx_IssueTrackerApp`, bot `agx_issue_copilot`, connection reference `agx_sharedoutlook365`.
- Generate unmanaged source only; never commit `*_managed.zip` or other zips.
- Version: new solution `1.0.0.0`; additive regeneration bumps `REVISION`; schema-breaking change bumps `BUILD` and is noted in `Description`. Bump on every regeneration.
- Companion files: `README.md` (pack + import 3-command flow), `.gitignore` (`*.zip`, `bin/`, `obj/`, `.pac/`).

## Workflow
1. Pick publisher, prefix and `UniqueName`; write Solution.xml and a Customizations.xml shell.
2. Create only the folders the requested components need; author each with its skill.
3. Add one RootComponent per component and bump `Version`.
4. Declare connection references in Customizations.xml; emit README and .gitignore.
5. Run `pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged`; failure means the tree is invalid.

## Checklist
- Every custom component prefixed; RootComponents complete with no duplicates.
- `Managed` is 0; version bumped; no zips committed.

## Pitfalls
- Hyphens or mixed case in solution names: pac sometimes silently drops them.
- Mixing managed and unmanaged components: ambiguous import order and layer conflicts.

## Troubleshooting
- Customizations cannot be exported back: schema names lack the prefix.
- Flows or canvas apps fail to bind after import: replace hardcoded URLs or GUIDs with environment variables and connection references.
- Flow cannot bind a connection on import: its `connectionReferenceLogicalName` is missing from Customizations.xml `<connectionreferences>`.
