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

| Persona | Goals | Pain points | Current workaround |
|---------|-------|-------------|--------------------|
| {Primary} | {goals} | {pains} | {behavior} |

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

Backlog item quality: `.github/skills/product/prd/references/pbi-examples.md`.

| Story ID | Feature | User Story | Acceptance Criteria | Priority | Estimate |
|----------|---------|------------|---------------------|----------|----------|
| US-1.1 | {feature} | As a {role}, I want {capability}, so that {benefit} | Given {context} When {action} Then {result} | P0 | {size} |

## 6. User Flows

{Flow name: trigger, preconditions, numbered user/system steps, success state, error and edge paths.}

## 7. Dependencies & Constraints

| Dependency / Constraint | Type | Status | Owner | Impact if unavailable |
|-------------------------|------|--------|-------|-----------------------|
| {item} | Technical / Business / Resource | {status} | {owner} | {impact} |

## 8. Risks & Mitigations

| Risk | Impact | Probability | Mitigation | Owner |
|------|--------|-------------|------------|-------|
| {risk} | H/M/L | H/M/L | {mitigation} | {owner} |

## 9. Timeline & Milestones

| Phase | Dates | Goal | Stories |
|-------|-------|------|---------|
| {phase} | {dates} | {goal} | #{story} |

Launch criteria: {all P0 done, security and performance gates met, docs complete}.

## 10. Out of Scope

- {excluded item} - {reason or deferred to Epic #{id}}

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

{Optional Mermaid visuals: persona mindmap, outcome trajectory, effort allocation.}
