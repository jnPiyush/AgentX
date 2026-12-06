---
name: "PRD Generation"
agent: "Frontier TPM"
description: Generate comprehensive Product Requirements Document from epic description
inputs:
 issue_number:
 description: "Epic issue number for the PRD"
 required: true
 default: ""
---

# PRD Generation

Write the PRD for Epic #{{issue_number}} at `docs/artifacts/prd/PRD-{{issue_number}}.md`
using `.github/templates/PRD-TEMPLATE.md`.

Cover: problem statement (why now, cost of not solving), target users and personas,
goals with measurable KPIs and timeframe, requirements prioritized P0 (must) / P1
(should) / P2 (nice to have), user stories ("As a [user], I want [feature] so that
[benefit]") each with acceptance criteria, user flows (happy path, error and edge
cases), explicit out of scope, and technical, business and timeline risks with mitigations.
