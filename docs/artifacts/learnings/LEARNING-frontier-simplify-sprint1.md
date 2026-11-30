---
description: 'Compound capture for the Frontier simplification sprint 1 (CLI split, Mission Control webview, evaluation).'
id: LEARNING-frontier-simplify-sprint1
title: Learning frontier-simplify-sprint1 - Evidence placement, webview link allowlists and delegated reviewers
confidence: 0.5
observations: 1
status: draft
category: workflow-contract
subcategory: compound-capture
phases: build,review,evaluation,capture
validation: draft
evidence: medium
mode: shared
keywords: mission-control, webview, allowlist, unc, evaluation, evidence, golden-output, cli-split, sub-agent
sources: feat/frontier-simplify-sprint1 commits 2ac92e16, a4f97cb7, 19024a64, d82f8916
---

**Date**: 2026-11-28
**Issue**: none (local mode; branch `feat/frontier-simplify-sprint1`)
**Category**: workflow-contract
**Confidence**: 0.5  (auto-promote at >= 0.8)
**Observations**: 1

## Summary

Sprint 1 did three things:
- Split `frontier-cli.ps1` (10,497 lines) into a 239-line entry point and 36 modules.
- Replaced the tree side panel with a Mission Control webview: a sidebar plus six dashboard pages.
- Added Telemetry, Visuals, Skills & packs and Workflow pages.

Two independent code reviews approved the work, at 81/100 and 88/100. The output evaluation then
went to human review at 0.645. Most of that score came from where the evidence was stored and from
one trust-boundary gap.

## Guidance

- **Save UI evidence where the evaluation reads it.** The Frontier-HVE visual-evidence hook reads
  `.harness/evidence/**/*.png`, which maps to `<ask>/loop/evidence/` while an ask is open. Keep the
  screenshots there during the build. Screenshots kept elsewhere (here, `build/f*/`) count as zero
  artifacts, and a run cannot be validated twice.
- **Refresh the request before an evaluation.** `.aria/evaluations/input/request.md` persists
  across asks, so overwrite it before `reflection.py prepare`. Otherwise the run snapshots the
  previous ask's request.
- **Check every source the webview may open.** A webview open-file allowlist must apply the same
  containment rule to every source it lists, not only the first one. Here the plan path was
  checked and graph nodes were not.
- **Refuse relative and UNC paths from data sources.** Paths taken from data such as chat
  transcripts must be local absolute paths, so that a click cannot reach `\\server\share`.
- **Prove a mechanical split with golden output.** Pin the golden-output base to the pre-split
  commit, compare output, stderr and exit codes after masking error positions, and also check that
  every function is defined once and that moved text is identical.
- **Brief delegated reviewers explicitly.** In Frontier-HVE mode, tell them the session-marker
  check is the parent's job. Some model families refuse otherwise; record which model was actually
  used.

## Evidence

- The evaluation run `.aria/evaluations/20261129T000314Z-p0/report.json`:
  - The visual-evidence hook collected 0 artifacts, and evidence scored 0.60 (bar 0.70).
  - All three council roles (Grok 4.7, Gemini 4 Argon, Claude Opus 5.5) flagged the graph-node
    and transcript link gap.
- The fix is in commit d82f8916. It was reviewed at 84/100, and the
  `build/f8/probe-openable.js` probe passes in the sprint check log.
- The F1 golden check covers 42 deterministic cases, 350 functions defined once, and identical
  moved text (`build/f1/verify-f1.ps1`).

## Use When

- Building or evaluating any Frontier-HVE ask with a UI deliverable.
- Adding a webview message that opens files, runs commands or installs packages.
- Splitting a large script behind a stable entry point.

## Avoid

- Claiming visual evidence that the evaluation hook cannot see.
- Re-running an evaluation only to raise a score.
- Treating a hand-copied probe summary as tool-produced evidence.
- Trusting paths from graph files or transcripts because the host produced the map that holds
  them.

## Promotion Path

When confidence reaches >= 0.8 with at least 3 observations, this learning is
auto-promoted to `memories/conventions.md` and may be referenced in
`.github/instructions/project-conventions.instructions.md`.

## Related

- Review(s): the ask's `sprint-build/review.md`, `sprint-build/review-f7.md` and `release/review-f8.md`
- Plan: `docs/execution/plans/EXEC-PLAN-frontier-simplify-sprint1.md`
- Other LEARNING(s): `LEARNING-review-findings-fixes.md`
