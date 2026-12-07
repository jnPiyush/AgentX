# Requirements Quality: Vague vs Concrete

> **Parent skill**: [PRD](../SKILL.md). Every requirement must be rewritable as a test: a number,
> named standard, rubric or dataset path. If it is not, rewrite it before the PRD ships.

## Anti-Pattern Catalogue

| Area | Vague | Concrete |
|---|---|---|
| Performance | "The app should be fast." | "API p95 <= 200ms at 500 RPS for endpoints in section 4.3." |
| Performance | "The UI should feel snappy." | "First Contentful Paint <= 1.5s on Slow 4G, measured by Lighthouse CI." |
| Performance | "Queries should return quickly." | "SELECTs on `orders` return within 100ms p99 up to 10M rows." |
| Usability | "Easy to use." | "80% of 10 usability-study participants finish checkout in <= 60s unassisted." |
| Usability | "Look modern." | "Conforms to `docs/ux/UX-{id}.md`; visual regression <= 1% pixel delta." |
| Usability | "Must be accessible." | "WCAG 2.1 AA via axe-core in CI; NVDA and VoiceOver smoke test passes." |
| Security | "Secure." | "OAuth 2.1 bearer tokens; secrets in Azure Key Vault; OWASP ZAP scan in CI with zero High/Critical." |
| Security | "Protect data." | "PII encrypted at rest (AES-256) and in transit (TLS 1.3); field-level encryption for SSN and DOB." |
| Security | "Handle sensitive data carefully." | "Every PII access logged (actor, resource, action, timestamp); retained 7 years per the named SOC 2 control." |
| Reliability | "Reliable." | "99.9% monthly uptime on the status page; 43-minute monthly error budget." |
| Reliability | "Handle errors gracefully." | "Transient failures retry with exponential backoff (200ms base, 3 attempts); permanent failures return a code from `docs/error-codes.md`." |
| AI/ML | "Good answers." | ">= 4.2/5 on `evaluation/rubrics/correctness.md` over 50 held-out queries in `evaluation/datasets/regression.jsonl`." |
| AI/ML | "Minimize hallucinations." | "Faithfulness (RAGAS) >= 0.85; retrieval confidence < 0.6 falls back to related docs." |
| AI/ML | "Safe agent." | "Input and output pass Azure AI Content Safety at `medium`; off-topic queries get the section 4.2 fallback." |
| AI/ML | "Fast model." | "p95 end-to-end <= 4s for responses up to 500 tokens on `<pinned-model>@<version>`." |
| Scope | "Common file formats." | "CSV (RFC 4180), JSON (RFC 8259), Parquet (v2.9+); others out of scope." |
| Scope | "Major providers." | "Microsoft Foundry, OpenAI and Anthropic via `src/providers/`; others out of scope." |
| Business | "Improve conversion." | "Checkout conversion 2.1% -> 2.5% in a 14-day A/B test, >= 5000 visitors per arm, p < 0.05." |
| Business | "Reduce support load." | "`billing-question` tickets down 30% within 60 days vs the prior 60-day baseline." |

## Red Flags

Reject these words unless a number or named standard is attached: `fast`, `slow`, `easy`, `hard`,
`intuitive`, `modern`, `clean`, `nice`, `good`, `bad`, `better`, `smart`, `simple`, `complex`,
`robust`, `scalable`, `flexible`, `seamless`, `smooth`, `powerful`, `user-friendly`, `high-quality`.
Also reject "as needed", "when appropriate", "if possible", "where reasonable", "industry-standard"
without the standard, and "best practices" without the practice.

## Rewrite Protocol

1. Name the observable outcome.
2. Attach a metric (number, range, standard, rubric path or dataset path).
3. Attach the measurement method (test, tool, environment, dataset).
4. Attach the boundary (percentile, load, window, significance).
5. If 2-4 cannot be filled, move it to Open Questions (section 11).

See also: [PRD Template](../../../../templates/PRD-TEMPLATE.md),
[Testing skill](../../../development/testing/SKILL.md).
