<!-- Inputs: {slice_name}, {author}, {date} -->

# Work Contract: ${slice_name}

**Checkpoint**: Work
**Status**: Proposed | Active | Blocked | Complete | Superseded
**Author**: ${author}
**Date**: ${date}

---

## Purpose

{Why this slice exists and the bounded value it delivers.}

## Scope

- {Surface, file family or workflow area this slice may change}

## Not In Scope

- {Explicit exclusion or deferred work}

## Acceptance Criteria

- [ ] {Criterion}

## Verification Method

- {Tests, checks or review that prove the slice is correct}

## Runtime Evidence Expectations

- {What must be observed on the real surface and the evidence artifact to produce}

## Risks

- {Main implementation, validation or rollout risk}

## Recovery Path

- {How to revert, retry, narrow scope or resume after interruption}

## Dependencies

Depends on: {contracts services or teams}

```mermaid
flowchart LR
    Plan["{Execution plan / spec / issue}"] --> Slice["This slice"]
    Up["{Upstream contract}"] --> Slice
    Slice --> Next["{Downstream slice}"]
```

## Evaluator Notes

- Contract readiness: {Ready | Needs changes}
- Review focus: {area}
- Findings summary: {empty until evaluation begins}

## Evidence Links

- Plan, progress, findings, review: {paths}

## Appendix A: Contract Diagrams (v8.4.43+)

Optional AC traceability, one chain per criterion:

```mermaid
flowchart LR
    Src["{PRD / Spec / ADR section}"] --> AC1["AC-1: {criterion}"]
    AC1 --> V1["{unit / integration / e2e / runtime}"] --> E1["{evidence path}"]
```

## Appendix B: Rich Visual Diagrams (v8.4.43+)

Optional Mermaid diagrams (handoff sequence, status lifecycle).
