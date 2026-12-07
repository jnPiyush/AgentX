---
name: "impeccable-integration"
description: 'Drive the Impeccable design language (PRODUCT.md, DESIGN.md and a pinned detector gated as PASS, BLOCKED or DEGRADED); use when defining or checking the design language of a target app.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-08-26"
  updated: "2026-08-26"
compatibility:
  agents: ["ux-designer", "engineer", "reviewer", "prototype-auditor"]
  frameworks: ["html-css", "tailwind", "react", "vue", "svelte", "astro"]
  output-formats: ["markdown", "json"]
---

<!-- Source: Impeccable by Paul Bakaus, https://github.com/pbakaus/impeccable
  (Apache-2.0). Frontier orchestrates the upstream tool; it does not vendor or
  fork it. See repository NOTICE. -->

# Impeccable Integration

## When to Use
- Establishing a target app design language (first UX phase) or running prototype-audit Pass 0.
- Choosing an Impeccable intervention or assigning check ownership.

## Why This Is a Skill
Frontier contract: target-only install, SHA-256 engine pin, three-state gate, and
the Impeccable/Frontier split of checks and waivers.

## Prerequisites
- Node 22.18 or newer where the detector runs; a target app repository with write access to `PRODUCT.md` and `DESIGN.md`.
- A trusted installed Frontier design-language bridge supporting native engine contract `0.1.3`, plus a target-relative native engine pinned by version and SHA-256 in `.impeccable/agentx.json`. This source checkout has no local bridge; a package lock does not pin a downloading shim's native engine.
- Missing prerequisites -> DEGRADED; continue Frontier-only checks and design work.

## Decision Guide
- No design language: reference supplied -> derive a brand spec, then codify; none -> run the six-axis clarification in [design-system-reasoning](../design-system-reasoning/SKILL.md) first.
- `DESIGN.md` exists and the surface drifted -> detector. Wrong but unnamed -> `/impeccable critique`; never route judgement to the detector. Fix drift first.
- Native iOS or Android -> `/impeccable audit` (detector is web-only). Detector unavailable -> DEGRADED.

## Core Rules
1. `PRODUCT.md` and `DESIGN.md` MUST exist and be cited by the UX Spec before wireframes, prototypes or HTML; chat-only direction is insufficient.
2. Install only in the target app with explicit approval, never into Frontier or its bundle. No unpinned `npx` or package shim: `npm exec --offline` still allows native downloads.
3. Verify the native SHA-256 and handshake, run it directly and bounded through the installed bridge, and keep incomplete-coverage diagnostics.
4. Detector Pass 0 precedes LLM judgement; it cannot judge communication quality.
5. Impeccable owns visual tells and `DESIGN.md` conformance (59 rules). Frontier owns fabrication, emoji, WCAG beyond contrast and heading order, Nielsen scoring, visual-regression baselines and waivers; evidence them via [prototype audit](../prototype-audit/SKILL.md).
6. Waivers follow the [anti-slop](../anti-slop/SKILL.md) protocol in the audit report, never in regenerable `DESIGN.md`. Upstream ignores only mirror an existing Frontier waiver, cited in `--reason`.
7. Delegates MUST NOT start, reset, iterate or complete the parent-owned loop or change its baseline/approval history; return scoped evidence.

## Workflow
1. Verify prerequisites. `init` writes `PRODUCT.md`; establish `DESIGN.md` via the workflow, `document`, or confirmed requirements. Authoring is not detector execution.
2. Cite both artifacts in the UX Spec; build against `DESIGN.md`.
3. Run `frontier design-language check -Path <target> -Json` only when the active installed runtime exposes it. Exit `0` no findings, `2` findings, `1` command failed.
4. Apply the three-state gate: `PASS` = complete, valid, no primary findings (advisories kept; deterministic gate only); `BLOCKED` = primary findings, fix or send to waiver review; `DEGRADED` = could not run, Frontier-only fallback recorded. Missing prerequisites, timeouts, invalid output and incomplete coverage cannot be waived to PASS.
5. Fix or waive, rerun affected checks, preserve raw status, continue to Pass 1. Record actual execution, never prefilled success:

```
Design language check: DEGRADED (Frontier-only)
Reason: <no network | binary unresolved | node <22.18 | other>
Required fallback: T1-T10 + Honest Placeholders + axe + Pass 9 critique
Actually ran: <checks with evidence links, or none>
Not run: <missing checks and reasons, including native detector coverage>
```

## Checklist
- [ ] Current `PRODUCT.md` and `DESIGN.md` cited by the UX Spec
- [ ] Detector run, or reasoned DEGRADED with actual fallback evidence
- [ ] Findings fixed or Frontier-waived; every upstream ignore matches a waiver
- [ ] Frontier-owned checks separately evidenced

## Pitfalls
- Silent fallback without DEGRADED; accumulating ignores (an always-waived rule is a `DESIGN.md` bug); treating the detector as an accessibility audit; re-listing detector rules in Frontier prose.

## Troubleshooting
- Exit 1, hang or invalid output -> capture stderr, record DEGRADED; DEGRADED on most runs means the pin or setup is broken.
- Design-system rules never fire -> `DESIGN.md` missing or stale; regenerate with `/impeccable document`.
- Other symptoms -> recovery table in the setup reference.

## References
- [Setup and routing](references/setup-and-routing.md): read before setup, artifact authoring, routing or recovery.
- [Responsibility and commands](references/responsibility-and-commands.md): read before assigning checks, choosing among the 23 commands or mirroring waivers.
