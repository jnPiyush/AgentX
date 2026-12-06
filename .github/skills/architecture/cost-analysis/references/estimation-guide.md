# Cost Estimation Guide

Extended guidance for the [cost-analysis](../SKILL.md) skill.

## 1. Billing shapes

| Shape | Bills when idle? | Model it as | Examples |
|---|---|---|---|
| `consumption` | No | `idleRatePerHour: 0` | Serverless functions, scale-to-zero containers |
| `auto-pause` | Storage floor only | small `idleRatePerHour` | Serverless databases that pause |
| `always-on` | Yes, full rate | `idleRatePerHour == activeRatePerHour` | VMs, reserved capacity, most gateway tiers |
| `fixed` | Flat | `fixedMonthly` | Static IPs, minimum-tier services, per-vault fees |

Moving one component from `always-on` to `consumption` is usually the biggest lever.

## 2. Worked example (shipped model, `pilot` envelope: 2 h/day, 20 days/month)

| Component | Shape | Active | Idle | Monthly |
|---|---|---|---|---|
| api | consumption | 2.08 | 0.00 | 2.08 |
| database | auto-pause | 7.20 | 4.14 | 11.34 |
| gateway | always-on | 2.80 | 48.30 | 51.10 |
| blob-storage | fixed | 0.00 | 0.00 | 2.30 |
| **Total** | | | | **66.82** |

The gateway runs 40 h, idles 690 h and is ~76% of the bill. Ask "do we need a managed
gateway at all?", which is an ADR question, not a tier question.

## 3. Sourcing rates
- Provider pricing page or calculator for the exact deploy region; record `ratesSourcedOn`.
- Unsourced rate -> `"UNKNOWN"`: excluded from the total and listed as an open question.
- Never let a model invent a rate.

## 4. ADR cost column
Price every option at the same envelope and name the crossover load where the ranking flips.

```markdown
| Option | Fit | Complexity | Pilot cost/mo | Org cost/mo | Notes |
|---|---|---|---|---|---|
| A: serverless-first | High | Low | USD 18 | USD 190 | No always-on floor |
| B: managed gateway + containers | High | Medium | USD 67 | USD 221 | Gateway is 76% of pilot cost |
| C: single VM | Medium | Low | USD 61 | USD 61 | Flat, no scale path |
```

## 5. Attribution
Set `attribution` on each component to the ADR option or requirement that causes it.
Mark components shared by every option as shared and exclude them from comparisons.

## 6. Out of scope
Live pricing APIs, deployed inventory, reservations and negotiated discounts, egress.
When one dominates, state the limitation in the report.

## See Also
- [SKILL.md](../SKILL.md)
- [Infra Governance rule IG-09](../../infra-governance/references/rule-catalog.md)
