---
name: "pac-cli"
description: 'Exact Power Platform CLI (pac) commands to validate and pack a generated solution and document its import; use when packing source locally or diagnosing pack and import failures.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "engineer", "devops"]
  platforms: ["power-platform", "dataverse"]
---

# Power Platform CLI (pac)

## When to Use
- After emitting an unpacked solution: prove `pac solution pack` succeeds.
- Writing the import block in the generated README, or diagnosing pack and import failures.

## Why This Is a Skill
Fixes exact flags, which commands the agent may run versus maker-only tenant commands, and known failure causes.

## Prerequisites
- pac 1.30.x or later: `dotnet tool install --global Microsoft.PowerApps.CLI.Tool` (or MSI from `aka.ms/PowerPlatformCLI`); check with `pac --version`.

## Decision Guide
- Agent may run (local; writes only to `./src` or `build/`): `pac solution init --publisher-name agentx --publisher-prefix agx`, `pac solution unpack --zipfile <file>.zip --folder ./src --packagetype Unmanaged`, `pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged`, `pac solution check --path build/solution.zip`.
- Maker only (tenant): `pac auth create --environment https://<env>.crm.dynamics.com --name agx-dev`, `pac auth select --name agx-dev`, `pac auth list`, `pac solution import --path build/solution.zip --async --publish-changes --activate-plugins`, `pac solution export --name <UniqueName> --path build/exported.zip --managed false`, `pac solution publish`, `pac org who`, `pac solution list`, `pac solution online-version --solution-name <UniqueName>`, `pac data export --schemafile schema.xml`.
- Destructive, never from the agent: `pac solution delete --solution-name <UniqueName>`.

## Core Rules
- The builder agent MUST NOT call `pac auth` (no access to user credentials); it only documents the command.
- Builder-loop validation: `pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged --allowDelete true`; exit 0 means the tree is structurally valid.
- Authored source is `--packagetype Unmanaged`; the packed zip is a build artifact, never committed.
- Never hardcode an environment URL in repo scripts; take it as a parameter.
- Every generated README ends with exactly this block; after import the maker binds each connection reference declared in Customizations.xml:
```text
pac auth create --environment https://<your-env>.crm.dynamics.com --name <env-name>
pac solution pack --zipfile build/solution.zip --folder ./src --packagetype Unmanaged
pac solution import --path build/solution.zip --async --publish-changes --activate-plugins
```

## Workflow
1. Run the validation pack command after every source change.
2. On non-zero exit, read stderr, fix the named component (usually malformed XML) and repeat.
3. Run `pac solution check --path build/solution.zip` before review.
4. Write the 3-command import block into the README.

## Checklist
- Pack exits 0 and `pac solution check` ran before review.
- README has the exact block; the agent ran no auth, import, export, publish or delete.

## Pitfalls
- `--packagetype Managed` for source authored from scratch: loses round-trip.

## Troubleshooting
- `Solution.xml not found`: point `--folder` at the folder containing `Other/Solution.xml`.
- `Invalid customization prefix`: component schema name does not match the publisher prefix.
- `Duplicate root component`: dedupe `RootComponents`.
- `Could not load file or assembly Microsoft.Crm...`: `dotnet tool update -g Microsoft.PowerApps.CLI.Tool`.
- `Authentication expired`: maker reruns `pac auth create`.
- `Solution depends on missing components`: install the parent solution (`MissingDependencies`) first.
- `Connection reference not bound`: maker binds it in the maker portal.
- Pack succeeds but flow fails on import: filename GUID differs from `properties.workflowId`; match them or omit `workflowId`.
