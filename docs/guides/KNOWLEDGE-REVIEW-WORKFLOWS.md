# Knowledge And Review Workflows

Shared contract for post-review knowledge capture, agent-native review parity and
durable review findings. It extends the `Review` and `Compound Capture`
checkpoints defined in `docs/WORKFLOW.md` and MUST reuse those names verbatim.

## Workflow Chain

1. Brainstorm with prior learnings when planning benefits from them.
2. Finish implementation review and validation.
3. Run agent-native review (action parity, context parity, shared workspace).
4. Decide whether to capture reusable knowledge.
5. Persist durable findings when follow-up must outlive the review.
6. Promote important findings into the normal Frontier backlog, never a parallel
   tracker.

## Agent-Native Review

Architectural and workflow-focused; not naming, formatting or style.

| Capability | User surface | Agent surface | Shared artifacts |
|------------|--------------|---------------|------------------|
| Brainstorm with learnings | `Frontier: Show Brainstorm Guide` | `@frontier brainstorm <topic>` | this guide, `docs/artifacts/learnings/` |
| Workflow execution | Command palette | `@frontier run ...` | issue, plan, workflow state |
| Review learnings retrieval | Command palette | `@frontier learnings review ...` | `docs/artifacts/learnings/` |
| Compound loop visibility | Command palette | `@frontier compound` | this guide, `docs/artifacts/learnings/`, `docs/artifacts/reviews/findings/` |
| Knowledge capture guidance | Command palette | `@frontier capture guidance` | this guide, `docs/artifacts/learnings/` |
| Learning capture scaffold | `Frontier: Create Learning Capture` | `@frontier create learning capture` | `docs/artifacts/learnings/`, harness state |
| Durable review findings | Command palette, Quality sidebar | `@frontier review findings` | this guide, `docs/artifacts/reviews/findings/` |

Score each pillar:

| Pillar | 100% | 50-99% | 0-49% |
|--------|------|--------|-------|
| Action parity | Every capability on both surfaces | One capability missing on one side | Actions materially user-only or agent-only |
| Context parity | Workspace root, pending clarification, plan and state files shared | One shared dependency missing or indirect | Different context models |
| Shared workspace expectations | Guidance, templates and surfaces use the same repo-local contract | One artifact or surface missing | Disconnected or host-specific assumptions |

Severity: High = a capability reachable by only users or only agents; Medium =
capability exists but shared context or artifacts are missing; Low = weakly
documented or exposed on one minor surface; None = no gap.

Output: capability map, per-pillar scores, concrete architectural findings and an
advisory-first recommendation (not a hard gate).

## Knowledge Capture

Capture decision, made after review:

- Mandatory: reusable workflow, architecture, review, validation or operator
  guidance.
- Optional: useful but narrow, local or low-leverage.
- Skip: trivial, transient, already captured or weakly validated. Record a short
  rationale in the close-out summary or issue comment.

Store captures as `docs/artifacts/learnings/LEARNING-<issue>.md`, preferably
scaffolded from the active issue (`Frontier: Create Learning Capture` or
`@frontier create learning capture`). Link each learning to the originating
issue, its main ADR/spec/plan artifacts and the review or validation artifact
that makes it trustworthy. Autonomous runs make the same decision and mention the
learning (or skip rationale) in the final summary. Raw runtime observations are
not learnings by default; prefer few high-signal learnings.

## Durable Review Findings

Store as `docs/artifacts/reviews/findings/FINDING-<issue>-<id>.md` with: source
review artifact, source issue, severity, status, priority (`p0`-`p3`), owner or
suggested owner, dependencies, evidence links, promotion mode and linked backlog
issue once promoted.

Status uses the standard Frontier set: `Backlog` (initial) -> `Ready` ->
`In Progress` -> `In Review` -> `Done`.

Promotion mode:

- `review-only`: keep in the review record, no backlog item.
- `recommended`: maintainers should normally promote.
- `required`: becomes backlog work unless resolved in this review cycle.

Promote when the finding affects correctness, security, resilience or workflow
safety, needs work beyond this review, needs tracking across sessions, or blocks
parity or review quality. Keep review-only when informational, already covered by
a backlog item, weakly evidenced or fixed before the review closes. When promoted,
link the backlog issue number in the finding and keep its dependencies and
evidence. Local and GitHub-backed modes use the same artifact contract.
