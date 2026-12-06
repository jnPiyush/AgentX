---
inputs:
  story_title:
    description: "Title of the story being reviewed"
    required: true
    default: ""
  engineer:
    description: "Engineer GitHub username"
    required: true
    default: ""
  reviewer:
    description: "Reviewer name (agent or person)"
    required: false
    default: "Code Reviewer Agent"
  commit_sha:
    description: "Full commit SHA being reviewed"
    required: true
    default: ""
  date:
    description: "Review date (YYYY-MM-DD)"
    required: false
    default: "${current_date}"
---

# Code Review: ${story_title}

**Engineer**: ${engineer} | **Reviewer**: ${reviewer} | **Date**: ${date}
**Commit SHA**: ${commit_sha}

**Assessment State**: NOT ASSESSED. A scaffold is not a review or approval.
Leave checks unchecked until current, scope-specific evidence supports them.
Replace NOT ASSESSED with PASS, FAIL, or N/A only after assessment; justify N/A.
Examples are illustrative, not observed findings or measurements.
Structural checks do not certify roles, skills, security, task completion, or
production readiness. Record untested scope and remaining gates explicitly.
Cosmetic lint/style findings are LOW advisories, not local approval blockers.
Record original tool results and request separate cleanup consent; do not
downgrade genuine build/type, correctness, security or accessibility defects.

Diagrams: Mermaid by default; see [diagram-as-code](../skills/diagrams/diagram-as-code/SKILL.md).

## Table of Contents

{Sections 1-17, Appendix, Appendix A-B}

## 1. Executive Summary

{1-2 sentence summary. Files: {n}, +{added}/-{removed} lines, {n} test files.}
**Verdict**: NOT ASSESSED | **Confidence**: High | Medium | Low

## 1a. Two-Pass Review Protocol

```mermaid
flowchart LR
  A["Pass A: right thing built?"] -->|any FAIL| S["Stop: changes requested, skip Pass B"]
  A -->|all PASS| B["Pass B: built well? (2-7, 9-12)"] --> F["Findings by severity"] --> D["14. Decision"]
```

| Pass A check | Status | Evidence |
|--------------|--------|----------|
| PRD acceptance criteria addressed (Section 8) | NOT ASSESSED | {link} |
| ADR decision honored (no silent deviation) | NOT ASSESSED | {ADR link} |
| Tech Spec contract honored (interfaces, schemas, errors) | NOT ASSESSED | {SPEC link} |
| UX prototype intent honored (UI-bearing change) | NOT ASSESSED | {UX link} |
| Scope matches issue; PRD non-goals respected | NOT ASSESSED | {issue link} |
| Quality loop complete (`loop status`) | NOT ASSESSED | {iterations} |
| Fresh non-test verification at the exact revision | NOT ASSESSED | {hashes + build/lint/schema evidence} |

**Pass A verdict**: NOT ASSESSED. Pass B (sections 2-7, 9-12) may still request changes on quality grounds.

## 2. Code Quality

Severity scheme: **Critical** | **High** | **Medium** | **Low**. Critical, High and Medium block approval (no HIGH or MEDIUM may stay open); Low is advisory (includes cosmetic lint/style).

```mermaid
pie title Findings by severity (replace counts)
  "Critical" : 0
  "High" : 0
  "Medium" : 0
  "Low" : 1
```

| Severity | Issue | File:Line | Recommendation |
|----------|-------|-----------|----------------|
| {Critical/High/Medium/Low} | {issue} | {path#Lnn} | {specific fix} |

Detail each Critical/High issue: location, category, problem, fix, reference (e.g. [Security Skill](../skills/architecture/security/SKILL.md)).

## 3. Architecture & Design

Blast radius (changed nodes red; dotted = covering tests):

```mermaid
flowchart LR
  C["{Changed component}"]:::changed --> D1["{Direct dependent}"]
  C --> D2["{Direct dependent}"] --> I["{Indirect consumer}"]
  T["{Test file}"] -.-> C
  classDef changed fill:#f99
```

- Patterns, SOLID, organization, file size, complexity: NOT ASSESSED; {evidence}

## 4. Testing

Do not run suites or coverage during review. Report measured results only from supplied evidence (with revision and timestamp); otherwise keep NOT MEASURED and state the post-loop test scope.

- **Suite Execution**: NOT RUN BY REVIEW; awaiting the owning agent's post-loop user decision.
- **Recommended Post-Loop Scope**: {suite/command}
- **Coverage (line/branch, files <80%)**: NOT MEASURED; {rationale}
- **Test quality (well tested / gaps / untested)**: NOT ASSESSED; {cases and risks}

## 5. Security Review

### Security Checklist
- [ ] **Secrets / SQL parameterization / input validation**: NOT ASSESSED; {scan scope and evidence}
- [ ] **Authentication / authorization**: NOT ASSESSED; {positive and negative tests}
- [ ] **Transport, CORS, headers**: NOT ASSESSED; {evidence}
- [ ] **Dependency scan**: NOT ASSESSED; {manifests, findings, errors and unscanned scope}

Vulnerabilities: NOT ASSESSED. {Per finding: severity, CWE, OWASP, location, impact, fix; or a scoped no-findings result.}

## 6. Performance Review

### Performance Checklist
- [ ] **Async I/O, N+1 queries, indexes**: NOT ASSESSED; {measurements}
- [ ] **Caching, pagination, connection pooling**: NOT ASSESSED; {evidence}

## 7. Documentation Review

### Documentation Checklist
- [ ] **API/XML docs and inline comments**: NOT ASSESSED; {reviewed scope}
- [ ] **README, API docs, migration guide**: NOT ASSESSED; {behavior comparison}

## 8. Acceptance Criteria Verification

- [ ] **AC1** (Issue #{story-id}): {criterion} - NOT ASSESSED; {command, result, revision}
- [ ] Regression / public API / backward compatibility - NOT ASSESSED; {evidence}

## 9. GenAI Review (if applicable)

Only when the change has LLM calls, agents, prompts or eval pipelines.

| Check | Status |
|-------|--------|
| Prompts externalized; injection defenses; structured output enforced | NOT ASSESSED |
| Model version pinned; fallback model; token budget | NOT ASSESSED |
| Eval dataset and thresholds; LLM judge differs from agent model | NOT ASSESSED |
| Guardrails; PII filtering; human-in-loop for high-risk actions | NOT ASSESSED |
| LLM calls traced; token cost tracked; timeout and fallback | NOT ASSESSED |

## 10. MCP Review (if applicable)

Only for MCP Servers or Apps.

| Check | Status |
|-------|--------|
| JSON Schema input validation; one action per tool; `verb_noun` names | NOT ASSESSED |
| Path traversal and SSRF prevention; destructive tools confirm | NOT ASSESSED |
| Structured MCP errors; TLS for SSE/HTTP; tool calls logged | NOT ASSESSED |
| App: host widths, WCAG 2.1 AA, theme, disconnect handling, cleanup | NOT ASSESSED |

## 11. Technical Debt

{Debt introduced (location, reason, remediation, priority) and debt addressed.}

## 12. Compliance & Standards

- [ ] Naming, style, no compiler warnings, no lint errors - NOT ASSESSED; {output}
- [ ] Skills.md production requirements (80% coverage, security, errors, docs) - NOT ASSESSED; {evidence}

## 13. Recommendations

| Bucket | Items |
|--------|-------|
| Must fix (blocking: Critical/High/Medium) | {items} |
| Nice to have (Low, advisory) | {items} |

## 14. Decision

Decision: NOT ASSESSED (one of APPROVED | CHANGES REQUESTED | REJECTED | BLOCKED)

### Approval rules

| Outcome | Required state |
|----------|----------------|
| APPROVED | 0 Critical/High/Medium open; current non-test evidence and unexecuted test scope recorded. Not test, coverage or production certification; CI/release gates stay separate. |
| CHANGES REQUESTED | >= 1 blocking issue, or Pass A FAIL |
| REJECTED | Fundamental redesign needed, or a blocker-category floor breach |
| BLOCKED | Cannot review (missing artifact, broken build, unclear scope) |

### Weighted Score (optional for non-UI reviews; MANDATORY for UI-bearing reviews)

Aid only; the verdict above is authoritative. For UI-bearing changes (docs/WORKFLOW.md, UI-Bearing Change Review Gate) the Originality row MUST be graded. Score each 0-100.

| Category | Weight | Hard Floor | Score | Weighted |
|----------|-------:|-----------:|------:|---------:|
| Correctness | 25 | 70 | | |
| Security | 20 | 80 | | |
| Testing (verification adequacy) | 15 | 70 | | |
| Architecture & Design fit | 10 | 60 | | |
| Performance | 10 | 60 | | |
| Documentation | 5 | 50 | | |
| Acceptance criteria coverage | 10 | 80 | | |
| Originality / non-generic output *(UI-bearing only; drop and renormalize otherwise)* | 5 | 50 | | |
| **Total** | 100 | -- | | |

Gates: total >= 80 and no floor breach allows APPROVED; 60-79 CHANGES REQUESTED; < 60 REJECTED. Floor breach in Architecture, Performance, Documentation or Originality: CHANGES REQUESTED. Floor breach in Correctness, Security, Testing or Acceptance criteria: REJECTED regardless of total.

**Rationale**: {cite evidence and the floors that drove the verdict; list remaining validation and deployment gates.}

## 15. Next Steps

- Engineer (changes requested): fix Critical, High and Medium, consider Low, refresh non-test verification, re-request review.
- Reviewer (approved): record evidence and remaining gates; move to Validating; merge and deploy need separate authorization; close only after delivery and compound capture.

## 16. Related Issues & PRs

- {Blocks / Related to / Depends on: #{issue-id}; PR #{number}}

## 17. Reviewer Notes

- **Tools Used**: NOT ASSESSED; {tools actually executed} | **Time Spent**: {duration}
- [ ] Report LOW lint/style findings and ask whether to fix the named scope; no approval means no cleanup

## Appendix

Files reviewed: NOT ASSESSED. {paths, revisions, scope}

### CI/CD Pipeline Results
- [ ] Build: NOT ASSESSED; {command and result}
- [ ] Unit / integration tests: NOT ASSESSED; {command, count and result}
- [ ] Security scan: NOT ASSESSED; {scope, findings, scanner errors, skipped checks}
- [ ] Linting: NOT ASSESSED; {command and result}

## Appendix A: Conventional Comments and Review Diagrams (v8.4.43+)

Comment format (conventionalcomments.org): `<label> [decorations]: <subject>`. Labels: praise, nitpick, suggestion, issue, todo, question, thought, chore, note. Decorations: (blocking), (non-blocking), (if-minor).

## Appendix B: Rich Visual Diagrams (v8.4.43+)

{Optional extra Mermaid visuals; core diagrams live in sections 1a, 2 and 3.}
