---
inputs:
  feature_name:
    description: "Name of the feature being specified"
    required: true
    default: ""
  author:
    description: "Spec author (agent or person)"
    required: false
    default: "Solution Architect Agent"
  date:
    description: "Specification date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
---

# Technical Specification: ${feature_name}

**Status**: Draft | Review | Approved
**Author**: ${author}
**Date**: ${date}
**Related ADR**: `docs/artifacts/adr/ADR-{id}.md`
**Related UX**: `docs/ux/UX-{id}.md`

> **Acceptance Criteria**: defined in the PRD user stories (`docs/artifacts/prd/PRD-${epic_id}.md`, section 5); track completion against the originating Story issue.

> Diagrams: Mermaid by default; PlantUML, draw.io, Structurizr or Graphviz only when Mermaid cannot express it, a Visio round-trip is required, or the user asks, with the reason in a header comment ([diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md)). Zero code: only diagram fences (tag ASCII art as `text`); describe contracts with tables and put literal braces in inline code. The architecture stage gate rejects JSON, YAML, HTTP and other code fences.

## Table of Contents

{Links to the sections below; sections 13-15 only if applicable.}

## 1. Overview

{What will be built, 2-3 sentences.} In scope: {...}. Out of scope: {...}.

**AI-first assessment**: {why GenAI or agentic AI is or is not used}

### 1.1 Goals and Success Criteria

- {Measurable criterion}

### 1.2 Selected Tech Stack (REQUIRED before implementation)

Engineers do not start until this table is complete, matches the ADR, and names major versions, service tiers and hosted platforms, each verified against an official source with the date. Unresolved choices go to Open Questions and block implementation.

| Layer | Technology | Version / SKU | Source, verified on | Why chosen | Rejected alternatives |
|-------|------------|---------------|---------------------|------------|-----------------------|
| Frontend / UI | | | | | |
| Backend / Runtime | | | | | |
| API style | | | | | |
| Data store | | | | | |
| Hosting / Compute | | | | | |
| Authentication | | | | | |
| Observability | | | | | |
| CI/CD | | | | | |

## 2. Architecture Diagrams

Container view; label nodes with their technology.

```mermaid
flowchart LR
    User(["{User}"]) --> Client["{Client}"]
    Client --> Gateway
    subgraph System["{System boundary}"]
        Gateway["{API gateway}"] --> Service["{Service}"]
        Service --> Store[("{Data store}")]
    end
    Service --> Ext["{External API}"]
```

### 2.1 Components

| Component | Responsibility |
|-----------|----------------|
| {component} | {...} |

## 3. API Design

| Method | Endpoint | Description | Auth | Rate limit |
|--------|----------|-------------|------|------------|
| {GET} | `/api/v1/{resource}` | {...} | {Yes} | {n/min} |

Per endpoint, tables for headers, request body (Field | Type | Required | Constraints) and response. Key flow:

```mermaid
sequenceDiagram
    Client->>Gateway: GET /api/v1/resource
    Gateway->>Service: forward (authenticated)
    Service->>Store: query
    alt found
        Store-->>Service: rows
        Service-->>Client: 200 response
    else invalid or missing
        Service-->>Client: 4xx error body
    end
```

### 3.1 Error Responses

Every error body carries `error`, `message` and `requestId`.

| Status | `error` value | Additional fields |
|--------|---------------|-------------------|
| 400 | Validation | `details.field`, `details.reason` |
| 429 | RateLimit | `retryAfter` (seconds) |

## 4. Data Model Diagrams

```mermaid
erDiagram
    ENTITY_A ||--o{ ENTITY_B : has
    ENTITY_A {
        uuid id PK
        string name
    }
    ENTITY_B {
        uuid id PK
        uuid entity_a_id FK
        datetime created_at
    }
```

Indexes and constraints the diagram cannot show: {...}.

## 5. Service Layer Diagrams

Services: {service - responsibility - owning team}

```mermaid
flowchart TB
    Ctrl["{Controller / handler}"] --> ISvc[/"{IService}"/]
    Svc["{Service}"] -. implements .-> ISvc
    Svc --> IRepo[/"{IRepository}"/]
    Repo["{Repository}"] -. implements .-> IRepo
    Repo --> DB[("{Data store}")]
    Svc --> IExt[/"{IExternalClient}"/]
```

## 6. Security Diagrams

```mermaid
sequenceDiagram
    actor User
    User->>Client: sign in
    Client->>IdP: OIDC auth code + PKCE
    IdP-->>Client: tokens
    Client->>API: request + bearer token
    API->>API: validate token, check role (RBAC)
    API->>KeyVault: secret via managed identity
    API-->>Client: response or 401/403
```

Roles and permissions: {...}. Detail goes to the Security Plan.

## 7. Performance

| Metric | Target | Measurement |
|--------|--------|-------------|
| {p95 latency} | {< n ms} | {...} |
| {throughput} | {n RPS} | {...} |

Caching: {keys, TTLs, invalidation pattern}.

## 8. Testing Strategy

| Type | Coverage target | Framework | Scope |
|------|-----------------|-----------|-------|
| Unit | 80%+ | {...} | {...} |
| Integration | Key flows | {...} | {...} |
| E2E | Happy paths | {...} | {...} |
| Performance | Critical paths | {...} | {...} |

## 9. Implementation Notes

{Directory layout (table or `text` fence), development workflow, conventions.}

## 10. Rollout Plan

| Phase | Stories | Scope | Deliverable |
|-------|---------|-------|-------------|
| {1: Development} | #{story} | {...} | {...} |

### 10.1 Migration and Deployment

```mermaid
flowchart LR
    Mig["{Schema / data migration}"] --> Dev["Dev"] --> Test["Test"] --> Prod["Prod"]
    Prod -- "health check fails" --> Rb["{Rollback step}"]
```

## 11. Risks & Mitigations

| Risk | Impact | Probability | Mitigation |
|------|--------|-------------|------------|
| {risk} | {H/M/L} | {H/M/L} | {...} |

### 11.1 Open Questions

- {Question, owner; unresolved stack choices block implementation}

## 12. Monitoring & Observability

| Alert | Condition | Severity | Action |
|-------|-----------|----------|--------|
| {High error rate} | {> 5% for 5 min} | {Critical} | {Page on-call} |

Logging: structured, correlation IDs, sensitive-data masking. Dashboard metrics: {...}.
## 13. AI/ML Specification (if applicable)

Include when the issue has `needs:ai` or the ADR has an AI/ML Architecture section. Must be implementation-ready, not just a model name. Before the spec returns to `Ready`, the Data Scientist reviews this section; record the result below.

| Alignment record | Value |
|------------------|-------|
| Architect owner | {name} |
| Data Scientist reviewer | {name or thread} |
| Review status / date | {Reviewed / Blocked / Follow-up required}, {YYYY-MM-DD} |
| Unresolved implementation risks | {...} |

| Model configuration | Value |
|---------------------|-------|
| Primary model (pinned version) / fallback model | {...} |
| Provider / endpoint (env var) / authentication | {...} |
| Prompt files (under `prompts/`) and system prompt contract | {...} |
| Temperature / top-p / max tokens / timeout | {...} |
| Structured output schema | {...} |
| Retry policy / fallback trigger | {...} |

```mermaid
flowchart LR
    In(["Input"]) --> Pre["Preprocess + guardrails"] --> Ret["Retrieve top-k from {vector store}"]
    Ret --> Agent["{Model or agent loop}"]
    Agent <--> Tools["{Tools}"]
    Agent --> Post{"Schema valid?"}
    Post -- yes --> Out(["Output"])
    Post -- no --> Fb["{Retry or fallback model}"]
```

- Input / output contract: {input schema, context inputs, output schema, where validation runs, user-visible failure modes, non-retryable errors}
- Tools: {name, purpose, input schema, output schema, side effects}
- Retrieval: {knowledge source, embedding model, vector store, chunking, top-k, relevance threshold, weak-context fallback}
- Evaluation: {metric, evaluator, threshold, dataset}; regression hooks: {baseline file, schema-validity target, fallback-model expectation, guardrail test coverage}
- Operations: {guardrails, tracing of all model calls, token and cost tracking, latency and cost budgets, quality and drift monitoring, dashboard}

Skill: `.github/skills/ai-systems/ai-agent-development/SKILL.md`.
## 14. MCP Server Specification (if applicable)

Include when the PRD or ADR specifies an MCP Server. Skill: `.github/skills/ai-systems/mcp-server-development/SKILL.md`.

- Server: {name}; transport {stdio / SSE / Streamable HTTP}; language and SDK {...}; auth {none for stdio / OAuth 2.0 / API key}; target hosts {...}

| Tool (`verb_noun`) | Description | Parameters | Returns | Side effects |
|--------------------|-------------|------------|---------|--------------|
| {tool} | {...} | `{param}: {type}` | {...} | {...} |

| Resource URI | MIME type | Description | Dynamic |
|--------------|-----------|-------------|---------|
| `resource://{type}/{id}` | {...} | {...} | {Yes/No} |

- Rules: one action per tool; JSON Schema on every parameter; structured MCP errors (InvalidParams, InvalidRequest, InternalError) with no internals; idempotent where possible; path-traversal and SSRF prevention; least-privilege backend access; log every tool call.
- Prompt templates (if any): {name, arguments, output}

## 15. MCP App Specification (if applicable)

Include when the PRD or ADR specifies an MCP App (interactive UI in an AI host). Skill: `.github/skills/ai-systems/mcp-apps-development/SKILL.md`.

- App: {name}; UI framework {...}; renders in an iframe in the host; state {...}; MCP App SDK (`registerAppTool`, `postMessage`)

| App tool | Description (shown to LLM) | Parameters | Renders view | User actions | Returns to chat |
|----------|----------------------------|------------|--------------|--------------|-----------------|
| {tool} | {...} | {...} | {...} | {...} | {...} |

- Responsive: VS Code side panel ~400px, editor tab ~800px, Claude Desktop ~600px, mobile host <400px
- Accessibility: WCAG 2.1 AA, keyboard navigation inside the iframe, ARIA labels for dynamic content, host light/dark theme

## Cross-Cutting Concerns Diagram

Middleware order: {auth then validation then logging}

```mermaid
flowchart LR
    Req(["Request"]) --> Auth["AuthN / AuthZ"] --> Val["Validation"] --> Cache{"Cache hit?"}
    Cache -- yes --> Res(["Response"])
    Cache -- no --> H["{Handler}"] --> Res
    H -. error .-> Err["Error handler"] --> Res
    Auth & Val & H -.-> Obs[["Logging, tracing, metrics"]]
```

## Appendix A: C4 Model Diagrams and Data Design (v8.4.43+)

Optional: C4 context, container and component views; deployment topology per environment; ERD and entity state lifecycle; DFD with trust boundaries for the Security Plan; ADR back-link table; error taxonomy (operation, error class, HTTP status, retryable, idempotent, backoff, compensation); capacity targets.

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (critical-path sequence, branching strategy, latency budget).
