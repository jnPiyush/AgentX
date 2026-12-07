# Product Backlog Item Examples

> **Parent skill**: [PRD](../SKILL.md). A PBI is ready only when a downstream agent can read the
> user outcome, scope boundary, acceptance tests, dependencies and evidence without guessing.

## Required Fields

| Field | Bar |
|---|---|
| Title | `[Feature]`, `[Story]`, `[Bug]` or `[Spike]` + the user-visible outcome, not the task |
| User | Persona or operator who gets the value |
| Problem | Current pain, risk or measured gap |
| Outcome | Value created when done |
| Scope | Included now and explicitly out of scope |
| Acceptance criteria | Given/When/Then, at least one edge or failure case |
| Evidence | Test, metric, artifact, screenshot, report or eval result that closes it |
| Dependencies | Blockers; linked PRD/ADR/spec/UX; cross-team needs |
| Priority rationale | Why P0/P1/P2 (impact, risk, sequencing) |

## Splitting

Split when: more than one persona gets distinct value; AC need different release gates or owners;
UI, API, data, AI and DevOps work cannot finish in one sprint; a failure mode can ship apart from
the happy path; or an architecture, UX or data-science decision is unresolved. Split into vertical
slices a user can validate, never by technical layer ("Add database table", "Add API endpoint").

## Body Template

```markdown
## User Outcome
As a <persona>, I want <capability>, so that <measurable value or decision improves>.

## Problem
<Current pain, evidence, baseline, or risk. Link the PRD section.>

## Scope
Included:
- <behavior in this PBI>

Out of scope:
- <nearby capability intentionally deferred>

## Acceptance Criteria
- Given <precondition>, when <action>, then <observable result>.
- Given <edge or failure condition>, when <action>, then <safe or expected behavior>.
- Given <permission / data / environment constraint>, when <action>, then <observable result>.

## Evidence Required
- <test command, metric target, artifact path, screenshot, eval score, or review evidence>

## Dependencies
- PRD: <path or issue link>
- ADR/Spec/UX/Data: <path or TBD>
- Blockers: <none or list>

## Priority Rationale
<Why now: user impact, compliance date, risk reduction, dependency unblock, or revenue impact.>
```

## Canonical Example

Weak version to avoid: "Add dashboard filters. Users need better filtering. AC: Filters work; UI
is easy to use." (no persona, untestable words, no baseline, failure case, dependency or evidence).

```markdown
Title: [Story] Filter risk dashboard by region and control owner

## User Outcome
As a compliance manager, I want to filter the risk dashboard by region and control owner, so that I can prepare monthly exception review packs without exporting to Excel.

## Problem
Review prep takes 45 minutes because managers export all open risks and filter manually. PRD-128 section 3 targets <=15 minutes.

## Scope
Included: region and control-owner filters; filters persisted in the URL; empty state when nothing matches.
Out of scope: saved presets; new widgets; risk scoring changes.

## Acceptance Criteria
- Given risks across regions, when I select `EMEA`, then only `EMEA` risks show and the count updates.
- Given I select owner `A. Patel`, when I copy and reopen the URL, then the same filter applies.
- Given filters match zero risks, when the dashboard loads, then it shows `No risks match these filters` with a clear-filters action.
- Given I lack access to a region, when I open a shared URL for it, then restricted risks are hidden and no access details leak.

## Evidence Required
- Unit tests for filter parsing and filtering; browser test for select, share and clear; accessibility scan with zero High/Critical findings.

## Dependencies
- PRD: docs/artifacts/prd/PRD-128.md section 3. UX: docs/ux/UX-128.md. Blockers: none.

## Priority Rationale
P0: directly moves the PRD metric (45 -> <=15 minutes) before the Q3 compliance review cycle.
```

## AI-Bearing PBIs

Keep the PBI product-facing (Architect and Data Scientist own implementation). Add:
- Output contract fields, for example `summary`, `key_events`, `open_questions`, `citations`.
- Eval gate AC: "Given citation precision < 95% on the eval set, when CI runs the evaluation, then the build fails."
- Fallback AC: "Given retrieval confidence < 0.6, when a summary is requested, then show `Summary unavailable. Review the case history directly.` and fabricate no citations."
- Grounding boundary AC: content the user cannot access is excluded from grounding and citations.
- Evidence: eval dataset path (for example `evaluation/datasets/case-summary.jsonl`, >= 50 held-out
  cases), thresholds (citation precision >= 95%, faithfulness >= 0.85), security test for exclusions.
- Out of scope: autonomous customer-facing actions, fine-tuning.

## Ready Checklist

Ready = every required field present; AC include a failure, permission or edge case; evidence is
verifiable by Reviewer or Tester; `TBD` dependencies name an owner; fits one sprint or is split;
AI-bearing items carry fallback, grounding boundaries and quality thresholds.
