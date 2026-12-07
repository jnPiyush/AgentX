---
name: "Code Review"
agent: "Frontier Reviewer"
description: Structured code review prompt for thorough PR reviews
inputs:
 issue_number:
 description: "Issue or pull request number to review"
 required: true
 default: ""
---

# Code Review

Review PR/Issue #{{issue_number}}. First read
`.github/skills/development/code-review/SKILL.md` and `.github/templates/REVIEW-TEMPLATE.md`.

Cover security, correctness, quality (regression-case design, supplied coverage
evidence, conventions), performance and maintainability.

Do not execute suites or coverage during this review. Report tests as not run
unless supplied results show otherwise, and recommend a scope for the owning
agent's explicit post-loop user question. CI/release gates are unchanged.

Output sections: `## Summary` (one paragraph), `## Critical Issues` (must fix before
merge), `## Suggestions` (non-blocking), `## Nitpicks`, `## [PASS] Positives`.
