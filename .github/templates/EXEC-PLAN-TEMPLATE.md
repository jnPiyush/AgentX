---
description: 'Execution plan template for complex multi-step work.'
---

<!-- Inputs: {title}, {date}, {author}, {agent} -->

# Execution Plan: {title}

**Author**: {agent}
**Date**: {date}
**Status**: Draft | In Progress | Complete

---

## Purpose / Big Picture

{What changes for the user or repo, and how to tell it succeeded.} Living document: keep Progress, Surprises & Discoveries, Decision Log and Outcomes & Retrospective current.

## Progress

- [ ] {Milestone}

Optional timeline:

```mermaid
gantt
  title Milestones (done / active / planned)
  dateFormat YYYY-MM-DD
  section {Phase}
  {Milestone 1} :done, m1, 2026-01-05, 2d
  {Milestone 2} :active, m2, after m1, 3d
  {Milestone 3} :m3, after m2, 2d
```

## Surprises & Discoveries

- Observation: {what} - Evidence: {where}

## Decision Log

- Decision: {what} - Options: {considered} - Rationale: {why} - Date/Author: {when, who}

## Context and Orientation

{Current repo state for a new agent: key files, modules, constraints.}

## Pre-Conditions

- [ ] Issue exists and is classified; no open blockers; required skills identified

## Plan of Work

{Intended sequence of edits and decisions, concrete and repo-specific.}

## Steps

| # | Step | Owner | Status | Notes |
|---|------|-------|--------|-------|
| 1 | {step} | {owner} | Not Started | |

Dependency order:

```mermaid
flowchart LR
  S1["1 {Step}"] --> S2["2 {Step}"]
  S1 --> S3["3 {Step}"]
  S2 --> S4["4 {Step}"]
  S3 --> S4
```

## Concrete Steps

{Exact commands, working directories or operator actions to validate progress.}

## Blockers

| Blocker | Impact | Resolution | Status |
|---------|--------|------------|--------|

## Validation and Acceptance

- [ ] {Observable outcome} - Validation command: {command}

Record at least one `Evidence: <path>`, `Validation command: <cmd>` or `[PASS]`/`[FAIL]` line here or in Artifacts and Notes; the harness compliance check requires it.

## Idempotence and Recovery

Safe re-run command: {command}; partial-state cleanup: {files and state}

```mermaid
flowchart TD
  F["Step {n} fails or stops halfway"] --> Q{"Safe to re-run?"}
  Q -->|yes| R["Re-run: {command}"]
  Q -->|no| P{"Partial state left?"}
  P -->|yes| C["Clean up: {files, state}"] --> R
  P -->|no| RB["Rollback Plan"]
  R --> V{"Validation passes?"}
  V -->|yes| N["Continue to step {n+1}"]
  V -->|no| RB
```

## Rollback Plan

{Exact undo commands and the state they restore.}

## Artifacts and Notes

- Evidence: {transcripts, summaries or paths}

## Outcomes & Retrospective

{What was achieved, what remains, lessons learned.}

## Appendix A: Plan Diagrams (v8.4.43+)

Optional: plan lifecycle diagram and a risk burn-down table (gantt and dependency graph live in Progress and Steps).

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (timeline, coordination sequence).
