# Financial Services Reference Tables

Detail for [../SKILL.md](../SKILL.md). Benchmarks are consulting rules of thumb; verify against current peer data and rate environment.

## Segments
- Retail banking (mortgage, auto, personal, cards; deposits and payments; small business); commercial and corporate (loans, trade finance, treasury and cash management, transaction banking).
- Investment banking and markets (advisory, sales and trading in equities, FICC and derivatives, prime brokerage, research).
- Wealth and asset management (private banking, funds/ETFs/alternatives, robo-advice, retirement); insurance (life and health, P&C, reinsurance, insurtech).
- Archetypes: G-SIBs, regional/community banks, neobanks (licensed or BaaS), payment networks, carriers, asset managers, fintechs, market infrastructure (exchanges, CSDs, CCPs).

## KPI Definitions
Benchmarks are in SKILL.md.

| Metric | Definition |
|---|---|
| NIM | (Interest income - interest expense) / average earning assets |
| CET1 ratio | CET1 capital / RWA. Basel III floor 7% (4.5% minimum + 2.5% conservation buffer) plus G-SIB, countercyclical or stress buffers; total capital floor 10.5% |
| ROE / ROA | Net income / equity; net income / assets |
| Cost-to-income | Opex / operating income |
| Loan-to-deposit | Loans / deposits |
| NPL ratio | Non-performing loans / loans |
| Provision coverage | Loan loss provisions / NPLs (> 100%) |
| LCR | HQLA / 30-day net cash outflows |
| NSFR | Available / required stable funding |
| Combined ratio | (Claims + expenses) / earned premiums = loss ratio + expense ratio |
| Loss ratio / expense ratio | Incurred losses / earned premiums; opex / written premiums |
| Solvency II ratio | Own funds / SCR |
| Reserve adequacy | Actual vs estimated ultimate losses (stable development) |
| Net flows, fee margin, Sharpe | Organic growth; bps by strategy; > 1.0 good |

## Regulation
| Framework | Jurisdiction | Focus |
|---|---|---|
| Basel III / IV (BCBS) | Global | Capital, leverage, liquidity |
| Dodd-Frank (Volcker Rule) | US | Systemic risk, consumer protection |
| SEC / FINRA | US | Securities, broker-dealers |
| MiFID II / MiFIR | EU | Investor protection, transparency |
| PSD2 / PSD3 | EU | Open banking, SCA |
| GDPR / CCPA | EU / California | Privacy |
| AML / KYC / BSA | Global / US | Due diligence |
| SOX | US | Reporting controls |
| IFRS 9 / CECL | Global / US | Expected credit loss |
| Solvency II / ICS | EU / Global | Insurance capital |
| FCA Consumer Duty | UK | Consumer outcomes |
| DORA | EU | Digital operational resilience |

## Benchmarking Brief Template
```markdown
# Performance Benchmarking: [Client]
## Executive Summary (institution type, position vs peers, primary finding)
## Peer Comparison
| Metric | Client | Peer Median | Top Quartile | Gap | Rating |
## Key Findings (3, with evidence)
## Recommended Actions
| Priority | Action | Expected Impact | Timeline |
## Data Sources and Caveats
```

## Regulatory Impact Memo Template
```markdown
# Regulatory Impact Assessment: [Regulation]
## Overview (regulation, jurisdiction, issuer; effective date; applies to)
## Impact Analysis
| Dimension | Impact (H/M/L) | Description | Cost Estimate |
(Capital, Operations, Revenue, Technology)
## Implementation Roadmap
| Phase | Deliverable | Deadline | Owner |
## Risks and Dependencies
```

## Stakeholders (beyond SKILL.md)
CEO/board (growth, shareholder value, regulatory standing); COO (cost-to-income, automation);
CMO/head of digital (acquisition, channels); head of wealth (retention, AUM); head of trading
(execution, risk limits); actuary (pricing, reserves, cat models).

## Discovery Questions
- Cost-to-income now and target; core platform modernization approach?
- CET1 trajectory and capital planning; open banking/API progress?
- AI/ML in production vs pilot; multi-jurisdiction regulatory change process?
- Digital CAC; ESG and climate exposure reporting; fintech threat in your market?
