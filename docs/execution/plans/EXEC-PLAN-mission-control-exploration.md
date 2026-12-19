# Execution Plan: Mission Control exploration

**Author**: GitHub Copilot
**Date**: 2026-12-19
**Status**: Complete

## Purpose / Big Picture

Show what needs attention, what a request produced and how workspace code connects.

## Progress

- [x] Trace local requests, replies, skills, agents and tool results.
- [x] Make graph exploration and issue triage easier to follow.
- [x] Verify the compiled webview in VS Code and complete independent review.

## Surprises & Discoveries

- Local transcripts pair tool calls by ID but omit tool output. An absent result is unknown.

## Decision Log

- 2026-12-19: Preserve VS Code theme tokens and the existing lazy page IDs. Use compact lists, explicit state labels and progressive disclosure instead of adding more tabs. Keep raw tool arguments out of the trace.

## Context and Orientation

The host reads workspace state in vscode-extension/src/views. The CSP-protected UI lives under vscode-extension/media/mission-control.

## Pre-Conditions

- [x] User request, existing repair baseline and active quality loop identified.

## Plan of Work

Extend the existing transcript reader and renderers. Verify both populated and unavailable states without changing provider records or installing extensions.

## Steps

| # | Step | Owner | Status | Notes |
|---|------|-------|--------|-------|
| 1 | Request trace | Copilot | Complete | Local transcript only |
| 2 | Code graph and issues | Copilot | Complete | Interactive keyboard-accessible controls |
| 3 | Overview and verification | Copilot | Complete | Browser checks complete; independent approval after two fixes |

## Concrete Steps

Compile TypeScript, parse webview scripts, run extension lint, inspect the isolated development host, and validate review hashes.

## Blockers

No known blockers. Suite execution requires separate post-loop confirmation.

## Validation and Acceptance

- Validation command: `npm --prefix vscode-extension run lint`
- Check graph focus, per-request replies and call outcomes, filter counts, details, and meaningful empty states in the webview.

## Idempotence and Recovery

Reopen the isolated host and refresh for a new read. No data migration is required.

## Rollback Plan

Reverse only this enhancement diff relative to the existing repair. Keep workspace and transcript data intact.

## Artifacts and Notes

- Evidence: `.frontier/state/loop-evidence/`

## Outcomes & Retrospective

The VS Code development host showed 25 open issues out of 200. The graph search reached MissionControlProvider and displayed 55 edges. A synthetic request with four calls showed one failed call after filtering. Desktop and 360-pixel checks found no horizontal overflow or axe WCAG A/AA violations after fixing slider focus and selected-request contrast.

Review follow-up: checklist matching stays on one line and keyboard focus returns to the node detail or search field after graph navigation. Automated suites are separate from these browser observations.