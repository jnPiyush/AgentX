---
title: Frontier feature list
description: Source inventory of Frontier agents, workflows, context, quality controls, integrations and optional capabilities.
---

## Snapshot

Frontier is a repository-aware AI engineering platform for planning, designing,
implementing, reviewing and delivering software.

Release metadata and contribution counts were checked on **2026-11-30** for
the **9.9.0** manual-publication candidate, based on source commit
[`f9da12f5`](https://github.com/jnPiyush/AgentX/commit/f9da12f59120485ced5d42efb16e78f54d3eddd4).
This is a source inventory, not a fresh end-to-end certification or a claim
that every feature is present in an already installed Marketplace package.
See the [release guide](guides/RELEASE-9.9.0.md) for known issues and checks.

| Component | Count |
| --- | ---: |
| Specialized agents | 26 |
| User-facing agent roles | 15 |
| Internal specialists | 11 |
| Skills | 63 |
| VS Code commands | 53 |
| MCP tools | 29 |

### 9.9.0 additions

- Data-only offering plugin packages with a global store, manifest validation,
  digest approval, lifecycle management and prompt routing.
- Plugin engine: `frontier plugin activate` turns a request into the matching
  plugin's execution contract (lead agent, workflow steps, skills, templates and
  rubric), injected automatically into `frontier run`; `frontier plugin evaluate`
  scores deliverables against the plugin rubric. Reference plugin:
  `examples/plugins/modernization-offering`.
- Plugin skill and deliverable-template integration.
- Session provenance, configured templates, skill-loadout budgeting and
  context-load reporting through native CLI and MCP surfaces.
- Module/prototype scrub guards and recorded loop-recovery advice.
- Mission Control webview, the modular CLI and durable task records.

## 1. Specialized AI engineering agents

- Fifteen user-facing roles: Orchestrator, Product Manager, UX Designer,
  Architect, Engineer, Reviewer, Auto-Fix Reviewer, DevOps, Data Scientist,
  Tester, Fabric Engineer, Power Platform Builder, Power BI Analyst,
  Consulting Research and Agile Coach.
- Eleven internal specialists for GitHub/Azure DevOps operations, architecture
  and functional review, prompts, evaluation, observability, RAG, diagrams and
  prototype audits.
- Defined responsibilities, output contracts and tool boundaries for each role.

## 2. End-to-end development workflows

- Product requirements, roadmaps, stories and acceptance criteria.
- Architecture decisions, technical specifications and diagrams.
- UX flows, accessible prototypes and design specifications.
- Implementation, regression-test authoring, review and delivery preparation.
- Structured handoffs between specialists.
- End-to-end orchestration or focused work with an individual role.

## 3. Guided collaboration with the user

- Clarification when uncertainty affects scope or implementation.
- High-level plans for user review and approval.
- Approval bound to a specific plan version and content hash.
- Milestone progress reporting.
- Durable pending questions and approvals.
- Session continuation, cancellation and recovery.
- Final sub-agent clarification guidance is no longer truncated at 600
  characters; normal context and model limits still apply.

## 4. Automatic workspace setup

- Ordinary extension use without mandatory per-repository initialization.
- Private, workspace-isolated state created on first use.
- Multi-root workspace selection and workspace-scoped credentials.
- No automatic repository scanning or scaffolding during passive activation.
- Optional **Initialize Repository Support** for portable CLI launchers and
  team-visible configuration.
- Recovery tooling for interrupted workspace-state operations.

## 5. Repository graph and context retrieval

- Local repository indexing with file, symbol and relationship metadata.
- AST-based parsing for supported languages.
- Symbol and keyword retrieval with bounded graph expansion.
- Subsystem summaries and repository navigation.
- Live source evidence with freshness and containment checks.
- Bounded context sizes, token budgets and evidence deduplication.
- Incremental refresh and per-file parser failure isolation.

## 6. Quality-loop engineering

- Feature-level evaluation: one approved review per feature.
- Evidence-backed implementation and verification cycles.
- Independent review with structured findings and quality scoring.
- Blocking HIGH/MEDIUM correctness findings.
- Hash-bound review evidence and completion checks.
- Advisory hygiene scanning (`frontier scrub`) with separate cleanup consent.
- Test suites offered separately after loop completion, requiring approval.
- CLI-only post-loop test outcome records with archived log hashes and decision
  history. A declined rerun does not hide an earlier executed result. Records
  last until the next loop; see [loop operations](guides/LOOP-OPERATIONS.md#recording-post-loop-verification).

## 7. Loop-time optimization

- Batched, change-aware non-test preflight.
- Syntax, typechecking and test-registration inspection without executing tests.
- Safe reuse of successful checks with original timestamps and immutable
  receipts.
- Dependency and configuration invalidation, including package parsing modes.
- Factual review packets and impact-based follow-up prioritization.
- Reviewer file/diff capability diagnostics.
- Early boundary-review preparation for high-risk changes.
- Separate timing for implementation, verification, review, rework and waiting.

## 8. Persistent knowledge and learning

- Durable decisions, pitfalls and project conventions.
- Ranked learnings for planning and review.
- Learning-capture artifacts.
- Persistent review findings and promotion into backlog issues.
- Context compaction and session summaries for longer tasks.
- Learned patterns are staged outside discoverable skill folders.
  `frontier graduate publish <name>` makes a reviewed skill discoverable;
  existing staged or published skills are not overwritten.
- Skill loadouts budget each skill's measured full `SKILL.md` body by default
  and record its SHA-256 in the loadout receipt; `-Basis summary` keeps the
  older compact estimate. The token budget bounds the recommendation; it is not
  a host-enforced cap. Full bodies cost more than the old estimate, so the
  default 2,000-token budget admits fewer skills; raise `-MaxTokens` when a
  task needs more.

## 9. Task and backlog management

- Local filesystem-backed issues and work state.
- GitHub issues, pull requests and Projects integration.
- Azure DevOps work-item workflows.
- Dependency tracking and ready-work queues.
- Scoped task bundles.
- Durable task records (`frontier task`) that link a request, sessions, an
  issue and a loop across chats. Each record binds its plan file by SHA-256
  revision; editing the plan invalidates milestone acceptance until
  `reconcile`. Every mutation needs `-ExpectedRevision`, so stale writers fail
  instead of overwriting. `where` gives an advisory continue/new-task verdict.
  The MCP `frontier_task` tool is read-only (show, list, where). Acceptance is a
  sign-off record, not independent review.
- Bounded parallel-delivery assessment and reconciliation.
- Workflow next-step guidance, digests and Mission Control (sidebar and dashboard:
  what needs you, the journey from task to sign-off, one next step, the quality loop).

## 10. Models and execution options

- Configurable GitHub Copilot, Claude and OpenAI adapters.
- Claude Code integration and a configurable local gateway path using
  LiteLLM/Ollama.
- Workspace-scoped provider configuration and secure credential entry.
- Model Council workflows for comparing consequential decisions across models.
- Native execution by default.
- Experimental, opt-in HydraFusion for bounded candidate generation with
  isolation, budgets and explicit acceptance.
- Native usage journals append provider-reported token metadata and available
  timing as model responses arrive, including delegated calls in the parent
  journal. Prompt and response text are not written to the usage journal.

## 11. Editor, CLI and MCP integration

- VS Code extension and `@frontier` chat participant.
- Mission Control webview: one sidebar view and a six-page dashboard (Overview with the
  quality loop, Workflow, Telemetry, Visuals, Skills & packs, Setup). Workflow shows the
  request's stages with progress, each opening into its plan checklist tasks, plus the
  open backlog. Telemetry shows each chat request from the local Copilot transcript
  (estimated tokens); Visuals draws the graphify code graph; Skills & packs lists the
  skills used, installs plugins after a hash-confirmed review, and enables, disables or
  uninstalls them.
- Optional VS Code Agents Window integration.
- GitHub Copilot CLI and Claude Code commands.
- Cursor commands, rules, workspace-bound MCP and policy/context hooks.
- PowerShell runtime with Bash launchers.
- Structured MCP tools for compatible hosts.

## 12. Safety and execution controls

- Workspace trust and path-containment checks.
- Role-specific tool permissions and protected runtime/state paths.
- Plan-approval enforcement for Frontier-managed execution.
- Process deadlines, cancellation and bounded child execution.
- Secret handling and redaction controls.
- Candidate isolation and explicit promotion safeguards.
- Preservation of user-owned configuration and customized assets during
  upgrades.

These are application-level controls. They do not turn host-owned terminal
tools into an OS sandbox.

## 13. Domain and platform expertise

The skill and agent library supports work involving:

- AI agents, RAG, prompts, evaluation, memory and observability.
- Microsoft Fabric, Databricks, data engineering and Power BI.
- Power Platform, Dataverse, Power Apps, Power Automate and Copilot Studio.
- Azure, infrastructure as code, containers and CI/CD.
- UX, accessibility and browser-validation workflows.
- Financial services, audit, tax, legal, oil and gas, and corporate governance.

These are specialist engineering capabilities and guidance, not automatically
provisioned external services.

## 14. Extensibility and optional companions

- Add custom agents, skills and plugins.
- Reusable prompts and deliverable templates.
- Plugins for reading PDF, Word and PowerPoint documents.
- Markdown-to-Word and Markdown-to-PowerPoint conversion.
- Prototype publishing through supported hosting CLIs.
- Optional WhatsApp companion.
- Optional Microsoft Teams and GitHub App collaboration companion.

## Availability and verification

- External integrations require their own dependencies, credentials and setup.
- Source features may require rebuilding or updating the installed extension.
- Cursor repository integration still uses explicit repository-support and
  Cursor setup; automatic private state is the ordinary VS Code extension path.
- Provider and host capabilities determine available models, tools and
  execution modes. Skill instructions do not prove live end-to-end validation.
- This inventory is not a test report or a release-readiness certification.
  Review approval, test execution and production qualification remain separate.

### Implementation corrections included in this snapshot

The 2026-10-05 corrections address the implementation gaps found at `d1074854`;
they are included in the source snapshot above. See the
[acceptance map](execution/plans/EXEC-PLAN-feature-audit-fixes.md).

- Provider selection occurs before execution. An authentication failure does
  not silently transfer an approved plan to another provider.
- Native Anthropic requests and Claude Code processes have a 600-second
  deadline. Claude readiness checks use 30 seconds. Child execution has bounded
  output and terminates its owned process tree on interruption.
- Native commit, handoff and finish checks revalidate approved source inputs.
  Git diff checks execute fresh rather than reusing incomplete cache keys.
- Ready-work selection resolves dependencies outside the initial result page;
  missing or unreadable blockers cannot appear complete. Parallel closeout
  requires finished, unblocked units and renewed approval after unit replacement.
  A remote lookup failure stops the readiness command or watch run with an
  explicit error; resolve the reference or provider failure before restarting.
- Add Plugin prefers compatible sources bundled with the installed extension.
  Registry releases without verified artifacts have been withdrawn from the
  source catalog; no new plugin release is implied. Archive fallback remains
  available when bundled sources are absent.

## References

- [Product overview](../README.md)
- [Extension capabilities](../vscode-extension/README.md)
- [User guide](GUIDE.md)
- [Skill inventory](../Skills.md)
- [Repository-context guide](guides/REPOSITORY-CONTEXT.md)
