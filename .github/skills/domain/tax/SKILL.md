---
name: "tax"
description: 'Tax advisory for corporate, international and indirect tax engagements. Use when assessing Pillar Two readiness, transfer pricing, tax function maturity, or briefing tax directors and CFOs.'
metadata:
  version: "1.0.0"
---

# Tax

## When to Use
- Pillar Two readiness, transfer pricing health checks and tax function maturity assessments.
- Research briefs on tax policy, technology or structures for tax directors, CFOs and treasury.

## Why This Is a Skill
Pins exact thresholds (EUR 750M, 15% GloBE, safe harbor tests), standards (ASC 740,
IAS 12, OECD BEPS) and fixed deliverable shapes where tax specifics are easy to get wrong.

## Prerequisites
No prerequisites.

## Decision Guide
- Multinational with EUR 750M+ consolidated revenue -> Pillar Two readiness.
- Material intercompany flows -> transfer pricing health check (OECD master file + local file).
- Department efficiency or technology -> tax function maturity.
- US federal -> IRC/TCJA/IRA; US states -> Wayfair nexus, SALT; EU -> ATAD, DAC6/7/8, ViDA, CBAM.

## Core Rules
- Advisory only; no tax advice or opinions on positions; qualified tax professionals review deliverables; qualify with "based on current law".
- Name the jurisdiction for every rule and verify current law and rates.
- Keep ASC 740 / IAS 12 provision (book ETR) separate from cash tax.
- Never recommend form over substance; structures need economic substance.
- Pillar Two: GloBE ETR = adjusted covered taxes / GloBE income per jurisdiction; below 15% means top-up exposure (IIR, UTPR, QDMTT). GloBE adjustments differ from book and local tax.
- Transitional safe harbors: de minimis (revenue < EUR 10M and profit < EUR 1M), simplified ETR (>= 15-17% transitional rate), routine profits (profit <= SBIE).
- Benchmarks: US statutory rate 21%, provision close < 10 days, amended returns < 5%, TP documentation 100%, pricing within IQR.
- Do not overlook indirect tax; VAT/GST often carries the larger compliance burden.
- Audience lens: tax director (ETR, controversy), CFO (earnings, cash tax), treasury (repatriation, withholding), board (UTPs, governance).

## Workflow
1. Maturity: score compliance, provision, data/tech, TP, indirect, workforce 1-5; 1-2 reactive, 2.1-3 compliance-focused, 3.1-4 optimized, 4.1-5 strategic; roadmap 0-3, 3-9, 9-18 months.
2. Pillar Two: confirm scope and constituent entities; estimate jurisdictional GloBE ETRs; test safe harbors; map data gaps (local GAAP P&L, deferred taxes, stock comp, IC dividends); phases modeling -> data -> systems -> first GloBE Information Return and QDMTT filings.
3. TP: inventory IC transactions (services, goods, IP, financing, cost sharing); rate documentation full/partial (benchmarks > 3 years old)/minimal/none; flag pricing outside IQR; review audits, MAP/APA, CbCR consistency; fix highest-value undefended flows first.

## Checklist
- [ ] Jurisdiction and current-law caveat on every conclusion.
- [ ] Provision and cash tax separated; thresholds applied exactly.
- [ ] Disclaimer present.

## Pitfalls
- Single-jurisdiction thinking for multinationals, stale rates, mixing provision and cash tax.

## Troubleshooting
- No entity-level local GAAP data: use CbCR for safe harbor screening and flag the gap.
- Stale TP benchmarks: refresh comparables before judging IQR position.
- Conflicting rules across jurisdictions: show each, plus double-taxation exposure.

## References
- [references/tax-reference.md](references/tax-reference.md) - service lines, KPI tables, regulation, safe harbors, templates, stakeholders, discovery questions
