---
description: 'Complete route, build hygiene, heuristic, visual regression and anti-slop audit recipes.'
---

# Prototype Audit Passes 5-9

MUST read before running these passes or assigning severity. Follow the root's
evidence and three-cycle loop contract. Recipes do not grant install, commit,
secret-rotation or history-rewrite authority; escalate operations outside scope.

## Severity (all passes)

- P0: hard gate; not review-ready until resolved.
- P1: fix before review unless waived in the audit report with rationale.
- P2: logged for follow-up.

## Pass 5: Routes (SPAs only; skip for static HTML)

Checks:
- Every rendered link resolves to a known route
- Catch-all `*` route renders a real 404 page
- Unique `<title>` per route
- Deep links load directly from the static server (no 404)

Fixes: `<Route path="*" element={<NotFound />} />`; SPA rewrite `/* ->
/index.html` in `vercel.json`, `_redirects` or `staticwebapp.config.json`; a
`<Helmet>` or `<Title>` pattern for titles.

## Pass 6: Build hygiene

Checks:
- `npm run build` exits 0 with zero TypeScript errors and zero warnings
- `npm run lint` exits 0
- No `console.log` in shipped code
- No committed secrets (scan with the Frontier secret-scan tool)
- `package.json` and lockfile in sync

Fixes: never disable strict mode; guard logs with `if (import.meta.env.DEV)`;
lockfile drift -> `npm install` (commit only by the authorized owner); committed
secret -> rotate upstream first, then escalate history removal.

## Pass 7: Usability heuristics

MUST read [Usability Heuristics](../../usability-heuristics/SKILL.md).

Checks:
- Nielsen H1-H10 inspected against the top 3-5 user tasks
- Every finding scored on the 0-4 severity rubric
- No severity 3 or 4 finding open without an accepted waiver
- No vague errors, missing empty states or jargon

This pass enforces that inspection ran and was scored; fixes follow that skill.

## Pass 8: Visual regression (optional, recommended)

Skip only for a single throwaway HTML file with no planned iteration.

Checks:
- Baselines for every primary route at 360, 768 and 1440
- Playwright `toHaveScreenshot` completes with `maxDiffPixelRatio <= 0.01`
- Determinism: animations disabled, fonts settled, volatile content masked
- Baseline updates in this cycle are justified and reviewable in the PR diff

Fixes: animation flake -> `vr-mode` class + `animations: "disabled"`; font flake
-> `await page.evaluate(() => document.fonts.ready)`; live data -> mask with
`data-vr-mask`; intentional change -> `--update-snapshots`, documented in the report.

<!--
Source: 5-dimension pre-emit self-critique rubric and anti-slop pass
  adapted from alchaincyf/huashu-design via nexu-io/open-design
  (Apache-2.0). See repository NOTICE.
-->

## Pass 9: Anti-slop self-critique (pre-emit hard gate)

MUST read and run the [anti-slop](../../anti-slop/SKILL.md) self-critique. Score
each dimension 1-5: below 3 = P0 (revise and re-run), 3 = P1, 4-5 pass.

1. Philosophy: defended point of view. Generic SaaS template = 1; derived from a brand spec or visual direction = 5.
2. Hierarchy: primary action nameable within one second. Everything competing = 1; one CTA wins = 5.
3. Execution: spacing, alignment, contrast, type. Default Tailwind, no scale = 1; disciplined tokens and rhythm = 5.
4. Specificity: real or honestly placeholdered, product-specific content. Lorem ipsum + stock metrics = 1; product-true content with cited placeholders = 5.
5. Restraint: Frontier-retained tells only: emoji as iconography (T2), fabricated metrics and testimonials (T3), unearned trust badges (T8), emoji-prefixed headings (T10), plus judgement-only glassmorphism, hierarchy and composition. Tells with a deterministic rule (extreme radius, hand-drawn SVG) belong to Pass 0. Any unwaived retained violation = 1; none = 5.

Procedure:
1. Confirm Pass 0 status; run the T2, T3, T8, T10 and honest-placeholders checks. If Pass 0 was `DEGRADED`, run the full T1-T10 list.
2. Score each dimension with a one-line justification.
3. If a brand spec exists for the issue, score against its prohibited-patterns list.
4. Any dimension below 3 -> fix and re-run from step 1.
5. Record scores and justifications under "Pass 9: Anti-slop self-critique".

Maximum three revision cycles before escalating to the user.
