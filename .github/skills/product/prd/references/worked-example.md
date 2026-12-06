# Worked Example: "Intelligent Docs Search" PRD

> **Parent skill**: [PRD](../SKILL.md). Illustrative shape reference, not a real feature. Every
> metric is numeric with a window, every P0 has testable AC, Non-Goals and the AI contract are
> explicit, and unknowns are Open Questions. Compare with the vague forms in
> [requirements-quality.md](requirements-quality.md).

## 1. Problem Statement
Developers lose ~15 min/day finding snippets across a 120-repo monorepo; keyword search is noisy
and asking on Slack takes ~2h. New-hire time-to-first-PR averages 9 days.

## 2. Target Users
Primary: 180 backend engineers, CLI-comfortable. Secondary: new hires in their first 30 days (~8/month).

## 3. Goals & Success Metrics
| Metric | Baseline | Target | Window |
|---|---|---|---|
| Median search-to-answer time | 15 min | <= 2 min | 30 days post-launch |
| New-hire time-to-first-PR | 9 days | <= 6 days | 90 days post-launch |
| Citation accuracy (eval set) | n/a | >= 95% | From day 1 |
| p95 query latency | n/a | <= 3s | From day 1 |

## 4. Requirements
- **FR-1 (P0)** POST `/search` takes `{query}` and returns `{answer, citations: [{path, line_start, line_end, score}]}` within 3s p95 for queries <= 200 tokens.
- **FR-2 (P0)** Every answer has >= 1 citation with `score >= 0.6`; otherwise return `"No confident match. Top 3 related files: ..."`.
- **FR-3 (P0)** `evaluation/datasets/docs-search.jsonl` holds 50 held-out queries; CI blocks merge when Citation Precision@3 < 95% or Faithfulness (RAGAS) < 0.85.
- **FR-4 (P1)** Ambiguity-classifier confidence < 0.7 returns `{clarification_question}` instead of an answer.
- **FR-5 (P2)** Copy-to-clipboard in the CLI renderer.

Non-Goals: repos outside `config/repo-allowlist.json`; code generation or edits; IDE plugin;
indexing issues, PRs or Slack.

### 4.2 AI/ML Requirements
| Field | Value |
|---|---|
| Primary AI Job | Answer codebase/doc questions with source-file citations |
| Grounding Sources | `docs/` Markdown, code comments, READMEs in the 120 allowlisted repos; no web |
| Tool / Action Boundaries | MAY read the index and query retrieval; MUST NOT execute code, open PRs or write to repos |
| Response Contract | JSON `{answer, citations[]}`; citations always an array |
| Fallback Behavior | No citation >= 0.6 -> top-3 related paths with `"No confident match."`; never fabricate citations |
| Human Review Trigger | None at runtime; weekly review of 20 sampled queries |
| Quality Threshold | Citation P@3 >= 95%, Faithfulness >= 0.85, p95 <= 3s; dataset `evaluation/datasets/docs-search.jsonl` |

Model: LLM + embedding on Microsoft Foundry (pinned); <= $0.02 per query p95; internal data, defensive PII filter.

## 5. User Stories
| ID | Story | AC | Priority |
|---|---|---|---|
| US-1 | As a backend engineer, I ask "how do we do feature flags?" and get a cited answer, so I stop grepping. | Answer + >= 1 citation with `score >= 0.6` within 3s p95 | P0 |
| US-2 | As a new hire, ambiguous questions get clarified, not guessed. | Confidence < 0.7 returns a clarification question | P1 |

## 6. User Flows
`docs-search "<query>"` -> `/search` (spinner up to 3s) -> answer with numbered citations.
Alt: no confident match -> related files; ambiguous -> CLI asks the user to refine.

## 7. Dependencies & Constraints
Foundry project `docs-search-prod` via managed identity; index refreshed nightly by `repo-sync`;
$500/month inference cap enforced by Foundry quota.

## 8. Risks & Mitigations
| Risk | Impact | Prob | Mitigation |
|---|---|---|---|
| Hallucinated citations | High | Med | CI faithfulness gate; runtime verifier rejects citations whose lines lack the referenced terms |
| Stale index | Med | Med | Return `indexed_at`; nightly plus on-demand refresh |
| Cost spikes | Med | Low | 60 queries/min per user; alert at 80% of cap |

## 9. Timeline
Weeks 1-2 index, `/search`, fallback, 30 eval queries; week 3 clarification and CLI renderer;
week 4 eval set to 50, CI gate on, soft launch.

## 10. Out of Scope
See section 4 Non-Goals.

## 11. Open Questions
- RBAC on which repos a user can query? (Security team, by end of week 2.)
- Clarification from the same LLM or a smaller classifier? (Data Scientist.)

## 12. Appendix
Model pin `<provider>/<model>@<version>`, resolved at the Architect/Data Scientist checkpoint.
