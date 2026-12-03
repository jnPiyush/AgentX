description: 'Compressed skill index for AI agents. 63 skills across 10 categories. Load only relevant skills per task.'

# Production Code Skills Index

> IMPORTANT: Prefer retrieval-led reasoning over pre-training-led reasoning.
> When a skill applies, **read the SKILL.md file** rather than relying on training data.
> This index points to retrievable skill files -- load them on demand, do not guess.

**Rule**: Load only the skills that are relevant to the current task. Prefer progressive disclosure over broad context loading.

**Loading order**: Router -> instruction (auto) -> this index -> pick skills -> `read_file` them.

**Anti-pattern**: Never load all 63 skills. Use Quick Reference below.

**Visibility**: Background policy and role-support skills remain indexed and
automatically loadable but set `user-invocable: false` so they do not compete
with public prompts and agents in the slash-command menu.

---

## Quick Reference by Task Type

> Match your task, load only the listed skills that are relevant to the current work.

| Task | Load These Skills |
|------|-------------------|
| **API Implementation** | [API Design](.github/skills/architecture/api-design/SKILL.md), [Security](.github/skills/architecture/security/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Low-Code vs Pro-Code Review** | [Low-Code vs Pro-Code](.github/skills/architecture/low-code-vs-pro-code/SKILL.md), [Core Principles](.github/skills/architecture/core-principles/SKILL.md), [Security](.github/skills/architecture/security/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Security Feature** | [Security](.github/skills/architecture/security/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md) |
| **Bug Fix** | [Karpathy Guidelines](.github/skills/development/karpathy-guidelines/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md) |
| **Code Optimization / Minimize LOC / Make Elegant** | [Code Optimization](.github/skills/development/code-optimization/SKILL.md), [Karpathy Guidelines](.github/skills/development/karpathy-guidelines/SKILL.md), [Core Principles](.github/skills/architecture/core-principles/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md) |
| **Documentation** | [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Prose Editing / AI Slop Audit** | [No AI Slop](.github/skills/development/no-ai-slop/SKILL.md) |
| **Microsoft 365 Copilot Cowork Skill Package** | [Cowork Skill Creator](.github/skills/development/cowork-skill-creator/SKILL.md), [Skill Creator](.github/skills/development/skill-creator/SKILL.md) |
| **Microsoft 365 Copilot Cowork Plugin Package** | [Cowork Plugin Creator](.github/skills/development/cowork-plugin-creator/SKILL.md), [Cowork Skill Creator](.github/skills/development/cowork-skill-creator/SKILL.md) |
| **Cost Estimation / "what will this cost to run"** | [Cost Analysis](.github/skills/architecture/cost-analysis/SKILL.md), [Infra Governance](.github/skills/architecture/infra-governance/SKILL.md) |
| **IaC Review / Infra Policy Gate** | [Infra Governance](.github/skills/architecture/infra-governance/SKILL.md), [Security](.github/skills/architecture/security/SKILL.md) |
| **Prototype Topology / Resource Naming** | [Infra Governance](.github/skills/architecture/infra-governance/SKILL.md), [Cost Analysis](.github/skills/architecture/cost-analysis/SKILL.md) |
| **DevOps / CI/CD** | [YAML Pipelines](.github/skills/operations/yaml-pipelines/SKILL.md) |
| **Code Review** | [Code Review](.github/skills/development/code-review/SKILL.md), [Karpathy Guidelines](.github/skills/development/karpathy-guidelines/SKILL.md), [Security](.github/skills/architecture/security/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md) |
| **AI Agent Development** | [AI Agent Dev](.github/skills/ai-systems/ai-agent-development/SKILL.md), [Cognitive Arch](.github/skills/ai-systems/cognitive-architecture/SKILL.md), [MCP Server](.github/skills/ai-systems/mcp-server-development/SKILL.md) |
| **MCP Apps / Interactive UI** | [MCP Apps](.github/skills/ai-systems/mcp-apps-development/SKILL.md), [MCP Server](.github/skills/ai-systems/mcp-server-development/SKILL.md), [Frontend/UI](.github/skills/design/frontend-ui/SKILL.md) |
| **Iterative / Quality Loop** | [Iterative Loop](.github/skills/development/iterative-loop/SKILL.md), [Karpathy Guidelines](.github/skills/development/karpathy-guidelines/SKILL.md), [Testing](.github/skills/development/testing/SKILL.md), [Code Review](.github/skills/development/code-review/SKILL.md) |
| **Stalled / Repeat-Failure Debugging** | [Systematic Debugging](.github/skills/development/systematic-debugging/SKILL.md), [Karpathy Guidelines](.github/skills/development/karpathy-guidelines/SKILL.md) |
| **Subagent Retrieval / Scoped Reads** | [Iterative Retrieval](.github/skills/ai-systems/iterative-retrieval/SKILL.md), [Token Optimizer](.github/skills/development/token-optimizer/SKILL.md) |
| **Token Budget / Context** | [Token Optimizer](.github/skills/development/token-optimizer/SKILL.md) |
| **Azure AI Foundry Agent** | [Azure Foundry](.github/skills/ai-systems/azure-foundry/SKILL.md), [AI Agent Dev](.github/skills/ai-systems/ai-agent-development/SKILL.md). For operational workflows (create, deploy, trace), install companion: GitHub Copilot for Azure |
| **Reasoning Model Tasks** | [Reasoning Models](.github/skills/ai-systems/reasoning-models/SKILL.md) |
| **AI Safety / Red Team** | [AI Safety](.github/skills/ai-systems/ai-safety-and-red-teaming/SKILL.md) |
| **Agent Memory** | [Agent Memory](.github/skills/ai-systems/agent-memory-systems/SKILL.md), [Cognitive Arch](.github/skills/ai-systems/cognitive-architecture/SKILL.md) |
| **Foundry SDK Implementation** | [Foundry SDK](.github/skills/ai-systems/foundry-sdk/SKILL.md), [Azure Foundry](.github/skills/ai-systems/azure-foundry/SKILL.md), [AI Agent Dev](.github/skills/ai-systems/ai-agent-development/SKILL.md) |
| **Fabric / Data** | [Fabric Analytics](.github/skills/data/fabric-analytics/SKILL.md), [Data Agent](.github/skills/data/fabric-data-agent/SKILL.md) or [Forecasting](.github/skills/data/fabric-forecasting/SKILL.md) |
| **Power BI Report / Dashboard** | [Power BI](.github/skills/data/powerbi/SKILL.md), [Fabric Analytics](.github/skills/data/fabric-analytics/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **UX/UI Design** | [Design System Reasoning](.github/skills/design/design-system-reasoning/SKILL.md), [UX/UI Design](.github/skills/design/ux-ui-design/SKILL.md), [Prototype Craft](.github/skills/design/prototype-craft/SKILL.md), [Frontend/UI](.github/skills/design/frontend-ui/SKILL.md) |
| **Design Language for a Target App** | [Impeccable Integration](.github/skills/design/impeccable-integration/SKILL.md), [Design System Reasoning](.github/skills/design/design-system-reasoning/SKILL.md), [Anti-Slop](.github/skills/design/anti-slop/SKILL.md) |
| **UI Slop Prevention (before emitting any UI)** | [Impeccable Integration](.github/skills/design/impeccable-integration/SKILL.md), [Anti-Slop](.github/skills/design/anti-slop/SKILL.md), [Prototype Audit](.github/skills/design/prototype-audit/SKILL.md), [Prototype Craft](.github/skills/design/prototype-craft/SKILL.md), [Design System Reasoning](.github/skills/design/design-system-reasoning/SKILL.md) |
| **UX Working Prototype** | [Design System Reasoning](.github/skills/design/design-system-reasoning/SKILL.md), [UX/UI Design](.github/skills/design/ux-ui-design/SKILL.md), [Prototype Craft](.github/skills/design/prototype-craft/SKILL.md), [Working Prototype App](.github/skills/design/working-prototype-app/SKILL.md) |
| **UX Prototype Validation (a11y, axe, WCAG)** | [Prototype Audit](.github/skills/design/prototype-audit/SKILL.md), [Prototype Craft](.github/skills/design/prototype-craft/SKILL.md) |
| **UX Usability Heuristic Eval** | [Usability Heuristics](.github/skills/design/usability-heuristics/SKILL.md), [Prototype Audit](.github/skills/design/prototype-audit/SKILL.md) |
| **Oil & Gas Advisory** | [Oil & Gas](.github/skills/domain/oil-and-gas/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Financial Services Advisory** | [Financial Services](.github/skills/domain/financial-services/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Audit & Assurance Advisory** | [Audit & Assurance](.github/skills/domain/audit-assurance/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Tax Advisory** | [Tax](.github/skills/domain/tax/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |
| **Legal Advisory** | [Legal](.github/skills/domain/legal/SKILL.md), [Documentation](.github/skills/development/documentation/SKILL.md) |

---

## Skills Directory (63 skills -- pipe-delimited)

> Format: `category|skill|path|keywords`
> Read the SKILL.md at the path when the task matches keywords.

```
arch|core-principles|.github/skills/architecture/core-principles/SKILL.md|SOLID,DRY,KISS,patterns,structure
arch|security|.github/skills/architecture/security/SKILL.md|validation,SQL-injection,auth,secrets,OWASP
arch|api-design|.github/skills/architecture/api-design/SKILL.md|REST,versioning,rate-limiting,OpenAPI
arch|cost-analysis|.github/skills/architecture/cost-analysis/SKILL.md|cost,estimate,pricing,idle-vs-active,load-envelope,run-rate,ADR-cost-column,budget
arch|infra-governance|.github/skills/architecture/infra-governance/SKILL.md|IaC-policy,capability-invariant,companion-resource,naming-resolver,workload-topology,terraform,bicep,governance-gate
arch|low-code-vs-pro-code|.github/skills/architecture/low-code-vs-pro-code/SKILL.md|low-code,no-code,pro-code,Copilot-Studio,Power-Platform,Power-Apps,Power-Automate,Logic-Apps,citizen-developer,platform-selection,hybrid,Foundry,Agent-Framework
dev|testing|.github/skills/development/testing/SKILL.md|unit,integration,e2e,coverage-80%,pyramid-70/20/10
dev|documentation|.github/skills/development/documentation/SKILL.md|XML-docs,README,API-docs
dev|code-review|.github/skills/development/code-review/SKILL.md|checklists,automated-checks,compliance
dev|iterative-loop|.github/skills/development/iterative-loop/SKILL.md|quality-loop,refinement,completion-criteria
dev|skill-creator|.github/skills/development/skill-creator/SKILL.md|scaffold,validate,maintain-skills
dev|cowork-skill-creator|.github/skills/development/cowork-skill-creator/SKILL.md|Microsoft-365-Copilot,Cowork,co-work,coworker-skill,SKILL.md,zip,package
dev|cowork-plugin-creator|.github/skills/development/cowork-plugin-creator/SKILL.md|Microsoft-365-Copilot,Cowork,plugin,manifest.json,agentSkills,agentConnectors,MCP,app-package
dev|scrub|.github/skills/development/scrub/SKILL.md|comment-rot,obvious-restate,ai-filler,stale-byline,generic-gradient,empty-catch,presentation-cleanup
dev|token-optimizer|.github/skills/development/token-optimizer/SKILL.md|token-budget,context-window,file-limits,progressive-disclosure
dev|code-optimization|.github/skills/development/code-optimization/SKILL.md|minimal-code,elegant,reduce-LOC,cyclomatic-complexity,compress,simplify,draft-optimize-verify,anti-code-golf
dev|karpathy-guidelines|.github/skills/development/karpathy-guidelines/SKILL.md|think-before-coding,simplicity,surgical-changes,goal-driven,LLM-pitfalls,assumptions
dev|no-ai-slop|.github/skills/development/no-ai-slop/SKILL.md|prose-editing,AI-slop,voice-preservation,writing-audit,formulaic-writing,detect
dev|systematic-debugging|.github/skills/development/systematic-debugging/SKILL.md|debugging,root-cause,hypothesis-testing,stalled-fixes,three-failed-fixes,architecture-question,bug-investigation
ops|yaml-pipelines|.github/skills/operations/yaml-pipelines/SKILL.md|Azure-Pipelines,GitLab-CI,templates
data|fabric-analytics|.github/skills/data/fabric-analytics/SKILL.md|Lakehouse,Warehouse,Spark,OneLake
data|fabric-data-agent|.github/skills/data/fabric-data-agent/SKILL.md|NL-to-SQL,conversational-agents
data|fabric-forecast|.github/skills/data/fabric-forecasting/SKILL.md|time-series,LightGBM,Prophet
data|powerbi|.github/skills/data/powerbi/SKILL.md|Power-BI,DAX,semantic-model,star-schema,DirectLake,Power-Query,M,RLS,PBIP,report,dashboard
ai|ai-agent-dev|.github/skills/ai-systems/ai-agent-development/SKILL.md|Foundry,Agent-Framework,tracing
ai|foundry-sdk|.github/skills/ai-systems/foundry-sdk/SKILL.md|Foundry-SDK,azure-ai-projects,AIProjectClient,agents,evals,datasets,indexes
ai|cognitive-arch|.github/skills/ai-systems/cognitive-architecture/SKILL.md|RAG,memory-systems,vector-search
ai|mcp-server|.github/skills/ai-systems/mcp-server-development/SKILL.md|MCP-protocol,tools,resources,stdio/SSE
ai|mcp-apps|.github/skills/ai-systems/mcp-apps-development/SKILL.md|MCP-Apps,ext-apps,interactive-UI,View,Host,iframe,registerAppTool
ai|azure-foundry|.github/skills/ai-systems/azure-foundry/SKILL.md|Foundry,agent-lifecycle,model-selection,tracing,guardrails,deployment
ai|reasoning-models|.github/skills/ai-systems/reasoning-models/SKILL.md|o-series,o3,GPT-5-thinking,extended-thinking,DeepSeek-R1,Gemini-Thinking,reasoning_effort,planner-executor
ai|ai-safety|.github/skills/ai-systems/ai-safety-and-red-teaming/SKILL.md|prompt-injection,indirect-injection,jailbreak,LlamaGuard,ShieldGemma,Prompt-Shields,PyRIT,Garak,promptfoo,OWASP-LLM
ai|agent-memory|.github/skills/ai-systems/agent-memory-systems/SKILL.md|mem0,Zep,Letta,MemGPT,LangMem,episodic,semantic,procedural,consolidation,personalization
ai|iterative-retrieval|.github/skills/ai-systems/iterative-retrieval/SKILL.md|subagent,scoped-reads,progressive-context,citation
design|design-system-reasoning|.github/skills/design/design-system-reasoning/SKILL.md|design-system,art-direction,tokens,visual-language,anti-patterns,ui-direction,theme-presets,scaffold-theme
design|anti-slop|.github/skills/design/anti-slop/SKILL.md|anti-slop,AI-slop,purple-gradients,honest-placeholders,forbidden-tells,T1-T10,placeholder-policy
design|impeccable-integration|.github/skills/design/impeccable-integration/SKILL.md|impeccable,design-language,DESIGN.md,PRODUCT.md,detector,59-rules,slop-detection,three-state-gate,DEGRADED,waivers
design|ux-ui|.github/skills/design/ux-ui-design/SKILL.md|wireframes,user-flows,HTML/CSS,a11y
design|prototype-craft|.github/skills/design/prototype-craft/SKILL.md|visual-polish,color-palette,typography,CSS-craft,Tailwind,transitions,elevation,animation-recipes,framer-motion
design|frontend-ui|.github/skills/design/frontend-ui/SKILL.md|HTML5,CSS3,Tailwind,responsive,BEM
design|working-prototype-app|.github/skills/design/working-prototype-app/SKILL.md|Vite,React,Tailwind,Framer-Motion,Lucide,routing,localStorage,data-driven,SPA-prototype
design|prototype-audit|.github/skills/design/prototype-audit/SKILL.md|8-pass-audit,self-healing,axe,Lighthouse,responsive-check,routes,build-hygiene,heuristics,visual-regression,auto-fix
design|usability-heuristics|.github/skills/design/usability-heuristics/SKILL.md|Nielsen-10,heuristic-evaluation,severity-rubric,cognitive-walkthrough,H1-H10,S0-S4
domain|oil-and-gas|.github/skills/domain/oil-and-gas/SKILL.md|upstream,midstream,downstream,E&P,drilling,refining,LNG,ESG,OPEC,reserves
domain|financial-services|.github/skills/domain/financial-services/SKILL.md|banking,insurance,capital-markets,wealth,NIM,CET1,Basel,fintech,payments
domain|audit-assurance|.github/skills/domain/audit-assurance/SKILL.md|audit,assurance,PCAOB,SOX,COSO,internal-audit,SOC,ICFR,ESG-assurance
domain|tax|.github/skills/domain/tax/SKILL.md|corporate-tax,transfer-pricing,BEPS,Pillar-Two,VAT,SALT,ETR,provision,ASC-740
domain|legal|.github/skills/domain/legal/SKILL.md|litigation,corporate-law,IP,employment,CLM,e-discovery,GDPR,compliance,contracts
product|prd|.github/skills/product/prd/SKILL.md|PRD,requirements,product-manager,user-stories,acceptance-criteria,non-goals,requirements-quality,vague-vs-concrete,AI-contract
diagrams|diagram-as-code|.github/skills/diagrams/diagram-as-code/SKILL.md|diagrams,mermaid,plantuml,c4,structurizr,graphviz,drawio,swimlane,cross-functional,BPMN,visio,vsdx,sequence,state,ER,architecture
```

---

## Skill Structure

Path: `.github/skills/{category}/{skill-name}/SKILL.md` (<5K tokens each)
Optional: `scripts/*.ps1` (automation), `references/*.md` (extended docs), `assets/` (templates)

Key scripts: `check-coverage.ps1` (Testing), `scan-security.ps1` (Security), `scan-secrets.ps1` (Security), `init-skill.ps1` (Skill Creator), `scaffold-cognitive.py` (Cognitive Arch), `token-counter.ps1` (Token Optimizer), `score-skill.ps1` (Skill Creator), `score-output.ps1` (Quality Loop)

---

## Critical Rules (Embedded -- No Skill Load Needed)

These rules are always active. They are embedded here so agents never skip them.

### Security
- Validate/sanitize ALL inputs
- Parameterize SQL (NEVER concatenate)
- Secrets in env vars/Key Vault (NEVER hardcode)
- Auth + authz on all endpoints
- HTTPS everywhere in production
- Command allowlist: `.github/security/allowed-commands.json`
- Blocked: `rm -rf`, `git reset --hard`, `git push --force`, `DROP DATABASE/TABLE`, `TRUNCATE`

### Testing
- 80%+ code coverage required
- Pyramid: 70% unit, 20% integration, 10% e2e
- No compiler warnings or linter errors
- Code reviews before merge

### Error Handling
- Catch specific exceptions (never bare `catch` or `except:`)
- Log with context (agent, issue, operation)
- Retry with exponential backoff for transient failures
- Fail fast on invalid input at boundaries

### Operations
- Structured logging with correlation IDs
- Health checks (liveness + readiness)
- Graceful shutdown (30s drain)
- CI/CD with automated tests
- Rollback strategy documented

---

## Workflow Chains (pipe-delimited)

> Format: `scenario|skill1->skill2->...` Load only the skills needed for the active phase.

```
Design System|design-system-reasoning->ux-ui->prototype-craft->frontend-ui
Prototype Build|impeccable-integration->design-system-reasoning->ux-ui->prototype-craft->working-prototype-app->prototype-audit
Prototype Validation|prototype-audit->usability-heuristics
Heuristic Eval|usability-heuristics->prototype-audit
REST API|api-design->security->testing->code-review
Microservice|core-principles->api-design->testing->code-review
Full Feature|ux-ui->core-principles->api-design->security->testing
CI/CD|yaml-pipelines
Cost-Aware Architecture|cost-analysis->infra-governance->core-principles->documentation
IaC Governance Gate|infra-governance->security->code-review
Prototype Topology Selection|infra-governance->cost-analysis->api-design->testing
Fabric ETL|fabric-analytics->testing->code-review
Fabric Agent|fabric-analytics->fabric-data-agent->code-review
Forecasting|fabric-analytics->fabric-forecast->testing->code-review
Power BI Report|powerbi->fabric-analytics->documentation->code-review
Power BI Dashboard|powerbi->code-review
AI Agent|ai-agent-dev->testing->code-review
Reasoning Model Task|reasoning-models->code-review
AI Safety / Red Team|ai-safety->code-review
Agent Memory System|agent-memory->cognitive-arch->testing
Foundry SDK App|foundry-sdk->azure-foundry->ai-agent-dev->code-review
MCP Server|mcp-server->testing->code-review
Code Optimization|scrub->code-optimization->testing->code-review
New Skill|skill-creator->documentation->testing->code-review
General Prose Edit|no-ai-slop
Security Audit|security->testing->code-review
Oil & Gas Brief|oil-and-gas->documentation
Financial Services Brief|financial-services->documentation
Audit Engagement Prep|audit-assurance->documentation
Tax Advisory Brief|tax->documentation
Legal Research Brief|legal->documentation
```

**Checkpoint**: For chains with 5+ skills, commit + test at each skill boundary.

---

**See Also**: [AGENTS.md](AGENTS.md) | [agentskills.io](https://agentskills.io/specification) | 63 skills (arch:6, dev:13, ops:1, data:4, ai:10, design:9, domain:5, product:1, diagrams:1, low-code:13)

