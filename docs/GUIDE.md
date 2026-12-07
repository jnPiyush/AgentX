# Frontier Guide

Setup and operations guide for Frontier, the Frontier Corp Hypervelocity
Engineering platform for AI Forward Deployed Engineers (FDEs). Roles and gates:
[AGENTS.md](../AGENTS.md); lifecycle: [WORKFLOW.md](WORKFLOW.md); skills:
[Skills.md](../Skills.md).

<a id="5-minute-quickstart"></a>

## Quickstart

**1. Install** (or use the
[Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=jnPiyush.agentx))
and open a trusted workspace. The extension loads bundled agents and skills and
creates private state on first use; it copies nothing into your project. For
portable terminal launchers run **Frontier: Initialize Repository Support**.

```powershell
code --install-extension jnPiyush.agentx
```

**2. Create an issue.** Chat: `@frontier Create a story to add a /health endpoint to our API`, or:

```bash
gh issue create --title "[Story] Add /health endpoint" --body "Return a successful health status." --label "type:story"   # GitHub mode
.\.frontier\runtime\frontier.ps1 issue create -t "[Story] Add /health endpoint" -b "Return a successful health status." -l "type:story"   # Local mode
```

**3. Implement** with the Orchestrator or Engineer: `Implement the health endpoint for issue #1`.
Language rules (`python`, `csharp`, `typescript`, `react` `.instructions.md`)
load by `applyTo` glob.

**4. Review** with the Reviewer: `Review the code for issue #1`. Output:
`docs/artifacts/reviews/REVIEW-1.md` with a decision. Approval is not a test pass
or release readiness.

**5. Decide on tests:** see [Post-Loop Tests](#post-loop-tests). For larger work:
`@frontier Create an epic for user authentication with OAuth` (handoffs:
[WORKFLOW.md](WORKFLOW.md)).

---

## Installation

The extension needs no repository initialization. For a standalone workspace,
download and inspect the installer from a
[published release](https://github.com/jnPiyush/AgentX/releases) and run it in
the target project. Never construct download URLs for an unpublished version (a
source-version badge does not prove publication). Standalone installers copy
managed assets, unlike the extension's zero-copy runtime.

<a id="install-profiles"></a>

### Installer Options

```powershell
pwsh -NoProfile -File .\install.ps1 -Local
pwsh -File .\install.ps1 -Mode github
pwsh -File .\install.ps1 -Force
pwsh -File .\install.ps1 -NoSetup
```

```bash
bash install.sh --local
bash install.sh --force
bash install.sh --no-setup
```

There are no language or minimal-profile flags. Steps: download the archive to a
temp directory; extract; merge into the project (skips existing files unless
`-Force`); generate `agent-status.json`, `config.json` and output directories;
interactive git init, hooks install and username (skip with `-NoSetup`); install
Azure companions for Azure workspaces or with `-Azure` / `--azure`.

Prerequisites and platform notes:
- PowerShell 7.4+ (`pwsh`) on every OS; the Bash launcher delegates to it. From
  Windows PowerShell, install PowerShell 7 and rerun `pwsh -File .\install.ps1`.
- macOS: PowerShell 7.4+, Git, Node.js, and VS Code 1.134+ for the extension.
- CLI entry points: `bash .frontier/runtime/frontier.sh`,
  `pwsh .frontier/runtime/frontier.ps1` (no legacy wrapper; installer sets the
  executable bit).
- An existing `.vscode/mcp.json` is preserved, even with force; merge new servers
  yourself.
- Native Ubuntu/macOS coverage comes from the `Quality Loop` jobs in
  `.github/workflows/quality-gates.yml`; check the run for the current commit
  before claiming it.

### Upgrading Existing Workspaces

Changing versions (including from v8) needs `-Force` / `--force`. Back up
customizations: force replaces release files but never removes old trees or files
absent from the archive, so review leftovers manually. Config, issues, state,
sessions, memory and digests are kept in `.frontier/` (runtime code:
`.frontier/runtime/`). Legacy `.agentx/` and `.hve/` are not read or migrated;
copy out what you need and delete them.

### Frontier-only interfaces

AgentX/HVE compatibility aliases are no longer supported. See [Frontier-only interfaces](guides/FRONTIER-ONLY-INTERFACES.md) for the current names.

### Post-Loop Tests

Loops and reviews never run test suites; they use acceptance mapping,
independent review and non-test checks (build, typecheck, lint, schema).

- After `loop complete`, the agent asks whether to run the suite and waits. VS Code
  offers **Run Test Task** (the configured task in the `test` group; add one if
  missing) or **Not Now**; it never guesses a command or reports a pass because a
  task opened. Terminal and MCP output ask the same question.
- No answer or decline means not run and coverage not measured. A failure needs a
  new fix/review loop.
- Consent to test is not consent to edit or bypass guards. If a terminal-write
  guard blocks the agent, run the agreed command yourself; do not reopen a loop.
- Record with `frontier loop verify`
  ([recording post-loop verification](guides/LOOP-OPERATIONS.md#recording-post-loop-verification));
  `frontier loop affected` lists candidate tests.
- `--passing` is optional metadata for real evidence; deferred tests need no count,
  malformed or lower counts fail, and omission never invents a pass.
- CI and release/certification gates are unchanged.

More: [advisory lint and optional cleanup](guides/LOOP-OPERATIONS.md#advisory-lint-and-optional-cleanup),
[recovering evidence verification](guides/LOOP-OPERATIONS.md#recovering-evidence-verification),
[faster loop preparation](guides/LOOP-OPERATIONS.md#faster-loop-preparation-without-weaker-gates).

---

## Using Frontier with GitHub Copilot CLI and the Agents Window

### 1. VS Code extension (default)

Contributes all 26 agents, 63 skills and instructions without copying them;
initialization writes only config, state and launchers. For launchers run
`Frontier: Initialize Repository Support` (not `Initialize CLI`), then
`pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 help`.

Minimal scaffold (skips starter memory and empty directories, keeps existing
files, requires seeding off; default `standard`; see the [initialization
contract](../vscode-extension/README.md#minimal-workspace-setup)) and Agents
window opt-in, in `.vscode/settings.json`:

```jsonc
{
  "frontier.initializationMode": "minimal",
  "frontier.seedRepoLocalAssets": false,
  "extensions.supportAgentsWindow": { "jnPiyush.agentx": true }
}
```

Prompt files (`.prompt.md`) do not run in Agents-window Agent Host sessions; use
agents or skills there.

### 2. GitHub Copilot CLI -- native plugin

The root `plugin.json` is the plugin manifest:

```bash
copilot plugin install jnPiyush/AgentX
copilot plugin list
copilot --plugin-dir "C:\Tools\AgentX" plugin list   # or point at one shared checkout
copilot --plugin-dir "C:\Tools\AgentX"
```

Neither installs the extension nor initializes state; a managed plugin updates
on its own lifecycle. Hooks and some gates use workspace-relative paths and
`--plugin-dir` does not rewrite shell commands, so verify hooks, references and
gate output locations first. Use the CLI launchers for runtime operations.

### 3. GitHub Copilot CLI -- workspace seeding

`Frontier: Initialize CLI` seeds `.github/agents`, `skills`, `instructions`,
`prompts`, `templates`, `schemas`, `registries` and `hooks`, plus workflow docs,
rubrics and gate scripts. Mode setting `frontier.cliAssetMode`:

- `copy` (default): duplicates assets; commit and share them.
- `symlink`: links the eight `.github/` trees to the installed bundle (gitignored)
  and copies supporting docs, scripts, rubrics, packs and runtime plugins.
  Activation detects broken recorded targets and matching versioned installs in
  this host's extension directory and offers **Repair links**.

Real directories are not converted; switching modes removes nothing. Seeding never
overwrites files or writes `.github/workflows`, `.github/ISSUE_TEMPLATE`,
`CODEOWNERS` or `LICENSE`. With both extension and seeding, avoid duplicate agents,
then reload and start a new session:

```jsonc
{
  "frontier.useBundledAgents": false,
  "chat.agentFilesLocations": { ".github/agents": true }
}
```

### Standalone install (no VS Code extension)

```powershell
pwsh packs/frontier-copilot-cli/install.ps1 -Target /path/to/project -IncludeCli
```

See [packs/frontier-copilot-cli/README.md](../packs/frontier-copilot-cli/README.md).

### Model Selection and Council Execution

Model labels match exactly after normalization; unknown labels fail. GPT-5.6 Sol
and GPT-5.3-Codex use the Responses API on Copilot and OpenAI providers with
stateless tool-result replay. `frontier council` only writes a brief: run it via
`Frontier: Run Council`, independent host-agent calls, or `-AutoInvoke` (needs
`gh models` and a supported roster; `-Members` picks models). Missing tooling,
failed calls and empty responses are not execution, and host vendor names do not
prove model diversity. Evidence rules: `.github/AGENT-PROTOCOL.md` section 2.

### Guided Interaction

See [Guided interaction](guides/GUIDED-INTERACTION.md).

### HydraFusion Execution Engine

HydraFusion is opt-in and experimental; native execution remains the default. See [HydraFusion execution engine](guides/HYDRAFUSION.md).

## Cursor

See the [Cursor guide](guides/CURSOR.md) for extension-based and standalone setup and runtime behavior.

## Companion Extensions

Prerequisites: `GitHub.copilot` and `GitHub.copilot-chat`. The installer adds
`ms-azuretools.vscode-azure-mcp-server` (Azure MCP plus the
`microsoft/azure-skills` companion) when the `code` CLI exists and the workspace
has `azure.yaml`, `.azure/`, Azure Functions config or Bicep files, or with
`-Azure` / `--azure`. Manual: `code --install-extension ms-azuretools.vscode-azure-mcp-server`.
`.vscode/extensions.json` recommends them.

### Provider Configuration

`.frontier/config.json` reads `provider` (canonical), then legacy `integration`,
then `mode`. The `claude-code` provider in `.frontier/runtime/agentic-runner.ps1`
runs text-only (`--permission-mode dontAsk`, no native tools, which would bypass
Frontier guards); use the Copilot or direct API adapters when a run needs tools.

---

## GitHub Project Setup

1. `gh project create --owner <OWNER> --title "Frontier Development"`.
2. Add a single-select **Status** field: `Backlog`, `Ready`, `In Progress`,
   `In Review`, `Done`. Status lives there; labels are only for type.
3. Project Settings -> Manage Access -> add `<OWNER>/<REPO>`.
4. In `.frontier/config.json` set `"provider": "github"`, `"repo": "OWNER/REPO"`,
   `"project": 4`. Optional: `projectOwner`, `githubProjectStatusMap`. Default
   map: In Progress -> `In progress`; In Review and Validating -> `In review`;
   others unchanged.

The CLI then adds new issues as `Backlog`, syncs Status on
`frontier issue update -s ...` and sets `Done` before `frontier issue close`. The
`Frontier Project Reroute Poller` workflow redispatches `frontier.yml` on Status
changes; for an immediate reroute comment exactly `/frontier route` (or use
`workflow_dispatch`). Phase transitions: [WORKFLOW.md](WORKFLOW.md#handoff-flow).

```bash
gh issue create --title "[Story] Add /health endpoint" --label "type:story" --label "priority:p1" --body "<acceptance criteria>"
.\.frontier\runtime\frontier.ps1 ready
.\.frontier\runtime\frontier.ps1 issue update -n 42 -s "In Progress"   # then "In Review"
git commit -m "feat: add health endpoint (refs #42)"
gh issue close 42 --reason completed
gh issue list --label "type:story"
```

`(#42)` only links; the final PR or commit needs `fixes #42`, `closes #42` or
`resolves #42`. Hotfix: `[skip-issue]` in the message, then a retroactive issue.

Troubleshooting: Status missing -> add the issue to the project and the field;
no reroute -> `/frontier route`, check the project number and that the poller is
enabled; manual add -> `gh project item-add <PROJECT_ID> --owner <OWNER> --url <ISSUE_URL>`.

---

## Local Mode (No GitHub)

File-based issues for solo, offline or prototype work (not team CI/CD).
Install with `.\install.ps1 -Local` / `./install.sh --local`, or enable later:

```powershell
New-Item -ItemType Directory -Path ".frontier/issues" -Force
@{ provider = "local"; integration = "local"; mode = "local"; enforceIssues = $false; nextIssueNumber = 1; created = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ") } | ConvertTo-Json | Set-Content ".frontier/config.json"
.\.frontier\runtime\frontier.ps1 config set enforceIssues true   # optional; default off locally, on in GitHub mode
```

### Issue Management

```powershell
.\.frontier\runtime\local-issue-manager.ps1 -Action create -Title "[Story] Add user login" -Body "Implement user authentication" -Labels "type:story"
.\.frontier\runtime\local-issue-manager.ps1 -Action list
.\.frontier\runtime\local-issue-manager.ps1 -Action get -IssueNumber 1
.\.frontier\runtime\local-issue-manager.ps1 -Action update -IssueNumber 1 -Status "In Progress"
.\.frontier\runtime\local-issue-manager.ps1 -Action comment -IssueNumber 1 -Comment "Started implementation"
.\.frontier\runtime\local-issue-manager.ps1 -Action close -IssueNumber 1
function issue { .\.frontier\runtime\local-issue-manager.ps1 @args }   # optional $PROFILE alias
```

```bash
./.frontier/runtime/local-issue-manager.sh create "[Story] Add user login" "Implement auth" "type:story"
./.frontier/runtime/local-issue-manager.sh list
./.frontier/runtime/local-issue-manager.sh close 1
```

Handoffs are manual: set Status (`Ready` -> `In Progress` -> `In Review` ->
`Done`), comment artifact paths (e.g. `docs/artifacts/prd/PRD-1.md`), close.
Commit as `fix: resolve login timeout (#1)`. Without GitHub Actions, validate
handoffs with `.\.frontier\runtime\frontier.ps1 validate <issue> <role>`, review
in `docs/artifacts/reviews/`, and track status in issue JSON.

`.frontier/` (git-ignored except `runtime/`): `config.json`, `issues/<n>.json`,
`state/agent-status.json`, `digests/`, and `runtime/` (`frontier.ps1`,
`frontier.sh`, `frontier-cli.ps1`, `agentic-runner.ps1`,
`local-issue-manager.ps1|.sh`). Issue file:

```json
{ "number": 1, "title": "[Story] Add logout button", "labels": ["type:story"],
  "status": "In Progress", "state": "open", "created": "2026-02-04T10:00:00Z",
  "comments": [ { "body": "Started implementation", "created": "2026-02-04T11:30:00Z" } ] }
```

### Frontier CLI Commands

Works for Local, GitHub and ADO providers.

```powershell
.\.frontier\runtime\frontier.ps1 ready                          # Priority queue
.\.frontier\runtime\frontier.ps1 state                          # Agent states
.\.frontier\runtime\frontier.ps1 state -a engineer -s working -i 42
.\.frontier\runtime\frontier.ps1 deps 42
.\.frontier\runtime\frontier.ps1 digest                         # Weekly digest
.\.frontier\runtime\frontier.ps1 workflow engineer
.\.frontier\runtime\frontier.ps1 hook -Phase start -Agent engineer -Issue 42
.\.frontier\runtime\frontier.ps1 run engineer "Fix the tests"   # Agentic loop
.\.frontier\runtime\frontier.ps1 config show
.\.frontier\runtime\frontier.ps1 backlog-sync github --force    # Re-apply local backlog to GitHub
```

```bash
./.frontier/runtime/frontier.sh ready
./.frontier/runtime/frontier.sh state engineer working 42
./.frontier/runtime/frontier.sh deps 42
./.frontier/runtime/frontier.sh hook start engineer 42
./.frontier/runtime/frontier.sh run engineer "Fix the tests"
```

### Migration to GitHub

```powershell
git remote add origin https://github.com/owner/repo.git
gh label create "type:epic" --color "5319E7"
gh label create "type:feature" --color "A2EEEF"
gh label create "type:story" --color "0E8A16"
gh label create "type:bug" --color "D73A4A"
gh label create "type:spike" --color "FBCA04"
gh label create "type:docs" --color "0075CA"
.\.frontier\runtime\frontier.ps1 config show   # any command detects GitHub, switches provider, syncs
git push -u origin master
Get-Content .frontier/config.json -Raw         # verify provider and repo
```

Sync covers all of `.frontier/issues` (title, body, labels, comments, closed
state, Project V2 status when `project` is set). Setting `repo` or `provider`
triggers the same sync on the next command. `backlog-sync github --force` reuses
the stored mapping and replays only unmigrated comments.

### Azure DevOps Provider

MCP-only, via Microsoft's Azure DevOps MCP Server (`@azure-devops/mcp`):

```json
{
  "provider": "ado", "integration": "ado",
  "organization": "myorg", "project": "MyProject",
  "adapters": { "ado": {
    "organization": "myorg", "project": "MyProject",
    "mcpCommand": "npx -y @azure-devops/mcp myorg",
    "mcpTools": { "get": "wit_get_work_item", "create": "wit_create_work_item",
      "update": "wit_update_work_item", "comment": "wit_add_work_item_comment",
      "query": "wit_query_by_wiql" } } },
  "created": "2026-03-08T12:00:00Z"
}
```

`organization` accepts a name, `https://dev.azure.com/<org>` or
`https://<org>.visualstudio.com`; `mcpCommand`/`mcpTools` are optional. Auth: the
MCP server (typically `AZURE_DEVOPS_PAT`); PR and pipeline flows use Azure CLI.
The same harness compliance script runs locally, in GitHub Actions and in Azure
Pipelines.

---

## GitHub MCP Server Integration

Direct API calls (no `workflow_dispatch` caching) with structured JSON. In
`.vscode/mcp.json`, use one `github` server:

```jsonc
// Remote (recommended): VS Code 1.101+, Copilot subscription, OAuth, no PAT
{ "servers": { "github": { "type": "http", "url": "https://api.githubcopilot.com/mcp/" } } }
// Native binary: go install github.com/github/github-mcp-server@latest
{ "servers": { "github": { "command": "github-mcp-server", "args": ["stdio"],
  "env": { "GITHUB_PERSONAL_ACCESS_TOKEN": "${input:github_token}",
           "GITHUB_TOOLSETS": "actions,issues,pull_requests,repos,users,context" } } } }
// Docker
{ "servers": { "github": { "command": "docker",
  "args": ["run", "-i", "--rm", "-e", "GITHUB_PERSONAL_ACCESS_TOKEN",
           "-e", "GITHUB_TOOLSETS=actions,issues,pull_requests,repos,users,context",
           "ghcr.io/github/github-mcp-server"],
  "env": { "GITHUB_PERSONAL_ACCESS_TOKEN": "${input:github_token}" } } } }
```

Tools include `issue_read`, `list_issues`, `create_issue`, `run_workflow`,
`list_workflow_runs`, `cancel_workflow_run`, `rerun_workflow_run`,
`rerun_failed_jobs`. Example:

```json
{ "tool": "run_workflow", "args": { "owner": "<OWNER>", "repo": "<REPO>",
  "workflow_id": "run-product-manager.yml", "ref": "master", "inputs": { "issue_number": "48" } } }
```

Errors: Docker not running -> start Docker Desktop; 401 -> PAT needs `repo` and
`workflow` scopes; workflow not found -> exact filename (`run-pm.yml`); rate
limited -> wait or authenticate.

---

## Common Commands

| What | Command |
|------|---------|
| Scaffold an AI agent | `python .github/skills/ai-systems/ai-agent-development/scripts/scaffold-agent.py --name my-agent` |
| Scaffold RAG/Memory | `python .github/skills/ai-systems/cognitive-architecture/scripts/scaffold-cognitive.py --name my-agent` |
| Security scan | `.github/skills/architecture/security/scripts/scan-secrets.ps1` |
| Test coverage | `.github/skills/development/testing/scripts/check-coverage.ps1` |

Compound loop (Command Palette / chat):

| Command Palette | Chat |
|-----------------|------|
| `Frontier: Show Brainstorm Guide` | `@frontier brainstorm auth rollout constraints` |
| `Frontier: Show Planning Learnings` | `@frontier learnings planning` |
| `Frontier: Show Review Learnings` | `@frontier learnings review auth workflow` |
| `Frontier: Show Compound Loop` | `@frontier compound` |
| `Frontier: Show Knowledge Capture Guidance` | `@frontier capture guidance` |
| `Frontier: Create Learning Capture` | `@frontier create learning capture` |
| `Frontier: Show Review Findings` | `@frontier review findings` |
| `Frontier: Show Agent-Native Review` | `@frontier agent-native review` |

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Git hooks not working | `frontier hooks install` (uses Git's active `core.hooksPath`, installs and verifies all three hooks) |
| Permission denied on scripts | Linux/Mac: `chmod +x .frontier/runtime/*.sh`; Windows: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` |
| GitHub CLI not authenticated | `gh auth login` (install: `winget install GitHub.cli` / `brew install gh`) |
| "Issue reference required" | GitHub mode: `git commit -m "feat: add login (#123)"` or `[skip-issue]`; local: `frontier.ps1 config set enforceIssues false` |
| Status not updating | Use Projects V2 (not V1) with the Status values above |
| Agent not triggering | Enable Actions; check workflow syntax and the Actions tab |
| PRD / ADR missing sections | PRD: Problem Statement, Target Users, Goals, Requirements, User Stories. ADR: Context, Decision, Options Considered (3+), Consequences |
| Coverage below target | After loop completion and consent, run coverage (e.g. `pytest --cov=src`); fix in a new loop |
| Local issues not creating | `mkdir .frontier/issues -Force`, then init config |
| Switching Local to GitHub | `git remote add origin <url>`, then run any Frontier command |
| Handoff validation fails | `.\.frontier\runtime\frontier.ps1 validate <issue> <role>` lists each failed check |
| Workflow failures | `gh run list --limit 5`; `gh run view <run-id> --log` |

Help: [GitHub Issues](https://github.com/jnPiyush/AgentX/issues) (`type:bug`, with
reproduction steps). Contributing: [CONTRIBUTING.md](../CONTRIBUTING.md).
