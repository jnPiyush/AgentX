---
name: "skill-creator"
description: 'Scaffold, validate, and restructure Frontier skills to the agentskills.io spec and Frontier rubric. Use when creating a skill, auditing compliance, or adding scripts, references, or assets.'
metadata:
 author: "Frontier"
 version: "1.1.0"
 created: "2025-01-15"
 updated: "2025-01-15"
compatibility:
 frameworks: ["frontier"]
 platforms: ["windows", "linux", "macos"]
---

# Skill Creator

## When to Use

- Creating a new skill, or auditing an existing one for spec and rubric compliance.
- Slimming a skill for progressive disclosure or adding scripts/, references/, assets/.

## Why This Is a Skill

It encodes Frontier's scaffolder parameters, allowed folder layout, and the exact
sections and limits that `scripts/score-skill.ps1` scores and blocks on.

## Prerequisites

PowerShell 7 and Node.js (the scorer parses frontmatter with `scripts/parse-yaml.js`).

## Decision Guide

- New skill -> run the scaffolder, then fill SKILL.md.
- Stable knowledge -> skill (Markdown); live runtime calls -> MCP server; both ->
  skill orchestrating MCP tools. A skill must still be useful with no MCP server.
- Long examples -> references/; executable logic -> scripts/; templates or sample
  data -> assets/.

## Core Rules

- Path: `.github/skills/<category>/<name>/`. Root may hold only SKILL.md plus
  scripts/, references/, assets/ (other items are blockers).
- `name`: lowercase kebab-case, <= 64 chars, equal to the folder name.
  `description`: 50-1024 chars, positive "Use when" trigger, no "DO NOT USE".
- Add `metadata.version` (SemVer) and bump it on change. Declare a
  `## Prerequisites` section (or "No prerequisites.") when tools are needed.
- Scored sections: When to Use, Why This Is a Skill, Decision Guide, Core Rules,
  Workflow, Checklist, Pitfalls, Troubleshooting. Category `development` must
  add `## Rationalization Table` (excuse | reality).
- Budgets: <= 500 lines; full token points at <= 1500 tokens (chars/4); 5000 is a
  blocker. Every local link must resolve. Body holds only what a model cannot
  infer: paths, commands, decisions, gotchas, verification.

## Workflow

1. Scaffold (`-Category` is one of ai-systems, architecture, data, design,
   development, diagrams, domain, low-code, operations, product):
   `./.github/skills/development/skill-creator/scripts/init-skill.ps1 -Name "my-new-skill" -Category "development" -Description "Brief description of the skill" -WithScripts -WithReferences`
   (add `-WithAssets` for assets/.gitkeep; it fails if the folder exists).
2. Write SKILL.md using the scored sections; link supporting files.
3. Score: `pwsh -NoProfile -File scripts/score-skill.ps1 -SkillPath <skill dir> -Json`
   (`-Enforce` for new or changed skills).
4. Validate: `pwsh -NoProfile -File scripts/validate-skill.ps1 -SkillPath <skill dir>`.
5. Add the skill to `Skills.md`.

## Checklist

- [ ] Score has no blockers and meets the minimum (70 by default).
- [ ] validate-skill reports PASS; links resolve.
- [ ] Skill listed in Skills.md; metadata.version bumped.

## Pitfalls

- Monolith or code-dump skills instead of references/ and scripts/.
- Encoding knowledge in MCP tool schemas instead of a skill file.

## Troubleshooting

- `name` blocker: frontmatter name differs from the folder name.
- `root-structure` blocker: move stray files into an allowed folder.
- Scorer cannot parse frontmatter: check YAML quoting and that Node.js is on PATH.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "More examples make the skill better." | They cost tokens on every load; move them to references/. |
| "I'll add it to Skills.md later." | Unlisted skills are invisible to routing. |

## References

- [Scaffolder](scripts/init-skill.ps1)
- [Improvement loop for scored agent output](references/IMPROVEMENT-LOOP.md)
- [Skill Quality Rubric](../../../../evaluation/rubrics/skill-quality.md)
