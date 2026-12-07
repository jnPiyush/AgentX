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

## Plan of Work
Round 1 rewrites skills, agents and AGENT-PROTOCOL; round 2 trims templates,
instructions, prompts, references and docs; round 3 updates the AI-agent scripts,
the Power Platform example and template diagrams. Each round regenerates the
registries, bundle and install manifest, then runs validators, the affected
suites and an independent review before its commit.

## Validation and Acceptance
`scripts/score-skill.ps1` per skill (score >= base, no blockers), validate-skill,
validate-frontmatter, token-counter context, install-manifest verify -Strict,
copy-assets --check, generate-registries, affected behavior suites, extension unit
tests, and an independent review.

Validation command: `pwsh -NoProfile -File scripts/token-counter.ps1 -Action check`
Validation command: `pwsh -NoProfile -File scripts/validate-skill.ps1`

## Artifacts and Notes
Evidence: commits `493075df`, `d7071a2a`, `d2747026`, `70deba4f` on `feat/lean-instructions`.
Evidence: docs/artifacts/reviews/REVIEW-freehand-lean-harness.md

## Outcome
- Skills: 136,366 -> 58,031 tokens; average rubric score 66.6 -> 96.1 (minimum
  94, no regressions, no blockers).
- Agents: ~101K -> ~23.6K tokens; frontmatter unchanged except description and
  constraints; test-asserted boundaries kept.
- `AGENT-PROTOCOL.md`: 8,838 -> ~1,270 tokens.
- Metadata tier per request: 6,850 -> 4,436 tokens. Budgets lowered: agents
  1,500 per file, metadata 5,000.
- Content review: 1 MEDIUM and 7 LOW findings fixed; final review approved.
## Round 2: Templates, Instructions, Prompts, References and Docs

Progress:
- [x] Trim templates (60K -> 18K tokens), keeping every H2 and stage-gate section.
- [x] Trim instructions (14K -> 7K), prompts (12K -> 7K), Cursor rules, pack markdown.
- [x] Trim skill references (84K -> 50K), Skills.md (5.0K -> 1.4K).
- [x] Trim docs/GUIDE.md (11.7K -> 5.4K), docs/WORKFLOW.md (10.9K -> 5.0K), 13 guides
      (29K -> 18K); release guides and history left as is.
- [x] Fix regressions found by the full suite: restore native-runner role prompts
      (`## Role` in every agent, consulting-research Output Types) and keep single-item
      agent lists as arrays in Read-AgentDef.
- [x] Fix review findings: REVIEW template decision table read as verdicts, Foundry
      code-evaluator contract, type-80 connection references, handoff validator docs.

Decision Log:
- Keep every template H2 heading; scorers and stage gates parse them.
- Put the lean agent body under `## Role` rather than change the runner, so native
  runs and editor hosts read the same text.
- Leave human-facing history (README, CHANGELOG, CONTRIBUTING, release guides,
  artifacts) untouched.

Validation: validate-frontmatter 491/491, validate-skill 63/63, every skill score
>= 94, validate-references all valid, token budgets 307/307 within limits (48 failed
on master), always-on 553/700, install manifest strict clean, bundle parity,
stage-gate 113/113 (new review-template regression), agentic-runner 688/689 (the
metered-run failure also fails on master), node tests and test-framework.sh 119/119.

Recovery: every change is content or a small parser fix; revert the commit to
restore the previous files.

## Round 3: AI-Agent Scripts, Power Platform Example, Template Diagrams

Progress:
- [x] Rewrite `scaffold-agent.py` and `run-model-comparison.py` to the current Agent
      Framework API (`FoundryChatClient`, `Agent.run`, orchestration builders,
      `configure_otel_providers`, `as_mcp_server`; .NET `AsAIAgent`), keyless auth.
- [x] Make the Power Platform example pack cleanly: real `Entity.xml` shape,
      relationship files, `<connectionreferences>` in Customizations.xml, flow
      `.data.xml` sidecar, type 29 RootComponent by id, no type 2 entries; align the
      low-code skills with it.
- [x] Add 69 Mermaid diagrams across the 15 templates; keep checklists and one prose
      placeholder per required section so Mission Control and the stage gate still
      read them.

Decision Log:
- Verify API and file shapes against upstream samples and real exports, not memory.
- Keep diagrams as additions where tooling parses prose (EXEC-PLAN Progress and Steps).

Validation: generated Python scaffolds run against agent-framework-core 1.26.0 with
the model call stubbed; .NET scaffold builds; pac 2.16.1 pack and unpack clean;
mermaid 11 parses 69/69; ai-agent-scaffold 19/19; stage-gate 113/113; aggregate
259/261 (harness-audit and metered-run also fail on master).
