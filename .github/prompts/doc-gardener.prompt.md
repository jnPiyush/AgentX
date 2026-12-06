---
name: 'Doc Gardener'
description: 'Automated documentation freshness checker. Verifies counts, cross-references, and consistency.'
agent: 'Frontier E2E SDLC'
---

# Doc Gardener

Audit Frontier docs for stale counts and broken links. Run before releases and after
adding or removing agents, skills, instructions, templates or prompts.

1. Count actual files:

```powershell
(Get-ChildItem -Path ".github/agents" -Recurse -Filter "*.agent.md").Count
(Get-ChildItem -Path ".github/skills" -Recurse -Filter "SKILL.md").Count
(Get-ChildItem -Path ".github/instructions" -Filter "*.instructions.md").Count
(Get-ChildItem -Path ".github/templates" -Filter "*-TEMPLATE.md").Count
(Get-ChildItem -Path ".github/prompts" -Filter "*.prompt.md").Count
(Get-ChildItem -Path ".claude/commands" -Filter "*.md").Count
```

2. Compare with the numeric claims in `AGENTS.md`, `README.md`, `Skills.md`, `CLAUDE.md`,
   `docs/GUIDE.md` and `vscode-extension/README.md` (table: Item | Actual | per-file | Match?).
3. Check every `[text](path)` link in `AGENTS.md`, `docs/WORKFLOW.md`, `docs/QUALITY_SCORE.md`,
   `docs/GOLDEN_PRINCIPLES.md`, `CLAUDE.md` and `Skills.md` resolves.
4. Check the `AGENTS.md` agent table lists every `.agent.md` on disk.

Output: PASS (counts match), FAIL (actual vs documented), WARN (broken links), and fixes
as file, line, old value -> new value.
