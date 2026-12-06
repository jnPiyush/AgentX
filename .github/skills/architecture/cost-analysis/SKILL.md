---
name: "cost-analysis"
description: 'Estimate and attribute cloud running cost for a proposed architecture with load envelopes and an idle-versus-active split; use when writing ADR options, sizing a prototype, or comparing managed and self-hosted services.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-08-06"
  updated: "2026-08-06"
compatibility:
  providers: ["azure", "aws", "gcp", "on-prem"]
  platforms: ["windows", "linux", "macos"]
  agents: ["architect", "product-manager", "devops", "engineer"]
---

# Cost Analysis

## When to Use
- Every ADR option needs a comparable cost column.
- Sizing a prototype that sits idle most of the month, or asking what it costs to leave running.
- Not for billing forensics on deployed resources; that is an observability task.

## Why This Is a Skill
Provides the Frontier cost model format, the idle-floor rule and an estimator script, so
estimates are diffable, attributable to ADR options and honest about unknowns.

## Prerequisites
PowerShell 7 and published provider pricing pages or calculators for rate sourcing.

## Decision Guide
- Comparing ADR options -> price every option at the same envelope.
- Sizing one design -> report `pilot`, `team` and `org` envelopes.
- Rate unknown -> emit `UNKNOWN`, list it as an open question, never guess.
- Already deployed -> not this skill; use billing data.

## Core Rules
- `monthly = active_hours * active_rate + idle_hours * idle_rate + fixed_monthly`.
- Billing shapes: `consumption`, `auto-pause`, `always-on`, `fixed`. Any component whose idle rate equals its active rate MUST be called out as an always-on floor.
- Envelope assumptions live in the model file, not prose.
- State region, currency, `ratesSourcedOn` and rate source every time.
- Excluded unless listed: egress, backup, support plans, licences. Say so.
- Estimates are ranges, not quotes; totals with open questions are lower bounds.

## Workflow
1. Copy [assets/cost-model.example.json](assets/cost-model.example.json) to `docs/artifacts/costs/cost-model.json`; list each billable component with shape and rates.
2. Source rates from the provider pricing page; record date and region.
3. Run:
   `pwsh .github/skills/architecture/cost-analysis/scripts/estimate-cost.ps1 -ModelPath docs/artifacts/costs/cost-model.json -Format markdown`
   (`-Format markdown|json|table`, optional `-OutputPath`).
4. Map each cost line to the ADR option that causes it.
5. Put the table in the ADR options section; save the report to `docs/artifacts/costs/COST-<issue>.md`.

## Checklist
- [ ] Basis recorded (region, currency, source, date); exclusions stated.
- [ ] Every component has a billing shape; always-on floors challenged.
- [ ] All options priced at the same envelope; open questions carried into the ADR.

## Pitfalls
- A single number with no envelope; guessed rates presented as fact.

## Troubleshooting
- Exit 1: missing or invalid JSON, a missing required field, or `activeHoursPerDay` outside 0-24 / `daysPerMonth` outside 0-31.
- `[WARN]` on a rate: it was `UNKNOWN`, malformed or negative and is excluded from totals.

## References
- [references/estimation-guide.md](references/estimation-guide.md) - billing shapes, worked example, ADR wiring
- [assets/cost-model.example.json](assets/cost-model.example.json) - model schema
- [scripts/estimate-cost.ps1](scripts/estimate-cost.ps1) - estimator
