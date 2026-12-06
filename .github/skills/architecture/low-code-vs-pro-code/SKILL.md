---
name: "low-code-vs-pro-code"
description: 'Score and review whether a solution should use low-code platforms, pro-code or a hybrid; use when an ADR or Tech Spec picks one approach or a low-code solution is hitting its ceiling.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-11"
compatibility:
  surfaces: ["architect", "architecture-reviewer", "agent-x"]
---

# Low-Code vs Pro-Code Architecture Review

## When to Use
- An ADR picks Copilot Studio, Power Apps, Power Automate, Logic Apps or another low-code platform, or picks pro-code where low-code may suffice.
- A low-code solution hits performance, governance or complexity limits and migration is proposed.
- An agent must choose Copilot Studio versus Foundry / Agent Framework.

## Why This Is a Skill
Gives the Architect and Architecture Reviewer one scored rubric, fixed thresholds and a
fixed verdict format so build-approach decisions are comparable across reviews.

## Prerequisites
No prerequisites.

## Decision Guide
- Score both options 1-5 on: complexity, throughput/latency, integration surface, compliance, team capability, TCO, lifecycle/governance, 18-24 month extensibility ceiling, lock-in tolerance, time-to-value, testability/observability, security model.
- Low-code total >= 48 with no dimension below 3 -> low-code; mirrored -> pro-code; otherwise hybrid.
- Tie -> lower long-term risk wins.
- Conversational agent over first-party connectors, no custom orchestration -> Copilot Studio.
- Custom orchestration, multi-model routing, evals or model control -> Foundry SDK / Agent Framework / LangGraph.
- Hard latency SLAs (sustained >100 req/sec, hard p99), custom algorithms, sovereign or CMK compliance -> pro-code.

## Core Rules
- Hybrid (low-code shell calling Functions, MCP tools, connectors or a Foundry backend) is the usual production answer; a missing hybrid analysis on a borderline score is a finding.
- A hybrid MUST define the layer contract: schema, error model, idempotency, retries.
- TCO MUST project per-user/per-flow/per-call cost at 1x and 5x scale.
- Any material unchecked checklist item is a High or Medium finding.
- Severity: Critical = breaks a non-negotiable (compliance, hard SLA, regulation); High = known ceiling within 12-18 months unmitigated; Medium = rubric unscored or hybrid skipped; Low = wording only.

## Workflow
1. Read the ADR and score both approaches (score it yourself if the ADR did not).
2. Check hybrid options and the layer contract.
3. Walk the checklist; record findings with severity.
4. Verdict: APPROVED, CHANGES REQUESTED (list gaps) or BLOCKED (Critical finding, or ceiling within 6 months).
5. Record it in `docs/artifacts/reviews/ARCH-REVIEW-<issue>.md` using the canonical template.

## Checklist
- [ ] Both approaches and hybrid considered; rubric scored.
- [ ] Throughput, latency and concurrency stated as numbers.
- [ ] Integrations, compliance posture, ownership model and security model named.
- [ ] TCO at 1x and 5x; lock-in accepted or exit plan exists; ceiling plan stated.
- [ ] Migration from low-code includes business case, success metric and rollback.

## Pitfalls
- Low-code chosen only because no engineers are available, with no ALM or owner.
- Pro-code for a plain M365 approval flow; pro-code chosen "to use AI tools".
- Copilot Studio doing complex multi-step reasoning with no plan to externalize tools.

## Troubleshooting
- ADR gives adjectives instead of numbers -> request numeric targets before scoring.
- Score is borderline -> require a hybrid option with a defined contract.
- Cost based on one user count -> request per-call projection at expected scale.
