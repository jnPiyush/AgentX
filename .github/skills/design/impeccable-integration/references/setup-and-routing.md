---
description: 'Target-only Impeccable setup, design-language routing, artifacts and recovery.'
---

# Impeccable Setup and Routing

MUST read before setup, authoring artifacts, choosing a route or recovering
failures. The root's trusted installed bridge, version/SHA-256 pin and bounded
direct native execution govern every recipe. This source checkout has no local
bridge. A package lock is not a native-engine pin.

## Install: target app only

- Install only into the target app, after explicit approval; never into the
  Frontier repository or its bundled distribution (zero-copy).
- Never run a package shim during validation: `npm exec --offline` does not stop
  the shim downloading a native engine. Verify the target-local native engine
  hash and handshake, then invoke it directly through the installed bridge.
  Bridge or pin absent -> `DEGRADED`.
- `/impeccable init` writes `PRODUCT.md`. Establish `DESIGN.md` through the
  design-language workflow, or `/impeccable document` for existing UI. If
  authoring commands are unavailable, write both from confirmed product and brand
  requirements; that is not a detector run.
- Vendoring alternative: `git submodule add` + `impeccable link` in the target
  app; never copy it into Frontier's asset tree.

## Decision Tree

```text
Design language undefined?
+-- Yes, user supplied a reference (URL, screenshot, deck)
|     -> derive a brand spec, codify into PRODUCT.md + DESIGN.md
+-- Yes, no reference
|     -> 6-axis clarification form, pick a direction, THEN codify
+-- No, DESIGN.md exists but the surface drifted
|     -> detector (font/color/radius/size drift)
+-- No, surface is wrong but you cannot name why
|     -> /impeccable critique (judgement), never the detector
+-- Detector unavailable here
      -> DEGRADED with reason; Frontier-only checks
```

MUST read [Design System Reasoning](../../design-system-reasoning/SKILL.md) for
the clarification form, posture and archetype. With drift and judgement both
open, fix drift first.

## Artifacts

| Artifact | Contains | Tracked |
|----------|----------|---------|
| `PRODUCT.md` | Audience, mode, brand voice, anti-references | yes |
| `DESIGN.md` | Visual system in Google Stitch format: palette, type ramp, radii, components | yes |
| `.impeccable/design.json` | Token sidecar the detector reads | yes |
| `.impeccable/critique/*.md` | Review reports | yes |
| `.impeccable/*.png`, `live/`, `config.local.json` | Screenshots, session state, per-dev config | no, gitignore |

`DESIGN.md` is plain Markdown, so the design language stays readable when the
detector is unavailable; only automated conformance degrades.

## Troubleshooting

Package-install recipes apply only to approved target setup. `npm ci` or a
devDependency never proves a trusted bridge/native pin. "Local binary" means the
verified native engine via the bridge, never a package shim.

| Symptom | Cause | Recovery |
|---------|-------|----------|
| `command not found` | Not installed in this project | Install as devDependency, or record `DEGRADED` |
| Hangs on first run | `npx` fetching over a blocked network | Use the local binary after `npm ci` |
| Exit `1` | Detector failed (not a finding) | `DEGRADED`, not `PASS`; capture stderr |
| New findings after an upstream bump | Unpinned version | Pin the version; review new rules deliberately |
| Design-system rules never fire | `DESIGN.md` missing or stale | `/impeccable document` to regenerate |
| Every scan `DEGRADED` | Not pinned locally | Fix the install |
| Native iOS or Android target | Detector is web-only | `/impeccable audit` |

Record actual checks, evidence and missing coverage, never assumed runs.
