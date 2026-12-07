---
name: "canvas-app-yaml"
description: 'Author Power Apps canvas app source (Src/*.fx.yaml, CanvasManifest.json); use when generating, editing or reviewing canvas screens that must round-trip through pac canvas pack.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "power-apps", "canvas-apps", "power-fx"]
---

# Power Apps Canvas App YAML

## When to Use
- Generating a canvas app (screens, forms, galleries) from a PRD-LOWCODE, or editing an unpacked app.
- Reviewing Power Fx and control trees before packing into a solution under `CanvasApps/`.

## Why This Is a Skill
Pins the unpacked folder layout, the `Control: <Name>@<version>` YAML tree, the CanvasManifest.json keys and the Solution.xml registration that models otherwise guess.

## Prerequisites
- `pac` CLI for local `pac canvas pack`. No tenant sign-in or import is needed.

## Decision Guide
- Solution tree or Solution.xml: [solution-anatomy](../solution-anatomy/SKILL.md).
- Tables the app binds to: [dataverse-schema](../dataverse-schema/SKILL.md).
- Dataverse-only CRUD or process app: [model-driven-app](../model-driven-app/SKILL.md).
- Stock controls cannot deliver the UX: [pcf-controls](../pcf-controls/SKILL.md).

## Core Rules
```text
CanvasApps/<prefix>_<appname>_<DocumentUri>/
  CanvasManifest.json      # metadata, dependencies, data sources, app-level Power Fx
  Src/App.fx.yaml          # App.OnStart, App.Formulas (named formulas)
  Src/<ScreenName>.fx.yaml # one per screen: control tree + Power Fx
  Src/Component/           # reusable canvas components
  Assets/  Connections/  DataSources/   # DataSources: one *.json per source
```
- Keep the `DocumentUri` GUID in the folder name stable across regenerations.
- Screen file: `Screens:` > `<Screen>:` > `Properties:` / `Children:`; each child is `- <Name>:` with `Control: <Name>@<version>`, optional `Variant:` (e.g. `galleryVertical`), `Properties:` and nested `Children:`. Indentation is nesting; list order is z-order.
- Every property value is Power Fx prefixed with `=` (`Text: ="Issues"`, `Items: =Filter(Issues, Status.Value = "Open")`).
- Use control versions the target environment ships (e.g. `Label@2.5.1`, `Gallery@2.15.0`); never invent one.
- CanvasManifest.json keys: `FormatVersion` ("0.24"), `Properties.Id` (GUID), `Properties.Name` (`<prefix>_<appname>`), `PublishInfo.AppName`, `AppPreviewFlagsMap.delegationforalltabularsources`, `DataSources[]` of `{Name, Type}` (`NativeCDSDataSourceInfo` for Dataverse).
- Prefer `App.Formulas` named formulas (`varTheme = RGBA(...);`) and delegable Filter/Sort on Dataverse columns over `OnStart` + `ClearCollect`, which truncates at 2000 rows.
- Add `RootComponent type="300"` (Canvas App) to Solution.xml; Dataverse data sources are dependencies, so include or reference those tables.

## Workflow
1. Edit `Src/*.fx.yaml` and `CanvasManifest.json`; never edit the `.msapp` binary.
2. Run `pac canvas pack --sources ./Src --msapp build/app.msapp`; it must succeed.
3. Register the type 300 RootComponent; `pac solution pack` embeds the `.msapp`.

## Checklist
- Every control has a real `@version`; every property value starts with `=`.
- DocumentUri GUID unchanged; type 300 RootComponent present.
- No environment-specific GUIDs in formulas (use connection references and environment variables).

## Pitfalls
- Invented control versions: pack fails or the control renders blank.
- Whole-table `ClearCollect` in `OnStart`: delegation warning and silent truncation.

## Troubleshooting
- Pack fails: check YAML indentation, missing `=` prefixes and unknown `Control@version` values.
- Rows missing past 2000: move filtering into a delegable query on Dataverse columns.
