---
description: 'Frontier contract: where things live, the Definition of Done, enforced gates and rules.'
applyTo: '**'
---

# Frontier

Frontier adds governed delivery workflows to coding agents (VS Code extension, CLI
and MCP runtime). Single source of truth for Frontier work; read anything else only
when the task needs it. Paths are relative to this file (inside the installed
extension when the workspace has no copy).

## Working here
- Find the project's build, lint and test commands in the repository itself.
- Frontier CLI: `.frontier/runtime/frontier.ps1 help`; setup guide: `docs/GUIDE.md`.
- Templates: `.github/templates/`. Deliverables: `docs/artifacts/`, `docs/ux/`,
  `docs/execution/plans/`.
- Offering plugins: before acting on a request, run `plugin -Action activate
  -Target "<request>"`. When it returns a contract, follow that plugin's workflow,
  lead agent, skills, templates and rubric (details: `AGENT-PROTOCOL.md` section 9).

## Done
- It builds, lint does not get worse, and tests for the touched area pass.
- UI changes are checked in a browser.
- An independent reviewer approved the final diff with no HIGH or MEDIUM findings.
- Deliverables follow their template.

## Gates (enforced by git hooks)
- Code, unit test, PRD and TechSpec changes need a completed quality loop:
  `loop start -p "<task>"` before editing, a final `loop iterate ... --verdict
  approved --reviewer <id> --high 0 --medium 0`, then `loop complete`. Report
  state from `loop status`.
- A new ADR needs a matching `COUNCIL-*.md` (three models plus a Synthesis); 8+
  changed code files need an `EXEC-PLAN-*.md` or `[skip-plan]` in the commit.
- Staged code and docs must pass the scrub; with issue enforcement on, `fix:`
  commits must add a regression test.
- Staging an approved review needs a matching `docs/artifacts/learnings/LEARNING-<n>.md`.
- No secrets in staged files.

## Rules
- Commits: `type: description (#issue)`; `fixes #n` closes an issue.
- Never force-push, `git reset --hard`, or push, tag or publish unless asked.
- ASCII only in source, scripts and docs. Use Frontier names (`frontier.*`).
- Zero-copy: never copy bundled agents, skills or templates into a workspace.
- Never claim a check ran or passed without evidence.
