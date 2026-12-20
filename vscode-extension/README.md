# Frontier for VS Code

<img src="resources/frontier-ai-coding-harness.png" width="128" height="128" alt="Frontier">

**Frontier Corp's FDE fleet for Hypervelocity Engineering in VS Code**

[![Version](https://img.shields.io/badge/Version-9.12.0-0EA5E9?style=for-the-badge)](https://marketplace.visualstudio.com/items?itemName=jnPiyush.agentx)
[![License](https://img.shields.io/badge/License-Apache_2.0-22C55E?style=for-the-badge)](LICENSE)

Frontier deploys specialized Forward Deployed Engineers (FDEs) into your
workspace with governed workflows, live state, and repo-local evidence.

## 9.12.0 - Offering plugins and a leaner harness

Enable an offering plugin in Mission Control's **Skills & packs** page.
`frontier run` matches requests to enabled plugins and supplies their agent,
workflow, skills, templates and evaluation rubric. The built-in library now
focuses on 54 specialized skills.

Install `agentx-9.12.0.vsix` with **Extensions: Install from VSIX...** and
reload VS Code. See the [9.12.0 release guide](../docs/guides/RELEASE-9.12.0.md).

---

## Why Use the Extension?

Running autonomous engineering from the CLI can hide important context. The
Frontier extension exposes what each FDE is planning, validating, and changing
while preserving the repository as the system of record.

> **"Full autonomous orchestration, deeply integrated with your local workspace."**

---

## The Extension Surface

| Feature | Description |
|:--------|:------------|
| **26 Forward Deployed Engineers** | 15 visible lifecycle FDEs, including Frontier Orchestration FDE for end-to-end delivery, plus 11 hidden specialists that remain parent-invocable. |
| **Model Council (core)** | Multi-model deliberation on high-stakes decisions -- **Analyst + Strategist + Skeptic** debate PRD scope, ADR options, AI design, code reviews, and deep research before they ship. Agent-internal by default; optional `gh models` multi-vendor auto-invoke. Mandatory gate for PM, Architect, Reviewer, Data Scientist, and Consulting Research on high-stakes work. |
| **Copilot Chat Participant** | Native `@frontier` chat participant for triggering routines, brainstorm, learnings, and compound-loop inspection. |
| **Workspace Setup Wizard** | Local-runtime-first setup with optional remote adapters for GitHub or Azure DevOps and configurable LLM adapters. |
| **Mission Control** | An editor dashboard opened from the Frontier activity icon. Progress shows the issue status board, execution-plan checklist, quality loop and backlog. Without a CLI task record, Open chat continues the work using persisted artifacts; explicit task records remain supported. |
| **53 Commands** | Workflow, loop management, knowledge compounding, AI evaluation, task bundles, bounded parallel delivery, and plugin management from the Command Palette. |
| **Knowledge Compounding** | Ranked learnings, compound-loop visibility, learning-capture scaffolds, durable review-finding promotion, and agent-native review parity checks. |
| **AI Evaluation** | Scaffold, run, and inspect AI evaluation contracts with rubric-based quality gates. |
| **Task Bundles & Bounded Parallel** | Create, resolve, and promote scoped task bundles; run and reconcile bounded parallel delivery slices. |
| **Plugin System** | Extend the workspace with `Add Skill`, `Add Agent`, and `Add Plugin` commands. |

---

## Architecture Flow

<img src="resources/diagrams/architecture-flow.png" width="640" alt="Copilot Chat passes through Frontier Context to the execution engine, which connects sidebar state to the VS Code UI and repository assets to local files.">

[Editable Mermaid source](resources/diagrams/architecture-flow.mmd).
Solid arrows show execution flow; dashed arrows show surfaced outputs.

* **Inputs:** VS Code Chat drives intent into the orchestrator.
* **Control:** The IDE tracks progress and state live via dedicated UI extensions.
* **Outputs:** Everything resolves natively into your repository as standard Markdown tracking, code, and CI manifests.

---

## Requirements

To run Frontier successfully within VS Code:

- **VS Code:** 1.134.0 or newer
- **System:** Git configured on your PATH
- **Runtime:** PowerShell 7.4+ (`pwsh`) on every OS; the Bash launcher delegates to PowerShell
- **Integrations:** gh (GitHub CLI) optional for extended GitHub mode operations

---

## Quick Start

1. **Install** the extension from the [VS Code Marketplace](https://marketplace.visualstudio.com/items?itemName=jnPiyush.agentx).
2. **Open** your target project workspace in VS Code.
3. **Use Frontier** in a trusted workspace, for example `@frontier run engineer "Explain this codebase"`. An uninitialized folder offers **Initialize Workspace**, **Not now**, or **Don't ask again**; private workspace state is created only after an explicit operation.
4. **Optionally add a remote adapter** with `Frontier: Add Remote Adapter` or start it in chat with `@frontier connect github`, `@frontier connect ado`, `@frontier use local`, or `@frontier add remote adapter`.
5. **Optionally switch the workspace LLM adapter** with `Frontier: Add LLM Adapter` or start it in chat with `@frontier switch llm`, `@frontier connect claude`, `@frontier connect claude local`, `@frontier connect openai`, or `@frontier use copilot`.
6. **Select a role in Copilot Chat** and run the next step for that role, or select **Frontier Orchestration FDE** to orchestrate the full flow in one session.
7. **Capture reusable outcomes** with `Frontier: Create Learning Capture` once review confirms the result should compound future work.

### Automatic Workspace State

Mission Control refreshes while open when tracked plans, issues, task records
or quality-loop artifacts change. It does not interpret arbitrary chat messages
as completed work, and finding a plan does not imply its approval. Local plan
fallback uses the newest readable execution plan with checklist items under
`docs/execution/plans/`.

**Initialize CLI** can seed workspace agent files. Once canonical Frontier agent
copies are present, the extension sets workspace `frontier.useBundledAgents`
to `false`; already-seeded trusted workspaces are repaired on activation. Global
preferences and unrelated workspace agents are not changed.

Only Frontier settings, commands, environment variables and credential namespaces
are supported. AgentX/HVE aliases no longer activate these interfaces. See
[Frontier-only interfaces](../docs/GUIDE.md#frontier-only-interfaces) for current
names. The published extension ID remains `jnPiyush.agentx`.

Installing the extension supplies the shared roles, skills and runtime. Ordinary
Frontier chat, commands and dynamically registered MCP tools do not need
per-repository initialization. State, sessions, pending input, graphs and gate
evidence stay in host-local extension storage, isolated by canonical folder and
remote authority. Source edits and requested deliverables still belong in the
repository.

Activation does not create a profile, scan the repository, switch remote
adapters, write MCP JSON or update project launchers. The first explicit operation
checks trust, provisions a profile and verifies runtime support. Missing
PowerShell, Node or provider credentials remain feature-specific errors.
Untrusted, virtual and network-share folders cannot start managed execution;
remote folders require the workspace-side extension.

The active editor selects the folder in a multi-root workspace. When ambiguous,
Frontier asks for a folder. Use `frontier.rootPath` for an explicit nested root;
recursive marker discovery no longer chooses a different repository.

Set `frontier.repositoryContext.enabled: false` to disable indexing, or
`frontier.automaticWorkspaceState: false` to require explicit repository setup.
Changing the indexing setting changes the MCP definition version; accept the
host's server-restart/refresh prompt to apply it to an already-running server.
Setting `repositoryContext.enabled` in the selected runtime config is read live
and can disable indexing without waiting for a server restart.
Existing repository-managed configuration remains supported. The first selected
mode is sticky; adding a config file does not move private history.

Private mode gates Frontier-owned workflows. It does not add repository hooks
or extend enforcement to direct editor-owned tools. A host/role without the
MCP tools can use Frontier chat or commands instead.

### Optional Repository Initialization

For portable terminal launchers, team-visible configuration or repository hooks:

```text
Frontier: Initialize Repository Support
```

Reinstall preserves existing provider settings and issue enforcement. Adapter
setup stores and removes credentials for the selected workspace folder, even
when another folder is the active Frontier root.

For `@frontier run` and clarification resumes, Chat Stop requests process-tree
termination and waits for the shell and termination helper to close. Agent runs
have a 30-minute deadline; other shell commands default to two minutes. Buffered
output is limited to 8 MiB. A failed or unconfirmed termination is reported as an
error, not a successful cancellation; check for remaining processes before retrying.

You can also start the same flow in chat with:

```text
@frontier initialize local runtime
```

This prepares the local Frontier runtime for the current workspace by:

- creating local runtime folders and state files
- creating empty output directories for plans, progress, reviews, and learnings in standard mode
- writing stable `.frontier/runtime/*` workspace entrypoints that delegate into the bundled runtime
- keeping the executable runtime bundled while workspace state stays local to the repo

This is an explicit repository modification, not required for ordinary extension
use. Switching from private mode requires confirmation and no active loop,
candidate, pending input or editor mutation. New repository configuration starts
with local defaults; private history and credentials are preserved, not exported,
and approvals are never copied. A failed switch keeps private mode selected;
requested setup files may remain if a concurrent operation blocks the final switch.
Restart an already-running MCP server after a successful storage-mode change.
For opted-in CLI symlink setups, activation detects dangling recorded targets
and matching versioned installs in this host's extension directory, including
older auto-refreshed links with stale metadata. It offers **Repair links** and
performs no relinking or support-file copying until
you approve repair; ordinary tab switches inside a folder do not refresh work queries.

Use `frontier_workspace` in MCP (or `workspace-state info` through the configured
runtime) to inspect the selected paths. If a process crashes during an editor
mutation or transition, run `frontier workspace-state recover`. It takes the
exclusive state lease, removes an interrupted `transition.lock`, removes
`editor-leases` records whose owning process has exited, and lists leases that are
still owned by a running editor. Profiles and approval history are never deleted.

New secret references are identity-scoped. Existing local Windows repository
keys for ASCII paths remain readable; ambiguous case-folded or remote legacy references require
credential re-entry rather than cross-workspace guessing.

### Minimal Workspace Setup

To avoid starter memories and empty output directories, set these preferences
before running `Frontier: Initialize Repository Support`:

```json
{
  "frontier.initializationMode": "minimal",
  "frontier.seedRepoLocalAssets": false
}
```

The default `standard` mode keeps the existing scaffold. `minimal` creates only
four launchers under `.frontier/runtime/`, `.frontier/config.json`,
`.frontier/version.json`, `.frontier/state/agent-status.json`, and the Frontier
block in `.gitignore`. First-time GitHub remote detection can also configure
`.vscode/mcp.json`, as in standard mode.

Frontier terminal commands already work through those launchers; **Initialize
CLI is not required for Frontier's own CLI**:

```powershell
pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 help
```

The installed extension supplies the executable runtime and framework assets.
Commands create their own state and output directories when needed. Minimal
initialization does not copy memories, agents, skills, scripts, rubrics or
framework documentation. It rejects `seedRepoLocalAssets: true` before writing
files rather than silently expanding the footprint.

Changing to minimal mode does not delete previously generated or user-authored
files. Reinstall preserves existing configuration, state and memories. Choose
`standard` and run initialization again to add the starter scaffold.

For GitHub Copilot CLI, see the [native plugin and workspace seeding
options](../docs/GUIDE.md#using-frontier-with-github-copilot-cli-and-the-agents-window).
Native plugin discovery is separate from Frontier runtime initialization.

### Duplicate Agents in the Picker

If a workspace contains Frontier definitions in `.github/agents` while the
extension also contributes its bundled definitions, both sources can appear.
Renamed workspace agents and older bundled names are distinct picker entries,
not two installed copies of the extension.

Choose one agent source per workspace:

- Keep `frontier.useBundledAgents` enabled (the default) in projects without
  their own Frontier definitions.
- Set `frontier.useBundledAgents` to `false` in workspace settings when using
  local Frontier definitions. Keep `.github/agents` enabled in
  `chat.agentFilesLocations` for hosts that honor that setting.

Reload the VS Code window and start a new agent session after switching sources.
Existing sessions can retain their earlier customization snapshot. Disabling
bundled agents does not disable Frontier's skills, instructions, prompts,
commands, sidebars, or runtime. No agent file needs to be deleted.

This source repository selects local definitions; an installed release retains
the default bundled behavior in other workspaces.

When renaming a local agent, update the exact name used by its collaborators,
handoff targets, and prompt-file `agent:` fields too. The display name is also
the lookup identity for those references.

### Optional Remote Integration

If you want GitHub or Azure DevOps issue and workflow operations, run:

```text
Frontier: Add Remote Adapter
```

You can also start repo-adapter setup in chat with:

- `@frontier add remote adapter`
- `@frontier connect github`
- `@frontier connect ado`
- `@frontier use local`

The extension now keeps repo-adapter setup conversational. Non-secret values are collected in chat, pending setup survives between turns, and the chat UI offers follow-up actions to continue or cancel the flow.

Stay on local runtime only when you want repo-local planning, implementation, and review without remote backlog integration.

### Workspace LLM Adapter Setup

If you want to switch the workspace away from the default Copilot-backed path, run:

```text
Frontier: Add LLM Adapter
```

You can also start LLM setup in chat with:

- `@frontier switch llm`
- `@frontier connect claude`
- `@frontier connect claude local`
- `@frontier connect openai`
- `@frontier use copilot`

The extension now keeps LLM setup conversational. Non-secret values are collected in chat, pending setup survives between turns, and secret-bearing steps use VS Code's secure password prompt instead of asking you to paste keys into the chat transcript.

Available workspace LLM adapters include GitHub Copilot, Claude Subscription, Claude Code + LiteLLM + Ollama, Claude API, and OpenAI API. The local Claude option keeps `claude-code` as the execution transport while injecting Anthropic-compatible LiteLLM gateway settings and pinning the runner to the configured local coding model.

### Use Frontier in the Agents Window

VS Code's [Agents Window](https://code.visualstudio.com/docs/copilot/agents/agents-window) (Preview) lets supported chat participants run as first-class agents. Frontier opts in **per user**, not per workspace, because the underlying VS Code setting (`extensions.supportAgentsWindow`) lives in your user `settings.json`.

You have three ways to enable it:

1. **Automatic prompt (recommended).** The first time you install Frontier -- and again after each major-version upgrade -- the extension shows a one-time information message offering to enable Frontier in the Agents Window. Choose **Enable in Agents Window**, then reload the window when prompted. Choose **Don't ask again** to silence the prompt permanently.
2. **Manual command.** Run **Frontier: Enable in Agents Window** from the Command Palette at any time. The command is idempotent and preserves any other entries already in `extensions.supportAgentsWindow`.
3. **Power users.** Add the following to your user `settings.json` directly:

   ```jsonc
   "extensions.supportAgentsWindow": {
     "jnPiyush.agentx": true
   }
   ```

After enabling, reload the VS Code window. Frontier will appear in the Agents Window agent picker alongside other opted-in extensions. To opt back out, remove the `jnPiyush.agentx` entry (or set it to `false`) in user `settings.json` and reload.

## Build Software With Frontier

With a trusted workspace open, you can use Frontier inside VS Code to move an app from planning through review.

<img src="resources/diagrams/delivery-flow.png" width="320" alt="Install the extension, open a workspace, initialize the local runtime, select a role or orchestrator, execute work, review, and capture learnings.">

[Editable Mermaid source](resources/diagrams/delivery-flow.mmd)

### Recommended Flow

In VS Code, select the role in chat first, then send a prompt for that role. For example, if you are building a simple task-tracker app for small teams:

| Step | Role | What To Do | Sample Prompt |
|:-----|:-----|:-----------|:--------------|
| **1. Define the product** | **Product Manager** | Create the product scope, goals, and acceptance criteria | `Create a PRD for a task-tracker app for small teams with email login, task CRUD, due dates, and a dashboard for overdue work.` |
| **2. Shape the UX** | **UX Designer** | Turn the PRD into user flows and prototype-ready screens | `Create the user flow and prototype plan for the task-tracker app, covering sign-in, task creation, task filtering, and dashboard views.` |
| **3. Design the architecture** | **Architect** | Define the technical approach and key tradeoffs | `Create an ADR and tech spec for the task-tracker app using a web frontend, backend API, persistence, and role-based access.` |
| **4. Implement the app** | **Engineer** | Build the code and tests from the approved artifacts | `Implement the task-tracker app from the PRD and spec, including authentication, task CRUD APIs, dashboard data, and automated tests.` |
| **5. Review the result** | **Reviewer** | Check correctness, risk, and missing coverage before sign-off | `Review the task-tracker implementation for correctness, security, regressions, and missing tests.` |
| **6. Preserve the learning** | **Frontier Orchestration FDE** | Capture reusable guidance from the work you just completed | `Create a learning capture for the task-tracker delivery workflow and major implementation lessons.` |

If you want one orchestrated session instead of switching roles manually, select **Frontier Orchestration FDE** and use one prompt such as:

```text
Build a task-tracker app for small teams. Start by creating the PRD, then produce UX and architecture guidance, implement the app, review it, and capture reusable learnings.
```

### Typical Chat Prompts

```text
[Product Manager selected] Create a PRD for a task-tracker app for small teams
[UX Designer selected] Create the primary flows and screen plan for the task-tracker app
[Architect selected] Create an ADR and implementation spec for the task-tracker app
[Engineer selected] Implement the task-tracker app and its tests from the approved artifacts
[Reviewer selected] Review the task-tracker app implementation before sign-off
[Frontier Orchestration FDE selected] Create a learning capture
```

### When To Use Which Mode

- Use **Frontier Orchestration FDE** when you want end-to-end orchestration in one session.
- Use a specialist role such as **Product Manager**, **Architect**, **Engineer**, or **Reviewer** when you want tighter control over one phase.
- Use the Command Palette and sidebars when you want a more guided workflow inside VS Code.

## Compound Loop In The IDE

Frontier exposes the compound-engineering loop directly in VS Code instead of leaving it implicit in docs alone.

### Test Suites After the Loop

From 9.6.2, loop iterations and code reviews use non-test
verification and inspect authored tests without running suites. After a
successful **Loop: Complete**, Frontier asks whether to run the test suite.
**Run Test Task** uses your configured VS Code test task; **Not Now** or
dismissal runs nothing. A started task is not reported as passed.

Terminal/MCP completion returns the same question for the assistant to ask
through its user-input tool. Missing passing-test counts do not block a loop,
including legacy integer baselines; supplied malformed/regressed counts still
fail. CI and mandatory release checks remain separate.

The current source also provides CLI-only `frontier loop verify` to record
`passed`, `failed` or `declined` outcomes. It does not automatically capture a
VS Code test task's result. Keep the actual log for a pass/failure, and preserve
needed records before the next `loop start` resets them. See
[loop operations](../docs/guides/LOOP-OPERATIONS.md#recording-post-loop-verification)
and the [source feature inventory](../docs/FEATURES.md) for availability.

### Lint Findings and Cleanup

Loops and reviews report cosmetic lint/style findings as
LOW advisories. They are not local completion requirements, and Frontier asks
for explicit approval before formatting, import cleanup or other cosmetic
fixes. No answer or a decline leaves them unchanged.

Use `frontier scrub -Path <changed-area> -Advisory` for a read-only report.
Build/type failures and verified defects keep their real severity. Independent
CI, commit and production gates retain their existing behavior.

### Chat Entry Points

- `@frontier brainstorm <topic>` to start planning from ranked prior learnings
- `@frontier learnings planning` and `@frontier learnings review <topic>` to inspect curated guidance
- `@frontier compound` to view the current compound loop state
- `@frontier create learning capture` to scaffold a durable learning artifact for the active issue context
- `@frontier review findings` and `@frontier agent-native review` to inspect review-time follow-up surfaces

### Sidebar And Command Palette

- Mission Control sidebar: needs you, the journey from task to sign-off, one next step (Prepare in terminal or Copy; nothing runs by itself), the quality loop meter and open work; `Frontier: Open Mission Control` opens the dashboard
- Command palette: `Brainstorm`, `Planning learnings`, `Review learnings`, `Compound loop`, `Create learning capture`, `Agent-native review`, `Review findings`, `AI Evaluation Status` under the `Frontier:` prefix

---

## Mission Control

The Frontier activity bar holds one view, **Mission Control**. Its dashboard (`Frontier: Open Mission Control`, or the expand button) has six pages:

| Page | Contents |
|:-----|:---------|
| **Overview** | Review pending decisions, the current step, plan and quality loop. Select an open, blocked, in-progress or in-review count to see the matching issues. |
| **Progress** | Inspect stages and checklist items, jump to plan lines, and search the issue board or list by number, title or description. Filter by state and status. Select an issue to see its source, description, checklist, parent and children. |
| **Requests** | Pick a local Copilot chat and request. Review the latest reply or update, skills read, subagents and the execution timeline. Filter calls by outcome or type. Expand the estimates for token usage and files read. |
| **Code graph** | Build the graphify map on demand in the Frontier state folder. Search all indexed symbols, files and groups. Select a node to see incoming and outgoing links, open its file, zoom or fit the map, and return to matches or all hubs. |
| **Skills & packs** | Review skills for the selected request and the displayed requests. Filter the skill and template library, add skills or agents and manage plugins. Review a plugin's id, version, SHA-256 and tools before installing it. |
| **Setup** | Workspace, version, mode, LLM adapter, MCP connections, Azure skills. |

Progress, Requests, Code graph and Skills & packs load on first visit. Refresh reads the visited pages again.

Requests lists the 12 most recently updated local chats, with 60 requests per page. Use Older and Newer to move through a chat. Each request shows up to 8,000 characters of the latest assistant text and its last 200 calls. The timeline uses recorded tool results, not raw tool arguments or command output. **No result** means the transcript did not confirm an outcome. Token counts are estimates, not billed usage.

The graph shows up to 120 nodes and 480 links at once. Searching the index can find nodes outside the current map. The graph is stored under `.frontier/state/graph/` or the private state root.

---

## Command Reference

### Workspace Setup

| Command | Description |
|:--------|:------------|
| Initialize Local Runtime | Prepare local runtime for the current workspace |
| Initialize Cursor | Configure Cursor commands, rules, native hooks and workspace-bound MCP |
| Enable in Agents Window | Opt Frontier into the VS Code Agents Window (Preview) for the current user |
| Add Remote Adapter | Connect GitHub or Azure DevOps for backlog integration |
| Add LLM Adapter | Switch the workspace LLM adapter (Copilot, Claude, OpenAI) |
| Add Plugin | Extend the workspace with additional capabilities |
| Add Skill | Add a production skill to the workspace |
| Add Agent | Add an agent definition to the workspace |

### Workflow

| Command | Description |
|:--------|:------------|
| Show Workflow Next Step | Show the recommended next action based on current checkpoint |
| Deepen Plan | Refine the current execution plan |
| Kick Off Review | Initiate the review phase |
| Show Workflow Steps | Display the full workflow step list for a role |
| Show Workflow Rollout Scorecard | View rollout readiness scores |
| Show Operator Enablement Checklist | View the operator enablement checklist |

### Quality Loop

| Command | Description |
|:--------|:------------|
| Loop: Start | Start a new quality loop iteration |
| Loop: Status | Check current loop state |
| Loop: Iterate | Record a loop iteration pass |
| Loop: Complete | Complete the reviewed loop, then offer the configured test task |
| Loop: Cancel | Cancel the active loop |
| Iterative Loop | Run the full iterative loop flow |

### Knowledge Compounding

| Command | Description |
|:--------|:------------|
| Show Brainstorm Guide | Start planning with ranked prior learnings |
| Show Planning Learnings | View ranked planning learnings |
| Show Review Learnings | View ranked review learnings |
| Show Knowledge Capture Guidance | View capture guidance for the current context |
| Show Compound Loop | Inspect the compound-engineering loop state |
| Create Learning Capture | Scaffold a durable learning artifact |
| Show Agent-Native Review | Run advisory agent-native review parity checks |
| Show Review Findings | Inspect durable review findings |
| Promote Review Finding | Promote a finding into a standard Frontier issue |

### AI Evaluation

| Command | Description |
|:--------|:------------|
| Show AI Evaluation Status | View AI evaluation contract and results |
| Scaffold AI Evaluation Contract | Create a new evaluation contract |
| Run AI Evaluation | Execute an evaluation run |

### Task Bundles & Parallel Delivery

| Command | Description |
|:--------|:------------|
| Show Task Bundles | View scoped task bundles |
| Create Task Bundle | Create a new task bundle |
| Resolve Task Bundle | Mark a task bundle as resolved |
| Promote Task Bundle | Promote a bundle to an issue |
| Show Bounded Parallel Runs | View active parallel delivery runs |
| Assess Bounded Parallel Delivery | Assess readiness for parallel delivery |
| Start Bounded Parallel Delivery | Launch a bounded parallel delivery slice |
| Reconcile Bounded Parallel Run | Reconcile a completed parallel run |

### Status & Diagnostics

| Command | Description |
|:--------|:------------|
| Show Agent Status | View agent states and active work |
| Check Dependencies | Check issue dependency blockers |
| Generate Weekly Digest | Generate a weekly status digest |
| Refresh Repository Context | Update the repository graph and show the orientation agents receive at session start |
| Show Issue Detail | View detailed issue information |
| Show Pending Clarification | Check for pending clarification requests |
| Check Environment | Validate the Frontier runtime environment |
| Refresh | Refresh all sidebar views |

---

## Chat Agents

The extension registers 26 declarative chat agents: 15 visible lifecycle agents
listed below and 11 hidden specialists that remain parent-invocable.

| Agent | Role | Use For |
|:------|:-----|:--------|
| **Frontier Orchestration FDE** | Autonomous orchestrator | End-to-end delivery in one session |
| **Product Manager** | PRD and backlog | Product scope, goals, stories |
| **UX Designer** | UX and prototypes | User flows, wireframes, HTML/CSS prototypes |
| **Architect** | Architecture | ADR, tech spec, tradeoff analysis |
| **Engineer** | Implementation | Code, tests, quality loop |
| **Reviewer** | Code review | Review, findings, approve/reject |
| **Auto-Fix Reviewer** | Review + fix | Review with safe auto-applied fixes |
| **DevOps** | CI/CD | Pipelines, deployment automation |
| **Data Scientist** | ML/AI | ML pipelines, evaluation, drift |
| **Tester** | Testing | Test suites, certification |
| **Fabric Engineer** | Data platform | Fabric Lakehouse, Warehouse, notebooks, pipelines, data quality |
| **Power Platform Builder** | Low-code solutions | Dataverse, apps, flows, Pages, PCF, Copilot Studio source |
| **Power BI Analyst** | Reports | Power BI, DAX, semantic models |
| **Consulting Research** | Research | Domain research, client materials |
| **Agile Coach** | Stories | Story creation, INVEST refinement |

---

## Recent Changes

Release history lives in the [changelog](https://github.com/jnPiyush/AgentX/blob/master/CHANGELOG.md).

---

## Learn More

- [Frontier Core Repository](https://github.com/jnPiyush/AgentX)
- [AGENTS.md & Routing Setup](https://github.com/jnPiyush/AgentX/blob/master/AGENTS.md)
- [Detailed Workflow Guide](https://github.com/jnPiyush/AgentX/blob/master/docs/WORKFLOW.md)
- [Full Setup Instructions](https://github.com/jnPiyush/AgentX/blob/master/docs/GUIDE.md)
