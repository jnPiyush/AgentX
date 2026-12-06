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
| 1 | | | Not Started | |

## Concrete Steps

{Exact commands, working directories or operator actions to validate progress.}

## Blockers

| Blocker | Impact | Resolution | Status |
|---------|--------|------------|--------|

## Validation and Acceptance

- [ ] {Observable outcome} - Validation command: {command}

Record at least one `Evidence: <path>`, `Validation command: <cmd>` or `[PASS]`/`[FAIL]` line here or in Artifacts and Notes; the harness compliance check requires it.

## Idempotence and Recovery

{How to retry safely and recover from a half-finished step.}

## Rollback Plan

{How to undo.}

## Artifacts and Notes

- Evidence: {transcripts, summaries or paths}

## Outcomes & Retrospective

{What was achieved, what remains, lessons learned.}

## Appendix A: Plan Diagrams (v8.4.43+)

Optional Mermaid diagrams (phase gantt, slice dependency graph, plan lifecycle) and a risk burn-down table.

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (timeline, coordination sequence).
