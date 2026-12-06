---
name: "Architecture Design"
agent: "Frontier Architect"
description: Generate Architecture Decision Record and Technical Specification
inputs:
 issue_number:
 description: "Issue number for the epic or feature being designed"
 required: true
 default: ""
---

# Architecture Design

Design Epic/Feature #{{issue_number}} from its PRD, UX designs (if any) and the existing
architecture. Fill `.github/templates/ADR-TEMPLATE.md` and `.github/templates/SPEC-TEMPLATE.md`.

## Outputs

- `docs/artifacts/adr/ADR-{{issue_number}}.md`: Status, Context, Decision, at least 3
  Options Considered (pros, cons, effort), Consequences, References.
- `docs/artifacts/specs/SPEC-{{issue_number}}.md`: NO CODE, diagrams only (Mermaid).
  Required: system architecture (C4 context/container), data flow (sequence), database
  schema (ERD), API contracts (method, endpoint, payload), data models, NFR targets
  (performance, scalability, security, reliability) and test strategy.

## Version rule

Before choosing any framework, runtime, SDK family or managed platform, verify the latest
stable GA/LTS version or SKU with web research against an official source (vendor docs,
release notes, product page). Never guess versions from memory. Record version or SKU,
source and verification date for every named component. Mark anything you cannot verify
as unverified and do not present it as the recommended stable version.
