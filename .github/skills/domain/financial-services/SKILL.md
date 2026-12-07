---
name: "financial-services"
description: 'Financial services advisory for banking, insurance, capital markets and wealth engagements. Use when benchmarking institutions, assessing regulatory impact, or briefing CFOs, CROs and technology leaders.'
metadata:
  version: "1.0.0"
---

# Financial Services

## When to Use
- Research briefs, benchmarking or competitive assessments for banks, insurers, asset managers and fintechs.
- Regulatory impact assessments and digital transformation readiness for financial institutions.

## Why This Is a Skill
Supplies the segment-specific KPI sets, regulatory floors and benchmarks, RAG
thresholds and deliverable shapes that keep FS advice precise and comparable.

## Prerequisites
No prerequisites.

## Decision Guide
- Bank -> NIM, CET1, ROE, ROA, cost-to-income, LDR, NPL, LCR, NSFR.
- Insurer -> combined, loss and expense ratios, Solvency II ratio, reserve adequacy.
- Wealth or asset manager -> AUM growth, net flows, fee margin (bps), retention, Sharpe.
- Regulation: capital and liquidity -> Basel III/IV; US -> Dodd-Frank, SEC/FINRA, BSA; EU -> MiFID II, PSD2/PSD3, DORA, Solvency II; UK -> FCA Consumer Duty; credit loss -> IFRS 9 or CECL.

## Core Rules
- Advisory only; no investment, banking or insurance advice; qualified professionals review deliverables.
- Floors: CET1 >= 7% (4.5% minimum + 2.5% buffer) plus G-SIB/countercyclical buffers; total capital >= 10.5%; LCR and NSFR > 100%. Benchmarks: NIM 2.5-3.5%, ROE > 10%, ROA > 1%, cost-to-income < 55%, LDR 80-90%, NPL < 2%, combined ratio < 100%, Solvency II > 150%, fee margin 15-80 bps, retention > 95%.
- RAG: GREEN meets peer benchmark; YELLOW within 15%; RED more than 15% below or breaching a regulatory floor.
- Never mix retail, insurance and markets economics; compare specific capabilities, not "fintech vs bank".
- Check the current rate environment before margin analysis; treat conduct and consumer risk as board-level.
- Every recommendation states its compliance impact.
- Audience lens: CFO (capital, funding, NIM), CRO (credit, market, op, model risk), CTO (core, APIs, data), CCO (regulatory change, AML/KYC).

## Workflow
1. Classify institution type and pick its KPI set.
2. Benchmarking: gather filings data (income, assets, RWA, deposits, loans, FTE, tech spend), compute ratios, rate RAG, write the Benchmarking Brief.
3. Regulatory impact: map jurisdiction, license and lines to rules; rate capital (bps of RWA), operations, revenue, compliance, technology; cost as one-time, ongoing, opportunity; sort by effective date; flag board approval or 6+ month lead time.
4. Digital readiness: score core, APIs, data, channels, culture 1-5 (1-2 legacy, 2.1-3 transitioning, 3.1-4 digital-enabled, 4.1-5 native); roadmap quick wins 0-3 months, foundation 3-12, differentiation 12-24.

## Checklist
- [ ] KPI set matches segment; peer set and data sources cited.
- [ ] Regulatory floors checked; RAG thresholds applied.
- [ ] Disclaimer present.

## Pitfalls
- Technology-first recommendations, stale rate assumptions, ignoring conduct risk.

## Troubleshooting
- Missing peer data: use public filings (call reports, annual reports) and state caveats.
- Ambiguous jurisdiction: list each applicable regime and its effective date separately.
- Metric definitions differ across filings: state the definition used.

## References
- [references/fs-reference.md](references/fs-reference.md) - segments, KPI tables, regulation, templates, stakeholders, discovery questions
