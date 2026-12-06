---
inputs:
  decision_id:
    description: "ADR sequential ID number"
    required: true
    default: ""
  decision_title:
    description: "Short title of the architectural decision"
    required: true
    default: ""
  date:
    description: "Decision date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
  status:
    description: "Decision status"
    required: false
    default: "Accepted"
  author:
    description: "Author of this architectural decision"
    required: false
    default: "agentx"
---

# ADR: ${decision_title}

**Status**: ${status}
**Date**: ${date}
**Author**: ${author}
**PRD**: `docs/artifacts/prd/PRD-{id}.md`
**UX**: `docs/ux/UX-{id}.md`

> Diagrams: Mermaid by default; use PlantUML, draw.io, Structurizr or Graphviz only when Mermaid cannot express it, a Visio round-trip is required, or the user asks, and record why in a header comment ([diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md)). Zero code: the architecture stage gate rejects any fence that is not a diagram.

## Table of Contents

{Links to the sections below.}

## Context

{Problem and why a decision is needed now.}

- Requirements: {from PRD and UX}
- Constraints: {technical, resource, team}

## Decision

We will {specific, actionable decision}.

```mermaid
flowchart LR
    A["{Component}"] --> B["{Component}"]
```

## Options Considered

Compare every option on the same criteria: description, pros, cons, Effort (S | M | L | XL), Risk (Low | Medium | High).

### Option 1: {Name}

{Description, pros, cons, effort, risk.}

### Option 2: {Name}

{Description, pros, cons, effort, risk.}

### Option 3: {Name}

{Description, pros, cons, effort, risk.}

## Rationale

We chose **Option {n}** because {decision drivers and why each rejected option lost}. [Confidence: HIGH | MEDIUM | LOW]

## Consequences

- Positive: {benefit}
- Negative: {trade-off}
- Neutral: {change, e.g. new dependency}

## Implementation

Spec: `docs/artifacts/specs/SPEC-{id}.md`. {High-level steps and milestones.}

## AI/ML Architecture (if applicable)

Include when the issue has `needs:ai` or the PRD has AI/ML Requirements; otherwise omit.

| Model | Provider | Context window | Cost per 1M tokens | Latency | Selected |
|-------|----------|----------------|--------------------|---------|----------|
| {model} | {provider} | {window} | {cost} | {latency} | {yes/no} |

- Pattern: {single agent | multi-agent | human-in-the-loop | reflection | RAG | MCP Server | MCP App | hybrid}
- Inference pipeline: {request -> preprocess -> context/RAG -> model -> parse -> validate -> response, with decisions per stage}
- Evaluation: {metric, evaluator, threshold, how measured; include quality, latency, cost}
- AI risks: {hallucination, rate limits, cost overrun, latency, prompt injection, silent model updates; mitigation each}
- MCP (if any): {transport stdio or SSE/HTTP; one tool per action; URI resources with MIME types; structured MCP errors; input validation and SSRF prevention}
- AgentOps: {tracing, evaluation, drift monitoring, cost tracking, model version pinning}

Skills: `.github/skills/ai-systems/ai-agent-development/SKILL.md`, `.github/skills/ai-systems/mcp-server-development/SKILL.md`, `.github/skills/ai-systems/mcp-apps-development/SKILL.md`.

## References

- Internal: PRD `docs/artifacts/prd/PRD-{epic-id}.md`, UX `docs/ux/UX-{feature-id}.md`, related ADRs
- External: {cited sources with URLs}

## Review History

| Date | Reviewer | Status | Notes |
|------|----------|--------|-------|
| {date} | {name} | {status} | {comments} |

## Appendix A: MADR 4.0 Alignment and Decision Diagrams (v8.4.43+)

Optional (MADR 4.0): frontmatter `decision-makers`, `consulted`, `informed`; 3-7 weighted decision drivers (1-5) and a weighted option matrix; a Y-statement; Confirmation (mechanism, what it verifies, frequency, owner).

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (review sequence, options mindmap, status lifecycle).
