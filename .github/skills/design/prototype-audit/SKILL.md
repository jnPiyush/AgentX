---
name: "prototype-audit"
description: 'Audit a UX prototype or front-end build through ten passes (Pass 0-9) with a three-cycle fix loop per pass; use when a prototype is about to be reviewed or the prototype-auditor runs.'
metadata:
   author: "Frontier"
   version: "1.1.0"
   created: "2026-05-12"
   updated: "2026-08-27"
compatibility:
  agents: ["ux-designer", "reviewer", "prototype-auditor", "engineer"]
  frameworks: ["html-css", "react", "vue", "tailwind"]
  output-formats: ["markdown"]
---

<!-- Source: Pass 9 self-critique rubric adapted from alchaincyf/huashu-design
  via nexu-io/open-design (Apache-2.0). See repository NOTICE. -->

# Prototype Audit

## When to Use
- A static HTML or SPA prototype is about to be reviewed, demoed or shipped.
- The `prototype-auditor` internal sub-agent is invoked.

## Why This Is a Skill
Fixes Frontier's pass order, thresholds, DEGRADED semantics, severity convention
and report path so audits are evidence-backed and comparable.

## Prerequisites
- Prototype root (static folder or SPA `dist/`), a live URL or pinned project-local preview server over the build output, and the issue number.
- Browser, axe-core and the pinned native detector are external; unavailable checks are DEGRADED and source inspection continues.

## Decision Guide
- Source inspection checks static contracts; browsers check interaction and layout; the pinned detector checks design drift. None substitutes for another.
- Static HTML -> skip Pass 5. Single throwaway HTML with no planned iteration -> Pass 8 may be skipped.

## Core Rules
- Report passes 0-9 with actual execution evidence and source identity; missing tools never mean zero findings.
- Pass 0 uses the installed bridge and target-local native engine with verified version and SHA-256, never a downloading shim, per [Impeccable Integration](../impeccable-integration/SKILL.md). Timeouts, malformed reports and incomplete coverage cannot be waived to PASS.
- Waivers are separate review decisions via [anti-slop](../anti-slop/SKILL.md), not raw detector success.
- Severity: P0 blocks readiness; P1 needs a fix or reasoned waiver; P2 is follow-up. Pass 9 scores Philosophy, Hierarchy, Execution, Specificity, Restraint: below 3/5 is P0, 3/5 is P1, 4-5/5 passes.
- Fix prototype source, never build output; rerun only checks a fix affects.
- A delegated auditor MUST NOT start, reset, iterate or complete the parent-owned loop or change its baseline/approval history; return scoped evidence.

## Workflow
1. Define the top 3-5 user tasks; verify the target build and design artifacts.
2. Read the pass recipes, then run in order:
   - Pass 0: Design-language conformance (deterministic, before any LLM judgement)
   - Pass 1: Accessibility (WCAG 2.1 AA, axe serious/critical, keyboard, screen reader)
   - Pass 2: Performance (initial route <= 250 KB gzip, Lighthouse >= 85, CLS 0)
   - Pass 3: Content (no placeholder copy, sequential headings, unique titles)
   - Pass 4: Responsive layout (360, 640, 1024, 1440, 1920 px; no horizontal scroll)
   - Pass 5: Routes (SPAs only; catch-all 404, deep links, per-route title)
   - Pass 6: Build hygiene (build and lint exit 0, no console.log, no secrets)
   - Pass 7: Usability heuristics (Nielsen H1-H10, severity 0-4)
   - Pass 8: Visual regression (360/768/1440 baselines, maxDiffPixelRatio <= 0.01)
   - Pass 9: Anti-slop self-critique (pre-emit hard gate)
3. Repair owned source, rerun affected checks, keep unchanged results without claiming reruns, and return evidence; the reviewer owns approval.

## Output
`docs/artifacts/reviews/PROTOTYPE-AUDIT-<issue>.md`, one section per pass:

```markdown
## Pass <N>: <Name>
- Status: PASS | FIXED | BLOCKED | DEGRADED
- Cycles used: 0..3
- Findings:
  - <finding> -- <fix applied or escalation reason>
- Verification: <how it was reconfirmed>
```

## Loop contract
Per pass, at most three cycles of check -> diagnose -> fix -> verify; stop on PASS.
After three failed cycles mark BLOCKED, continue to the next pass and escalate.
A BLOCKED finding surfaces in the report and blocks review approval.

## Checklist
- [ ] Every pass PASS or FIXED; Pass 0 DEGRADED only with reason and full Frontier fallback recorded; BLOCKED findings explicitly accepted in the review document.
- [ ] No open Pass 7 severity 3 or 4 finding without a documented waiver.
- [ ] Every fix made in source with a recorded verification.
- [ ] Report committed to `docs/artifacts/reviews/` by the authorized owner.

## Pitfalls
- Cropping a desktop capture as a mobile baseline, suppressing output, or copying prefilled axe/PASS claims from templates.

## Troubleshooting
- Timeout, malformed output or unstable viewport -> DEGRADED with observed conditions.
- Reproducible defect -> BLOCKED until fixed or accepted by the reviewer; see [failure handling](references/report-template.md#failure-handling).

## References
- [Passes 0-4](references/passes-0-4.md): checks and auto-fix recipes.
- [Passes 5-9](references/passes-5-9.md): checks, recipes, severity and the Pass 9 dimensions.
- [Report template](references/report-template.md): full report, failure handling and handoff.
