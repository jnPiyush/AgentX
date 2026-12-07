---
name: "model-driven-app"
description: 'Author model-driven app source (AppModule, SiteMap, FormXml, SavedQuery) in an unpacked solution; use when generating or reviewing navigation, forms and views over Dataverse tables.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "power-apps", "model-driven-apps", "dataverse"]
---

# Power Apps Model-Driven App

## When to Use
- Generating a model-driven app (records, forms, views over Dataverse) from a PRD-LOWCODE.
- Adding navigation, a main form or a public view to an app.

## Why This Is a Skill
Pins the AppModule, SiteMap, FormXml and SavedQuery shapes, their component type codes and the binding rules behind "component not in app" errors and blank cells.

## Prerequisites
- `pac` CLI for local `pac solution pack`. Tables authored first, see [dataverse-schema](../dataverse-schema/SKILL.md).

## Decision Guide
- Dataverse-only process or CRUD app with metadata-rendered UI: model-driven.
- Pixel-precise task UX or non-Dataverse connectors: [canvas-app-yaml](../canvas-app-yaml/SKILL.md).

## Core Rules
```text
src/AppModules/<prefix>_<appname>/AppModule.xml
src/SiteMaps/<sitemapname>.xml
src/Entities/<prefix>_<table>/FormXml/main/<formid>.xml
src/Entities/<prefix>_<table>/SavedQueries/<queryid>.xml
```
- AppModule.xml: `<UniqueName>`, `<Name>`, `<ClientType>4</ClientType>`, `<NavigationType>1</NavigationType>`, `<AppComponents>` with `<AppComponent type="1" schemaName="agx_issue" />` (table) and `type="62"` (sitemap). Every table, form and view shown must be an AppComponent or reachable via the sitemap.
- SiteMap: `<Area Id Title>` > `<Group Id Title>` > `<SubArea Id Entity="agx_issue" />`; `Entity=` binds the table's default view and forms; element order is nav order.
- FormXml: `form > tabs > tab > columns > column > sections > section > rows > row > cell > control`; labels use `languagecode="1033"`; `control` has `id`, `classid` (well-known control GUID per column type: text, optionset, lookup, datetime) and `datafieldname` = column logical name from Entity.xml.
- SavedQuery: `name`, `returnedtypecode`, `querytype` 0, `isdefault` 1, `layoutxml` (`grid name="resultset" object="1"` > `row name="result" id="<primary key>"` > `cell name width`) and `fetchxml`; layout cells should be a subset of fetch attributes.
- Solution.xml: `RootComponent type="80"` (AppModule), `type="62"` (SiteMap). Forms (`type="60"`) and SavedQueries (`type="26"`) travel with their table; list them only if added independently.

## Workflow
1. Confirm the tables are in the same solution.
2. Write forms and views bound to real column logical names.
3. Write the SiteMap and an AppModule listing every component.
4. Add RootComponents and run `pac solution pack` locally.

## Checklist
- Every `datafieldname` and view `cell name` matches a column logical name.
- No invented `classid`; every shown component is an AppComponent.

## Pitfalls
- Editing forms or views for tables outside the solution: dependency import failure.

## Troubleshooting
- "component not in app" at runtime: add the missing AppComponent.
- Blank cells: align `layoutxml` cells with `fetchxml` attributes and logical names.
- Control does not render: replace the `classid` with the correct well-known GUID.
