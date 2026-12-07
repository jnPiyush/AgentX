---
name: "Refactoring"
agent: "Frontier Engineer"
description: Code refactoring prompt for improving code quality
inputs:
 issue_number:
 description: "Issue number for the refactoring work"
 required: true
 default: ""
---

# Refactoring

Refactor code for Issue #{{issue_number}}. First read `.github/skills/architecture/core-principles/SKILL.md`.

| Smell | Threshold | Refactoring |
|-------|-----------|-------------|
| Long method | > 20 lines | Extract Method |
| Large class | > 200 lines | Extract Class |
| Deep nesting | > 3 levels | Guard clauses, Extract Method |
| Too many params | > 4 | Parameter Object |
| Duplicate code | Any | Extract shared method or class |
| Magic numbers | Any | Named constants |

Output: `## Current Issues` (smells found), `## Recommended Refactoring` (per item:
problem, solution, before and after code), `## Priority` (most impactful first).
