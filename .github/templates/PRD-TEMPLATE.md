---
inputs:
  epic_title:
    description: "Title of the Epic"
    required: true
    default: ""
  priority:
    description: "Priority level"
    required: false
    default: "p2"
  author:
    description: "Document author (agent or person name)"
    required: false
    default: "Product Manager Agent"
  date:
    description: "Creation date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
---

# PRD: ${epic_title}

**Status**: Draft | Review | Approved
**Author**: ${author} | **Date**: ${date} | **Priority**: ${priority}
**Stakeholders**: {Names/Roles}

Diagrams: Mermaid by default; another format only when Mermaid cannot express it (record why). See [diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md).

## Table of Contents

{Sections 1-12, Review & Approval, Appendix A-B}

## 1. Problem Statement

{Problem, why it matters, cost of inaction. 2-3 sentences.}

## 2. Target Users

Personas: {persona - goal - top pain point}

```mermaid
mindmap
  root(("{Product}"))
    P1["{Primary persona}"]
      P1G["Goal: {goal}"]
      P1P["Pain: {pain}"]
      P1W["Today: {workaround}"]
    P2["{Secondary persona}"]
      P2G["Goal: {goal}"]
      P2P["Pain: {pain}"]
```

## 3. Goals & Success Metrics

| Metric | Current | Target | Timeline |
|--------|---------|--------|----------|
| {KPI} | {baseline} | {goal} | {when} |

## 4. Requirements

Every requirement must be testable: no "fast", "easy", "secure" without a number, standard, rubric or eval-dataset path. See `.github/skills/product/prd/references/requirements-quality.md` and `.github/skills/product/prd/references/worked-example.md`.

### 4.1 Functional Requirements

| ID | Priority (P0/P1/P2/Won't) | Requirement | Acceptance Criteria |
|----|---------------------------|-------------|---------------------|
| FR-1 | P0 | {requirement} | Given {context} When {action} Then {observable result} |

### 4.2 AI/ML Requirements (GenAI Requirements)

Include when the request involves AI, ML, LLM, agents or intelligent automation; otherwise mark Classification rule-based and skip the rest. If the user asked for AI, do not classify as rule-based or add constraints that contradict AI intent without explicit user confirmation.

| Item | Specification |
|------|---------------|
| Classification | AI/ML powered / Rule-based / Hybrid |
| Model type and provider | {LLM / vision / embedding; Foundry / OpenAI / other} |
| Latency, quality threshold, cost budget | {e.g. <2s; accuracy X%; $/1M tokens} |
| Primary AI job and response contract | {task; text / JSON / citations} |
| Grounding sources and data sensitivity | {KBs, APIs; PII / confidential / public} |
| Inference pattern | {direct API / RAG / agent with tools / multi-agent / MCP Server / MCP App} |
| Tool and action boundaries | {what the AI may and MUST NOT do autonomously} |
| Fallback and human review trigger | {low confidence, model unavailable} |
| MCP (if any) | {transport, host, tools, resources, auth} |
| Responsible AI | {guardrails, transparency, privacy, oversight, audit} |
| Evaluation dataset | {path, N cases: happy, edge, refusal, fallback} |

Guidance: `.github/skills/ai-systems/ai-agent-development/SKILL.md`, `.github/skills/ai-systems/mcp-server-development/SKILL.md`, `.github/skills/ai-systems/mcp-apps-development/SKILL.md`.

### 4.3 Non-Functional Requirements

| Category | Requirement |
|----------|-------------|
| Performance / Scalability | {e.g. p95 < 2s at 1000 rps} |
| Security / Compliance | {authn, authz, encryption, GDPR/HIPAA/SOC 2} |
| Usability | WCAG 2.1 AA; {browsers, mobile, locales} |
| Reliability | {uptime, retry, monitoring} |

## 5. User Stories & Features

Backlog item quality: `.github/skills/product/prd/references/pbi-examples.md`. Plot each feature by value and effort (0-1); rename points to feature IDs.

```mermaid
quadrantChart
    title Value vs effort
    x-axis Low effort --> High effort
    y-axis Low value --> High value
    quadrant-1 Plan carefully
    quadrant-2 Do first
    quadrant-3 Fill in
    quadrant-4 Avoid
    F-1: [0.3, 0.8]
    F-2: [0.7, 0.6]
    F-3: [0.4, 0.2]
```

| Story ID | Feature | User Story | Acceptance Criteria | Priority | Estimate |
|----------|---------|------------|---------------------|----------|----------|
| US-1.1 | {feature} | As a {role}, I want {capability}, so that {benefit} | Given {context} When {action} Then {result} | P0 | {size} |

## 6. User Flows

Primary flow: {persona} completes {goal}; error paths: {cases}

Journey per primary persona (score 1-5 = satisfaction), then one flowchart per key flow with error paths.

```mermaid
journey
    title {Persona}: {job to be done}
    section {Trigger}
      {step}: 2: {Persona}
    section {Core task}
      {step}: 3: {Persona}, System
    section {Outcome}
      {step}: 5: {Persona}
```

```mermaid
flowchart TD
    T["Trigger: {event}"] --> P{"Precondition met?"}
    P -->|no| X["Edge: {handling}"]
    P -->|yes| S1["{user step}"] --> S2["System: {response}"]
    S2 -->|ok| OK["Success: {state}"]
    S2 -->|error| ER["Error: {message}"] --> S1
```

## 7. Dependencies & Constraints

Dependencies: {systems teams approvals}; constraints: {budget compliance platform}

Label edges with type (technical / business / resource), status and owner; note impact if unavailable.

```mermaid
flowchart LR
    U["{Persona}"] --> P["${epic_title}"]
    P -->|"technical, {status}, {owner}"| D1["{API / service}"]
    P -->|"business, {status}, {owner}"| D2["{team / contract}"]
    C["Constraint: {budget / regulation}"] -.-> P
```

## 8. Risks & Mitigations

| Risk | Impact | Probability | Mitigation | Owner |
|------|--------|-------------|------------|-------|
| {risk} | H/M/L | H/M/L | {mitigation} | {owner} |

## 9. Timeline & Milestones

Replace sample dates; one bar per phase, milestones for launch gates.

```mermaid
gantt
    title ${epic_title}
    dateFormat YYYY-MM-DD
    section Phase 1
    {goal} US-1.1 US-1.2 :p1, 2026-01-05, 14d
    section Phase 2
    {goal} US-2.1 :p2, after p1, 14d
    Launch :milestone, m1, after p2, 0d
```

Launch criteria: {all P0 done, security and performance gates met, docs complete}.

## 10. Out of Scope

Excluded: {item - reason}

```mermaid
mindmap
  root(("Scope"))
    In["In scope"]
      I1["{capability}"]
    Out["Out of scope"]
      O1["{item}: {reason}"]
      O2["{item}: deferred to Epic #{id}"]
```

## 11. Open Questions

| Question | Owner | Status | Resolution |
|----------|-------|--------|------------|
| {question} | {owner} | Open | TBD |

## 12. Appendix

### Research Summary

{Findings with source URLs (aim for 3+).}

Related: `docs/artifacts/specs/SPEC-{feature-id}.md`, `docs/ux/UX-{feature-id}.md`, `docs/artifacts/adr/ADR-{epic-id}.md`. Glossary: {term: definition}.

## Review & Approval

| Stakeholder | Role | Status | Date |
|-------------|------|--------|------|
| {name} | {role} | {status} | {date} |

## Appendix A: Industry Best-Practice Diagrams (v8.4.43+)

Optional: JTBD statement (When {situation}, I want to {motivation}, so I can {outcome}), North Star driver tree, opportunity-solution tree, journey map, hypotheses with falsifiers, instrumentation plan.

```mermaid
flowchart TD
    NS["North Star: {metric + target}"] --> D1["Driver: {leading indicator}"]
    D1 --> I1["Input: {controllable metric}"]
```

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional Mermaid visuals: outcome trajectory, effort allocation.}
