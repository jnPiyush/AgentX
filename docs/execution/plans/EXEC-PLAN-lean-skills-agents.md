# Lean Skills and Agents

## Purpose / Big Picture
Cut Frontier's skill and agent instructions to the minimum a frontier model
(Claude Opus 5.5, GPT-6.2 Astra) needs: non-obvious facts, exact commands, formats,
boundaries and required outputs. Method prose and generic best practice go. Hard
enforcement stays in git hooks and CI.

## Progress
- [x] Measure baseline: skill scores and tokens, agent tokens, metadata tier.
- [x] Inventory tests and validators that read skill and agent content.
- [x] Slim `AGENT-PROTOCOL.md` (8,838 -> ~1,270 tokens).
- [x] Rewrite 63 skills to the lean structure (score >= baseline, fewer tokens).
- [x] Rewrite 25 role agents (frontmatter unchanged except description and
      constraints).
- [x] Regenerate registries, bundle and install manifest; lower token budgets.
- [x] Validate, run affected suites, independent review, complete the loop.

## Decision Log
- Keep the scorer's section structure (When, Why, Prerequisites, Decision Guide,
  Core Rules, Workflow, Checklist, Pitfalls, Troubleshooting) in compact form. CI
  rejects any skill whose score drops below its base, and compact sections raise
  the score while cutting tokens. Alternative: change the scorer to stop rewarding
  sections. Rejected; that is a governance change outside this task.
- Keep agent frontmatter byte-for-byte except `description` and `constraints`.
  Runtime reads `boundaries`, `tools`, `agents` and `hooks`.
- Keep test-asserted phrases. They encode real boundaries, for example tenant
  safety, test-suite consent and council evidence.
- Leave references/, scripts/ and assets/ as they are; they already load lazily.

## Validation and Acceptance
`scripts/score-skill.ps1` per skill (score >= base, no blockers), validate-skill,
validate-frontmatter, token-counter context, install-manifest verify -Strict,
copy-assets --check, generate-registries, affected behavior suites, extension unit
tests, and an independent review.

## Outcome
- Skills: 136,366 -> 58,031 tokens; average rubric score 66.6 -> 96.1 (minimum
  94, no regressions, no blockers).
- Agents: ~101K -> ~23.6K tokens; frontmatter unchanged except description and
  constraints; test-asserted boundaries kept.
- `AGENT-PROTOCOL.md`: 8,838 -> ~1,270 tokens.
- Metadata tier per request: 6,850 -> 4,436 tokens. Budgets lowered: agents
  1,500 per file, metadata 5,000.
- Content review: 1 MEDIUM and 7 LOW findings fixed; final review approved.