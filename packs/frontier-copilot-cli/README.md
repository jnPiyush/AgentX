# Frontier Copilot CLI Pack

Standalone distribution for GitHub Copilot CLI, separate from the VS Code extension and
the core Frontier install. Requires Copilot CLI >= 1.0.0 and PowerShell >= 7.4.

| Artifact | Count | Notes |
|----------|-------|-------|
| Agents | 26 | 15 external + 11 internal sub-agents |
| Skills | 63 | 10 categories |
| Instructions | 13 | 5 top-level + 8 nested ADO, applied by file pattern |
| Prompts | 24 | Reference templates |
| Templates | 15 | PRD, ADR, Spec, UX, Review, Arch Review, Security Plan, Progress, Roadmap, Exec Plan, Contract, Evidence Summary, Backlog, Design System, Learning |
| Schemas | 7 | Frontmatter, handoff, pack and plugin manifest schemas |
| Hooks | 1 | Copilot CLI lifecycle hook configuration plus handler |
| CLI Utilities | 4 | Optional `.frontier/runtime/` wrappers over a bundled hidden runtime |

## Install

### Option 1 -- Native Copilot CLI plugin (recommended)

The repository root ships `plugin.json`; this registers all agents, skills and hooks for
every session without copying files into the workspace:

```bash
copilot plugin install jnPiyush/AgentX
copilot plugin list
```

GitHub deprecates direct repository, URL and local-path installs in favour of marketplace
installs. Use Option 2 for a workspace-local copy.

### Option 2 -- Workspace install script

```powershell
git clone https://github.com/jnPiyush/AgentX.git
pwsh AgentX/packs/frontier-copilot-cli/install.ps1                              # current directory
pwsh AgentX/packs/frontier-copilot-cli/install.ps1 -Target /path/to/my-project  # specific workspace
pwsh AgentX/packs/frontier-copilot-cli/install.ps1 -IncludeCli                  # add CLI wrappers + bundled runtime
pwsh AgentX/packs/frontier-copilot-cli/install.ps1 -WhatIf                      # preview
pwsh AgentX/packs/frontier-copilot-cli/install.ps1 -Force                       # overwrite existing files
```

```bash
git clone https://github.com/jnPiyush/AgentX.git
bash AgentX/packs/frontier-copilot-cli/install.sh                               # current directory
bash AgentX/packs/frontier-copilot-cli/install.sh -t /path/to/my-project        # specific workspace
bash AgentX/packs/frontier-copilot-cli/install.sh -c                            # add CLI wrappers + bundled runtime
bash AgentX/packs/frontier-copilot-cli/install.sh -n                            # preview
bash AgentX/packs/frontier-copilot-cli/install.sh -f                            # overwrite
```

## What Gets Installed

```
your-project/
  .github/
    agents/                    # 26 agents, internal/ holds sub-agents (e.g. github-ops.agent.md)
    skills/                    # 63 skills (architecture/, development/, languages/, ...)
    instructions/              # instruction files, ado/ holds the ADO set
    prompts/                   # 24 prompt templates
    templates/                 # 15 document templates
    schemas/
    .frontier-cli-plugin.json  # version stamp
    frontier/.frontier/runtime/  # bundled runtime, -IncludeCli / -c only:
                               # frontier.ps1, frontier.sh, frontier-cli.ps1, cli/,
                               # agentic-runner.ps1, agentic-runner-*.ps1,
                               # local-issue-manager.ps1, local-issue-manager.sh
  AGENTS.md
  Skills.md
  docs/WORKFLOW.md
  .frontier/                   # -IncludeCli / -c only
    runtime/                   # frontier.ps1, frontier.sh, local-issue-manager.ps1/.sh wrappers
    config.json
    version.json
    state/  digests/  sessions/
  memories/                    # starter memories, -IncludeCli / -c only
```

The `.frontier/runtime/*` wrappers set `FRONTIER_WORKSPACE_ROOT` and delegate to
`.github/frontier/.frontier/runtime/`; workspace state lives under `.frontier/`.

## Usage

```bash
copilot --agent engineer -p "Implement a health endpoint following the engineer guidelines"
copilot          # then /agent to pick an agent, /skills list to list skills
```

## Differences from the VS Code Extension

- No sidebar, tree views, `@frontier` chat participant or memory store.
- Prompt files are not executed (Copilot CLI has no prompt-file mechanism); they install
  as reference templates. Use agents or skills instead.
- Orchestration uses Copilot CLI subagents (`/agent`, delegation).
- Quality loop: Layer 2 (agent body) + Layer 3 (CLI) + lifecycle hooks
  (`.github/hooks/copilot-hooks.json`) instead of the Layer 1 sidebar.

## Update

```powershell
pwsh AgentX/packs/frontier-copilot-cli/install.ps1 -Force
```

```bash
bash AgentX/packs/frontier-copilot-cli/install.sh -f
```

## Uninstall

```bash
rm -rf .github/agents .github/skills .github/instructions .github/prompts
rm -rf .github/templates .github/schemas .github/.frontier-cli-plugin.json
rm -rf .github/frontier
rm -f AGENTS.md Skills.md docs/WORKFLOW.md
rm -rf .frontier  # if CLI utilities were installed (also removes local CLI state)
rm -rf memories  # if starter memories were installed with CLI utilities
```

## Version

- Plugin: `frontier-copilot-cli`
- Version: `9.10.0`
- Publisher: jnPiyush
- License: Apache-2.0
- Third-party notices: `NOTICE`, including the MIT-licensed `petergyang/no-ai-slop` adaptation.
- User-level installs put Frontier legal files under `~/.copilot/agentx-legal`.

See also: [AGENTS.md](../../AGENTS.md) | [Skills.md](../../Skills.md) | [docs/WORKFLOW.md](../../docs/WORKFLOW.md)
