---
inputs:
  artifact_title:
    description: "Title of the ADR, document, or feature being reviewed"
    required: true
    default: ""
  adr_path:
    description: "Path to the ADR being reviewed (agentx mode)"
    required: false
    default: "docs/artifacts/adr/ADR-{id}.md"
  spec_path:
    description: "Path to the Tech Spec being reviewed (agentx mode)"
    required: false
    default: "docs/artifacts/specs/SPEC-{id}.md"
  prd_path:
    description: "Path to the parent PRD (for traceability; agentx mode)"
    required: false
    default: "docs/artifacts/prd/PRD-{id}.md"
  document_paths:
    description: "Comma-separated paths to human-written document(s) under review (standalone mode). Supports .md, .txt, .docx, .doc, .pptx, .ppt, .pdf, .html, images (.png/.jpg/.svg), diagrams (.drawio/.vsdx/.puml/.mmd)"
    required: false
    default: ""
  document_formats:
    description: "Detected formats per document_paths entry (e.g. 'docx,pptx,png'); used in citations and the Inputs section"
    required: false
    default: ""
  architect:
    description: "Architect responsible for the ADR/Spec"
    required: false
    default: "Frontier Architecture FDE"
  reviewer:
    description: "Reviewer name (agent or person)"
    required: false
    default: "Frontier Architecture Review FDE"
  date:
    description: "Review date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
  domain_labels:
    description: "Domain labels on the issue (e.g. needs:ai, needs:realtime)"
    required: false
    default: ""
  mode:
    description: "Review mode: 'agentx' (issue-driven, full ADR+Spec+PRD) or 'standalone' (single human-written architecture document)"
    required: false
    default: "agentx"
---

# Architecture Review: ${artifact_title}

- **Mode**: `${mode}`
- **Documents under review** (standalone mode): `${document_paths}` (formats: `${document_formats}`)
- **ADR** (agentx mode): [${adr_path}](../../${adr_path})
- **Tech Spec** (agentx mode): [${spec_path}](../../${spec_path})
- **PRD** (agentx mode): [${prd_path}](../../${prd_path})
- **Architect**: ${architect}
- **Reviewer**: ${reviewer}
- **Date**: ${date}
- **Domain labels**: ${domain_labels}
- **Decision**: APPROVED | CHANGES REQUESTED | BLOCKED

## Summary

- **Pre-review gates**: PASS | FAIL (`<which gate>`)
- **Frameworks cited**: `<Azure WAF | AWS WAF | ATAM | STRIDE | ISO/IEC 25010 | NIST CSF | OWASP | C4 | TOGAF | arc42>`

```mermaid
pie title Findings by severity (replace with counts)
    "Critical" : 1
    "High" : 1
    "Medium" : 1
    "Low" : 1
```

## Pre-Review Gates

Fill exactly one table: Frontier workflow (agentx mode) or standalone (human-written doc, ADR, spec or RFC). Any FAIL: return `BLOCKED` and skip the dimensions.

| # | Frontier workflow gate | Status |
|---|------------------------|--------|
| 1 | ADR present at `${adr_path}` | PASS / FAIL |
| 2 | Tech Spec present at `${spec_path}` | PASS / FAIL |
| 3 | PRD present at `${prd_path}` | PASS / FAIL / N/A |
| 4 | ADR has 3+ options with explicit comparison | PASS / FAIL |
| 5 | ADR records Decision and Consequences | PASS / FAIL |
| 6 | Spec contains diagrams | PASS / FAIL |
| 7 | Spec contains zero code examples | PASS / FAIL |
| 8 | Data Scientist alignment present (`needs:ai` only) | PASS / FAIL / N/A |
| 9 | Platform approach stated with rationale (required for `needs:ai`) | PASS / FAIL / N/A |

| # | Standalone gate | Status |
|---|-----------------|--------|
| S1 | Document present at the provided path | PASS / FAIL |
| S2 | States a decision or recommended approach | PASS / FAIL |
| S3 | Records rationale | PASS / FAIL |
| S4 | Considers an alternative, or states why none was viable | PASS / FAIL |
| S5 | States NFRs or quality attributes | PASS / FAIL |
| S6 | Has a diagram or a clear component model in prose | PASS / FAIL |

## Dimension Coverage Matrix

Status per dimension: `OK`, `Issues` or `N/A` (with a one-sentence reason).

| # | Dimension | Status | Findings | Frameworks |
|---|-----------|--------|----------|------------|
| 1 | Business and Requirements Alignment | | | ATAM, ISO/IEC 25010 |
| 2 | Scalability and Performance | | | WAF Performance |
| 3 | Reliability and Resilience | | | WAF Reliability |
| 4 | Security | | | STRIDE, OWASP ASVS, NIST CSF |
| 5 | Data Architecture | | | ISO/IEC 25010 |
| 6 | Integration and APIs | | | C4, arc42 |
| 7 | Observability | | | RED, USE, OpenTelemetry |
| 8 | Deployment and Operations | | | WAF Operational Excellence |
| 9 | Cost and Efficiency | | | WAF Cost Optimization |
| 10 | Maintainability and Evolution | | | ISO/IEC 25010 |
| 11 | Compliance and Governance | | | TOGAF, NIST CSF |
| 12 | Risks and Trade-offs | | | ATAM |

## Platform Approach (Pro-Code vs Low-Code vs Hybrid)

Required for AI-bearing solutions (`needs:ai`); `N/A` only when trivial. Rubric: [low-code-vs-pro-code](../skills/architecture/low-code-vs-pro-code/SKILL.md).

| Field | Value |
|-------|-------|
| Selected approach | Pro-Code / Low-Code / Hybrid |
| Platforms / SDKs named | `<...>` |
| Alternative on the opposite side considered | `<...>` |

| Rubric score summary and anti-patterns checked | `<...>` |
| Decision risk | Low / Medium / High: `<reason>` |

Hybrid only: draw the boundary and its contract.

```mermaid
flowchart LR
    subgraph Low["Low-code"]
        LC["{Low-code part}"]
    end
    subgraph Pro["Pro-code"]
        PC["{Pro-code part}"]
    end
    LC -- "{contract: API, connector or event}" --> PC
```

Record findings from this section under Dimension 10 or 12.

## Findings

Order Critical -> High -> Medium -> Low. Each finding cites the ADR/Spec section and line range and gives evidence of harm; no speculative warnings.

### `<SEVERITY>`: `<title>`

- **Dimension**: `<1..12>`
- **Artifact**: `<ADR | Spec>` section "`<heading>`" (lines `<a>`-`<b>`)
- **Framework**: `<...>`
- **Evidence of harm**: `<failure scenario, regulatory citation or measured NFR shortfall>`
- **Recommendation**: `<what to change in the ADR/Spec, not code>`

## Severity Rubric

| Severity | Criteria | Blocks approval |
|----------|----------|-----------------|
| Critical | Data loss, breach, regulatory violation, outage, or gate failure | Yes |
| High | Unmet NFR, unmitigated SPOF, missing compliance control, broken contract | Yes |
| Medium | Quality, operability or cost risk; incomplete trade-off analysis | Only if several cluster on one dimension |
| Low | Documentation gap, minor convention deviation, unstated assumption | No |

## STRIDE Threat Model Coverage (Dimension 4)

Draw the trust boundaries the ADR/Spec describe, then mark each `Addressed`, `Gap` or `N/A`; every `Gap` becomes a finding.

```mermaid
flowchart LR
    Actor(["{Actor}"]) -- "{flow}" --> Entry
    subgraph TB1["Trust boundary: {name}"]
        Entry["{Entry point}"] --> Svc["{Service}"]
    end
    subgraph TB2["Trust boundary: {name}"]
        Store[("{Store}")]
    end
    Svc -- "{data flow}" --> Store
```

| Trust boundary | S | T | R | I | D | E |
|----------------|---|---|---|---|---|---|
| `<boundary>` | | | | | | |

## NFR Traceability (Dimensions 1, 2, 3)

Every `Unmapped` NFR becomes a finding.

| PRD NFR (latency, availability, throughput, RTO, RPO, security) | Target | Spec section | Mapped / Partial / Unmapped |
|------------------------------------------------------------------|--------|--------------|-----------------------------|
| `<nfr>` | | | |

## Trade-offs and Sensitivity Points (Dimension 12)

| Trade-off | Chosen | Rejected | Sensitivity point | Risk if wrong |
|-----------|--------|----------|-------------------|---------------|
| `<e.g. consistency vs availability>` | | | | |

```mermaid
quadrantChart
    title Trade-off risk profile
    x-axis Low sensitivity --> High sensitivity
    y-axis Low cost if wrong --> High cost if wrong
    quadrant-1 Must resolve
    quadrant-2 Monitor
    quadrant-3 Accept
    quadrant-4 Validate early
    Trade-off 1: [0.7, 0.8]
    Trade-off 2: [0.3, 0.4]
```

## Open Questions for Architect

- `<question>`

## Decision Rationale

```mermaid
flowchart LR
    G{"All gates PASS?"} -- no --> B["BLOCKED"]
    G -- yes --> F{"Open Critical or High?"}
    F -- yes --> C["CHANGES REQUESTED"]
    F -- no --> M{"Medium cluster on one dimension?"}
    M -- yes --> C
    M -- no --> A["APPROVED"]
```

`<2-4 sentences: why this verdict, citing the highest-severity findings>`

## Self-Review Checklist (Reviewer)

- [ ] Gates evaluated first; `BLOCKED` if any failed
- [ ] All 12 dimensions have a status
- [ ] Every finding cites section, line range and evidence of harm; none outside ADR/Spec scope; no new options proposed
- [ ] STRIDE gaps and unmapped NFRs converted into findings
- [ ] Severities match the rubric; decision consistent with findings
- [ ] Report saved to `docs/artifacts/reviews/ARCH-REVIEW-{id}.md`

## Appendix A: ATAM, WAF, Fitness Functions, and Sustainability (v8.4.43+)

Optional ATAM utility tree; leaves are `<scenario> (importance, difficulty)`, L/M/H.

```mermaid
flowchart LR
    U["Utility"] --> P["Performance"] --> P1["{scenario} (H, M)"]
    U --> R["Reliability"] --> R1["{scenario} (H, H)"]
    U --> S["Security"] --> S1["{scenario} (M, L)"]
```

Also optional: WAF pillar scores (current, target, gap, top action), attack tree, fitness functions (type, threshold, tool), sustainability levers.

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (quality-attribute mindmap, pillar scores, review sequence).
