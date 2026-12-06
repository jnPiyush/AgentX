---
name: "Roadmap Generation"
agent: "Frontier TPM"
description: Generate a portfolio roadmap and release plan from epic, PRD, and workstream context
inputs:
 issue_number:
 description: "Epic issue number for the roadmap"
 required: true
 default: ""
---

# Roadmap Generation

Write the shared roadmap for Epic #{{issue_number}} when work spans several workstreams
or PRDs, or the user asks for a roadmap, release plan, portfolio calendar or wave view.

Read `.github/templates/ROADMAP-TEMPLATE.md`, related PRDs under `docs/artifacts/prd/`,
and any ADR, UX or execution-plan artifacts that constrain delivery. Decide whether the
horizon is MVP-only, annual or multi-wave.

Fill every template section: dated sprint calendar and gates, dated releases with owners
and readiness status, capability waves and workshops, cross-workstream dependencies,
milestones, Mermaid gantt/milestone/MVP visuals, quality gates, rollback, hypercare and
workstream-to-wave mapping.

File: keep the workspace's semantic artifact naming if it has one; otherwise
`docs/artifacts/prd/ROADMAP-{{issue_number}}.md`. Link all related PRDs in the header.

Check: dates are explicit and consistent across tables and Mermaid diagrams; shared
dependencies are called out, not buried in PRDs.
