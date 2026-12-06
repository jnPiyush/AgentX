---
name: 'ADO Work Item Planning'
description: 'Reference specification for Azure DevOps work item planning files, templates, field definitions, and search protocols -- adapted for Frontier.'
applyTo: '**/.copilot-tracking/workitems/**'
---

# Azure DevOps Work Item Planning Specification

Workflow files consume this spec with:

```markdown
Follow all instructions from
#file:.github/instructions/ado/ado-wit-planning.instructions.md while executing
this workflow.
```

## Current ADO Execution Path

The Frontier work-item provider uses Microsoft's Azure DevOps MCP Server only.
`.frontier/config.json` keys: `organization` (name, `https://dev.azure.com/<org>`
or `https://<org>.visualstudio.com`), `project`, optional `adapters.ado.mcpCommand`
(launch command) and `adapters.ado.mcpTools` (tool-name overrides). Authenticate
per the server docs, typically `AZURE_DEVOPS_PAT`.

Default MCP tools: `wit_get_work_item`, `wit_create_work_item`,
`wit_update_work_item`, `wit_add_work_item_comment`, `wit_query_by_wiql`.

Outside the provider (PRs, pipelines, REST) use Azure CLI first, `az devops invoke`
only when no wrapper exists. Pass `--organization`, `--project` and
`--output json`.

| Need | Command |
|------|---------|
| WIQL search | `az boards query` |
| Get one item | `az boards work-item show --id` |
| Create | `az boards work-item create --title --type [--description] [--fields]` |
| Update fields, state, tags, comment | `az boards work-item update --id [--fields] [--state] [--discussion]` |
| Batch, relations, iterations, identities, comment or revision history | `az devops invoke` (REST) |
| PRs, builds | `az repos pr`, `az pipelines build`, else REST |

## Planning File Definitions and Directory Conventions

```
.copilot-tracking/workitems/<planning-type>/<artifact-normalized-name>/
  artifact-analysis.md   # human-readable analysis and recommendations
  work-items.md          # source of truth for planned operations
  handoff.md             # execution checklist
  planning-log.md        # operational and state log
```

`<planning-type>`: `discovery`, `prds`, `pr`, `sprint`, `triage`, `execution`,
`current-work`.

`<artifact-normalized-name>`: lower-case, spaces and punctuation to hyphens, no
extension; use the primary artifact when several are given. Example:
`docs/artifacts/prd/Customer Onboarding.md` -> `docs--customer-onboarding-prd`.

Every planning file starts with `<!-- markdownlint-disable-file -->` and
`<!-- markdown-table-prettify-ignore-start -->` and ends with
`<!-- markdown-table-prettify-ignore-end -->`.

## artifact-analysis.md

```markdown
# [Planning Type] Work Item Analysis - [Summarized Title]
* **Artifact(s)**: [e.g., docs/artifacts/prd/PRD-42.md]
* **Project**: [Project Name]
* **Area Path**: [(Optional)]
* **Iteration Path**: [(Optional)]

## Planned Work Items

### WI[Reference Number] - [Create|Update|No Change] - [Summarized Title]
* **Working Title**: [Single line]
* **Working Type**: [Supported Work Item Type]
* **Key Search Terms**: [Keyword groups]
* **Working Description**: [markdown block]
* **Working Acceptance Criteria**: [markdown list]
* **Found Work Item Field Values**: [Field]: [Value]
* **Suggested Work Item Field Values**: [Field]: [Value]

#### WI[Reference Number] - Related and Discovered Information
* [Requirements, key details, (optional) related codebase]

## Notes
* [(Optional)]
```

## work-items.md

Capture `System.State` for every referenced item and highlight `Resolved` ones.
When a `Resolved` User Story already satisfies a requirement, keep it as No Change
and add a `Related` link to it from any new story.

````markdown
# Work Items
* **Project**: [ADO project name]
* **Area Path**: [(Optional)]
* **Iteration Path**: [(Optional)]
* **Repository**: [(Optional)]

## WI[Reference Number] - [Action: Create|Update|No Change] - [Summarized Title]
[1-5 sentence explanation of change]

[(Optional) WI[Reference Number] - Similarity: [System.Id=Category]]

* WI[Reference Number] - [Single-line field]: [Value]

### WI[Reference Number] - [Multi-line field]
```[markdown|html]
[Multi-line value]
```

### WI[Reference Number] - Relationships
* WI[Reference Number] - [Link Type] - [Relation ID]: [Reason]
````

## planning-log.md

Living document, edited in place. When the workflow has phases, track each step's
status and update Previous Phase and Current Phase on every transition.

```markdown
# [Planning Type] - Work Item Planning Log
* **Project**: [ADO project name]
* **Repository**: [(Optional)]
* **Previous Phase**: [(Optional) Phase-N, N/A, Just Started]
* **Current Phase**: [Phase-N, N/A, Just Started]

## Status
[e.g., 1/20 docs reviewed, 2/5 ado wit searched]
**Summary**: [current activity]

## Discovered Artifacts and Related Files
* AT[Reference Number] [relative/path] - [Not Started|In-Progress|Complete] - [Processing|Related|N/A]

## Discovered ADO Work Items
* ADO-[ADO Work Item ID] - [Not Started|In-Progress|Complete] - [Processing|Related|N/A]

## Work Items
### **WI[Reference Number]** - [WorkItemType] - [In-Progress|Complete]
* WI[Reference Number] - Work Item Section (see artifact-analysis.md)
* Working Search Keywords: [Keywords]
* Related ADO Work Items - Similarity: [System.Id=Category (Rationale)]
* Suggested Action: [Create|Update|No Change]
```

## handoff.md

```markdown
# Work Item Handoff
* **Project**: [ADO project name]
* **Repository**: [(Optional)]

## Planning Files:
  * .copilot-tracking/workitems/<planning-type>/<artifact-normalized-name>/handoff.md
  * .copilot-tracking/workitems/<planning-type>/<artifact-normalized-name>/work-items.md
  * .copilot-tracking/workitems/<planning-type>/<artifact-normalized-name>/planning-log.md

## Summary
* Total Items: [N]
* Actions: create [N], update [N], no change [N]
* Types: [Work Item Type] [N]

## Work Items - work-items.md
* [ ] (Create) [(Optional) **Needs Review**] WI[Reference Number] [Work Item Type]
  * [(Optional) WI[Reference Number] Relationships]
  * [Summary]
* [ ] (Update) [(Optional) **Needs Review**] WI[Reference Number] [Work Item Type] - System.Id [ADO Work Item ID]
  * [(Optional) WI[Reference Number] Relationships]
  * [Summary]
* [ ] (No Change) WI[Reference Number] [Work Item Type] - System.Id [ADO Work Item ID]
  * [Summary]
```

List every item from work-items.md with a checkbox, Create first, then Update,
then No Change. Update Summary whenever Work Items changes.

## Work Item Fields

- Core: System.Id, System.WorkItemType, System.Title, System.State, System.Reason,
  System.Parent, System.AreaPath, System.IterationPath, System.TeamProject,
  System.Description, System.AssignedTo, System.CreatedBy, System.CreatedDate,
  System.ChangedBy, System.ChangedDate, System.CommentCount, System.Tags,
  System.BoardColumn, System.BoardColumnDone, System.BoardLane
- Microsoft.VSTS.Common.*: AcceptanceCriteria, Priority, StackRank, ValueArea,
  BusinessValue, Risk, Severity; Microsoft.VSTS.TCM.ReproSteps
- Microsoft.VSTS.Scheduling.*: StoryPoints, OriginalEstimate, RemainingWork,
  CompletedWork, Effort

| Type | Key fields (System.* / Microsoft.VSTS.*) |
|------|------------------------------------------|
| Epic | Title, Description, AreaPath, IterationPath, BusinessValue, ValueArea, Priority, Effort |
| Feature | Title, Description, AreaPath, IterationPath, ValueArea, BusinessValue, Priority |
| User Story | Title, Description, AcceptanceCriteria, StoryPoints, Priority, ValueArea |
| Bug | Title, ReproSteps, Severity, Priority, StackRank, ValueArea, AreaPath, IterationPath |
| Task | Title, Description, AssignedTo, RemainingWork, OriginalEstimate, CompletedWork |

Feature requires an Epic parent; User Story requires a Feature parent; Bug links
are optional.

## Search Keyword and Search Text Protocol

1. Keep an ordered list of keyword groups, each 1-4 terms (phrases allowed).
2. `searchText`: one group `(term1 OR "multi word")`; several
   `(group1) AND (group2)`.
3. Run a WIQL-backed Azure CLI search; review at most about 50 results.
4. Candidates: highlights match the planned item's core concepts, type is the
   same or one level above or below, not already linked.
5. For each candidate: `az boards work-item show`, compare title intent,
   description problem and acceptance criteria, assign a category, and record it
   in planning-log.md.

| Category | Meaning | Action |
|----------|---------|--------|
| Match | Same work item; both would duplicate effort | Update existing item |
| Similar | Consolidation may be appropriate | Review with user before deciding |
| Distinct | Minimal overlap | Create new item |
| Uncertain | Insufficient or conflicting signals | Request user guidance |

Ask the user when either item lacks a title or description, the found item lacks
acceptance criteria and differs in type, titles align but criteria diverge, types
differ by more than one level, domain terms need an expert, or the relationship
stays ambiguous.

## State Persistence Protocol

Update planning-log.md as you discover information. Before context
summarization, record working file paths and purposes, uncaptured findings,
reviewed and pending work item IDs, current phase and remaining steps, and open
search criteria. After summarization, list
`.copilot-tracking/workitems/<planning-type>/<artifact-normalized-name>/`, read
planning-log.md, tell the user you are rebuilding context from it with your next
steps, and ask to proceed.

## Three-Tier Autonomy Model

| Mode | Create | Update | Link | State Change |
|------|--------|--------|------|--------------|
| Full | Auto | Auto | Auto | Auto |
| Partial (default) | Gate | Auto | Auto | Gate |
| Manual | Gate | Gate | Gate | Gate |

Gate: present the recommendation and wait for confirmation. Applies to every call
that creates, modifies or deletes ADO entities; reads are never gated.

## Content Sanitization Guards

Before any write of user-visible content (descriptions, comments, fields):

- Local-only paths: never send `.copilot-tracking/` paths; replace each with an
  inline summary of the referenced file.
- Planning IDs: never send `WI[NNN]`. Replace with the mapped ADO ID (`#12345`),
  else a descriptive phrase; drop self-references.

## Content Format Detection

| Format | ADO version | `format` value |
|--------|-------------|----------------|
| Markdown | Azure DevOps Services (dev.azure.com) | "Markdown" |
| HTML | Azure DevOps Server (visualstudio.com) | "Html" |

Use the `contentFormat` input if given; else `dev.azure.com` -> Markdown;
`visualstudio.com` or a custom domain -> HTML; otherwise Markdown and tell the
user. Apply it to every rich-text `format` parameter and record it in
planning-log.md.

For HTML, convert template Markdown before writing:

| Markdown | HTML |
|----------|------|
| `## Heading` | `<h2>Heading</h2>` |
| `* item` | `<ul><li>item</li></ul>` |
| `1. item` | `<ol><li>item</li></ol>` |
| `- [ ] item` | `<ul><li>&#9744; item</li></ul>` |
| `- [x] item` | `<ul><li>&#9745; item</li></ul>` |
| `**bold**` | `<strong>bold</strong>` |
| `*italic*` | `<em>italic</em>` |
| `> quote` | `<blockquote>quote</blockquote>` |
| paragraph | `<p>text</p>` |
