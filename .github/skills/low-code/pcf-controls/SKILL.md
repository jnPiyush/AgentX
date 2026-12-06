---
name: "pcf-controls"
description: 'Build Power Apps Component Framework (PCF) TypeScript controls with ControlManifest.Input.xml and index.ts; use when stock canvas or model-driven controls cannot deliver a required UX.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-30"
compatibility:
  surfaces: ["power-platform-builder", "low-code-builder", "agent-x", "engineer"]
  platforms: ["power-platform", "power-apps", "pcf", "typescript"]
---

# PCF Code Components

## When to Use
- A required UX (custom chart, map, rich editor, signature pad) is impossible with stock controls.
- Reusing a JS/TS library in a form or canvas app, or replacing a field or dataset grid rendering.

## Why This Is a Skill
Pins the ControlManifest.Input.xml schema, generated typings, the lifecycle contract and the pac build and packaging commands.

## Prerequisites
- Node.js/npm and `pac` CLI. `pac pcf push` deploys to an authenticated environment and is maker-run.

## Decision Guide
- Stock controls or app layout suffice: do not use PCF (it adds a build pipeline); see [low-code-vs-pro-code](../../architecture/low-code-vs-pro-code/SKILL.md).
- One column: `--template field`. Grid over records: `--template dataset` (manifest uses a `data-set` element).
- Host apps: [model-driven-app](../model-driven-app/SKILL.md), [canvas-app-yaml](../canvas-app-yaml/SKILL.md).

## Core Rules
- Scaffold: `pac pcf init --namespace Frontier --name IssueRating --template field`.
- Layout: `<ControlName>/ControlManifest.Input.xml`, `<ControlName>/index.ts`, `<ControlName>/generated/ManifestTypes.d.ts` (pac generates), plus `package.json` (pcf-scripts), `.pcfproj`, `tsconfig.json`.
- Manifest: `<manifest><control namespace constructor version display-name-key control-type="standard">`, then `<property name display-name-key of-type usage required>` and `<resources><code path="index.ts" order="1" /><css path="css/style.css" order="1" /></resources>`.
- `usage="bound"` ties to a column; `usage="input"` is config. `of-type` must be a PCF type: `SingleLine.Text`, `Whole.None`, `TwoOptions`, `OptionSet`, `DateAndTime.DateOnly`, ...
- Class implements `ComponentFramework.StandardControl<IInputs, IOutputs>` (types from `./generated/ManifestTypes`): `init(context, notifyOutputChanged, state, container)`, `updateView(context)`, `getOutputs()`, `destroy()`.
- `updateView` re-runs on any input, layout or data change: keep it idempotent and cheap; read from `context.parameters` (e.g. `context.parameters.value.raw`), never from DOM state.
- Call `notifyOutputChanged()` only when an output changed; the platform then calls `getOutputs()`.

## Workflow
1. Scaffold; edit the manifest, then `index.ts`.
2. Run `npm install` and `npm run build` (pcf-scripts, outputs bundle.js).
3. `pac solution add-reference --path <control-root>`, then `pac solution pack`; the control ships as a CustomControl component.
4. Document `pac pcf push --publisher-prefix agx` as the maker's dev inner loop.

## Checklist
- Manifest properties valid and rebuilt into `ManifestTypes`.
- `destroy()` removes listeners; outputs notified on change.

## Pitfalls
- Heavy synchronous work in `updateView`: debounce and offload.
- Bundling huge libraries: inflates form load; tree-shake and lazy-load.

## Troubleshooting
- Bound column never updates: call `notifyOutputChanged()` and return the value from `getOutputs()`.
- Type errors after manifest edits: rebuild so `generated/ManifestTypes.d.ts` regenerates.
