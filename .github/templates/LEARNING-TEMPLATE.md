---
description: 'Template for compound-capture LEARNING artifacts with confidence scoring.'
id: LEARNING-{id}
title: Learning {id} - {Title}
confidence: 0.3
observations: 1
status: draft
category: workflow-contract
subcategory: compound-capture
phases: planning,review,capture
validation: draft
evidence: medium
mode: shared
keywords:
sources:
---

<!-- Inputs: {id}, {issue}, {date}, {category} -->
<!--
confidence: 0.0-1.0 (0.0 hypothesis, 0.5 observed once, 0.8 auto-promote, 1.0 convention).
observations: count of independent re-confirmations.
status: draft | curated | promoted | archived
validation: draft | reviewed | approved | superseded | archived (record real review evidence).
phases, keywords, sources: comma-separated, used by ranked retrieval.
-->

**Date**: {date}
**Issue**: #{issue}
**Category**: {category}

## Summary

{Situation and the problem being solved.}

```mermaid
flowchart LR
  S["Symptom: {what was seen}"] --> R["Root cause: {why}"] --> F["Fix: {change}"] --> G["Guard: {test, gate or rule}"]
  G -.->|prevents| S
```

## Guidance

- {Reusable rule or pattern another agent can apply.}

## Evidence

- {Source (issue, commit, review finding) and how it was validated.}

## Use When

- {When this applies and the failure it prevents.}

## Avoid

- {Unsupported inference or practice this learning rules out.}

## Promotion Path

Auto-promoted to `memories/conventions.md` at confidence >= 0.8 with at least 3 observations.

## Related

- ADR(s):
- Review(s):
- Other LEARNING(s):
