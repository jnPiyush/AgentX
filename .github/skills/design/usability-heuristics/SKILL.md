---
name: "usability-heuristics"
description: 'Score a prototype or shipped UI against Nielsen H1-H10 with the 0-4 severity rubric; use when reviewing a design, running prototype-audit Pass 7 or writing a heuristic evaluation.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-05-13"
  updated: "2026-05-13"
compatibility:
  agents: ["ux-designer", "reviewer", "prototype-auditor"]
  frameworks: ["html-css", "react", "vue", "blazor", "tailwind"]
  output-formats: ["markdown"]
---

# Usability Heuristics

## When to Use
- Before declaring a prototype review-ready, or as Pass 7 of [prototype-audit](../prototype-audit/SKILL.md).
- Choosing between layouts, or answering whether a flow is actually usable. Not a substitute for user testing.

## Why This Is a Skill
Fixes the Frontier finding format, severity scale, report section and release gate
so two reviewers reach the same score.

## Prerequisites
- The top 3-5 user tasks from the PRD or UX spec and a runnable prototype or UI.

## Decision Guide
- Finding scored 3+ that is not a WCAG 2.1 AA issue -> file it under this skill.
- WCAG issue -> Pass 1 accessibility; visual slop -> [anti-slop](../anti-slop/SKILL.md).

## Core Rules
- Heuristics, cited by number in every finding: H1 system status, H2 real-world match, H3 user control, H4 consistency, H5 error prevention, H6 recognition over recall, H7 flexibility and efficiency, H8 minimalist design, H9 error recovery, H10 help and documentation.
- Severity (Nielsen): 0 not a problem, 1 cosmetic (ship), 2 minor (ship with backlog item), 3 major (block release), 4 catastrophic (block; recall if shipped).
- Average scores per heuristic, not per finding.
- Any S3 or S4 blocks release until fixed or accepted by the Product Manager with documented rationale.

## Workflow
1. Walk each task twice: as a first-time user and as an experienced user.
2. Per finding log heuristic, location (page plus selector or screenshot), observed, expected, severity, fix.
3. Aggregate counts per heuristic, a severity histogram and blocking findings.
4. Append to `docs/artifacts/reviews/PROTOTYPE-AUDIT-<issue>.md` under `## Pass 7: Usability Heuristics` with Status (PASS | FIXED | BLOCKED), `Severity histogram: S4=<n> S3=<n> S2=<n> S1=<n>`, per-heuristic summary, findings as `H<#> [S<severity>] <location> -- observed; expected; fix`, and verification.

## Checklist
- [ ] Each of H1-H10 has an inspection note (PASS counts)
- [ ] Every finding has heuristic, severity, location, observed, expected, fix
- [ ] All S3/S4 findings fixed or accepted with rationale
- [ ] Report section committed to `docs/artifacts/reviews/`

## Pitfalls
- Scoring only the happy path or only as an expert; skipping heuristics with no findings.

## Troubleshooting
- Reviewers disagree on severity -> rescore against the release-impact definitions, not taste.
- Fix unclear -> log the finding with an escalation instead of guessing.
