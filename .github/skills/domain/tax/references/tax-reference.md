# Tax Reference Tables

Detail for [../SKILL.md](../SKILL.md). Tax law is jurisdiction-specific and changes often; verify current law before use.

## Service Categories
- Corporate: compliance (federal, SALT, international), provision (ASC 740 / IAS 12: current + deferred, ETR reconciliation), planning (elections, credits, incentives), M&A, controversy.
- Private client: HNW estate, gift and GST tax; executive comp (equity, deferred comp, 409A); cross-border individuals; trusts and estates.
- International: holding and IP structuring, transfer pricing (APA/MAP), BEPS/Pillar Two (GloBE), FTCs and GILTI/FDII, withholding and treaties, CFC rules (Subpart F, UK CFC charge).
- Indirect: VAT (reverse charge, grouping), US sales and use (nexus, marketplace facilitator), GST (Australia, India, Singapore), customs, excise.
- Specialty: R&D credits (IRC Section 41, UK RDEC), green incentives, real estate (REITs, 1031, FIRPTA), digital services taxes, payroll.

## KPI Notes (benchmarks are in SKILL.md)
- ETR = provision / pre-tax income (industry-specific); cash tax rate often differs from ETR.
- ASC 740-10 (FIN 48) UTP reserve: watch the trend; ETR volatility, audit adjustment rate and TP
  adjustment risk: lower is better, quantify exposure.
- Close-to-file time, data collection cycle, automation rate: shorter or higher is more mature.
- APA coverage reduces risk; CbCR must be consistent with TP documentation.

## Regulation
| Framework | Jurisdiction | Focus |
|---|---|---|
| IRC | US | Federal tax law |
| TCJA | US | 21% rate, GILTI, FDII, BEAT, 163(j) |
| IRA | US | Clean energy credits, corporate AMT, buyback excise |
| OECD Pillar One | Global | Taxing rights (Amount A/B) |
| OECD Pillar Two | 140+ jurisdictions | 15% minimum tax: IIR, UTPR, QDMTT |
| EU ATAD | EU | Interest limits, CFC, exit tax, anti-hybrid |
| DAC6 / DAC7 / DAC8 | EU | Cross-border arrangements, platforms, crypto |
| CBAM | EU | Carbon on imports (EU ETS) |
| Wayfair economic nexus | US states | Remote seller sales tax |
| ViDA | EU | Digital real-time VAT reporting |

## Pillar Two Transitional Safe Harbors
| Safe harbor | Test | Data |
|---|---|---|
| De minimis | Revenue < EUR 10M and profit < EUR 1M | CbCR |
| Simplified ETR | ETR >= transitional rate (15-17%) | CbCR or qualified financials |
| Routine profits | Profit <= SBIE | Payroll and tangible assets |

## Transfer Pricing Documentation Levels
| Level | Definition | Risk |
|---|---|---|
| Full | Current master file + local file, benchmarking updated | Low |
| Partial | Benchmarking stale (> 3 years) | Medium |
| Minimal | Significant transactions uncovered | High |
| None | No formal documentation | Critical |

## Tax Function Maturity Report Template
```markdown
# Tax Function Maturity Assessment: [Client]
## Executive Summary (maturity level, primary gap, priority)
## Maturity Scorecard
| Dimension | Score (1-5) | Rating | Key Finding |
(Compliance, Provision, Data and Technology, Transfer Pricing, Indirect Tax, Workforce and Model, Overall)
## Transformation Roadmap
| Phase | Initiative | Expected Impact | Timeline |
## Estimated Efficiency Gains (FTE, close time, risk)
```

## Pillar Two Impact Summary Template
```markdown
# Pillar Two Readiness: [Client]
## In-Scope Assessment (consolidated revenue vs EUR 750M; CE jurisdictions; count below 15%)
## Jurisdiction Summary
| Jurisdiction | Entities | GloBE ETR (est.) | Safe Harbor Eligible | Est. Top-Up Tax |
## Data Gap Analysis
| Data Element | Available | Gap | Remediation |
## Recommended Next Steps
```

## Stakeholders (beyond SKILL.md)
General counsel (controversy, M&A structuring); head of TP (documentation, APAs, CbCR); VP
indirect tax (VAT/GST, customs, e-invoicing); tax technology manager (tax engine, automation, data
quality); PE/deal team (structuring, diligence, basis step-up).

## Discovery Questions
- Current and target ETR; tax technology maturity (ERP, engine, automation)?
- GloBE impact modeled; TP documentation and APA coverage?
- Biggest controversy exposure; provision process and timeline?
- Indirect tax and e-invoicing challenges; M&A, treasury and ops coordination; staffing model?
