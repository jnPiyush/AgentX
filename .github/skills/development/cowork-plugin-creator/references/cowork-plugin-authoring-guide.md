# Cowork Plugin Authoring Guide

Capture these fields before creating files; validate the package before upload.

## Capability Definition

| Field | Capture |
|-------|---------|
| Plugin name | Short and full names shown in the app list |
| Business capability | Outcome the plugin supports |
| Skill inventory | One or more non-overlapping skills, or connector-only |
| Inputs / Outputs | Source material in; reports, checklists, actions out |
| Connector need | None, Microsoft Graph, Jira, ServiceNow, SAP, Dataverse or custom API |
| Owner | Accountable for versioning and release notes |

Split by scenario, e.g. Architecture Assistant -> solution-review, adr-generator,
non-functional-assessment; SOW Generator (pipeline) -> sow-orchestrator, scope-intake,
effort-estimate, sow-drafter, sow-reviewer.

## Pipeline Plugins
- Orchestrator skill owns stage order and the shared task list; does no stage work.
- Each stage skill names the artifact it consumes, the artifact it produces and the
  condition that stops it; a missing or empty artifact stops the pipeline with a named
  reason.
- Orchestrator verifies the expected artifact before advancing.
- Every stage folder, including the orchestrator, is in `agentSkills`.
- Shared templates live in one owning skill folder (companion budget).

## Package Layout

```text
manifest.json
color.png
outline.png
skills/
  solution-review/
    SKILL.md
    references/architecture-principles.md
tools/
  connector-tools.json
```

Skills-only, connector-only and combined packages are valid; `tools/` is needed only
when a connector declares `mcpToolDescription`. The packager drops `.gitkeep`,
`.gitignore`, `.gitattributes`, `.DS_Store`, `Thumbs.db` and the `.git`, `.svn`, `.hg`,
`__pycache__`, `node_modules`, `.venv` directories (archive and companion count);
everything else ships, so keep working notes outside the plugin tree.

## Manifest Fields

Microsoft 365 unified app manifest; root `additionalProperties: false`, so any extra
field fails upload.

| Field | Requirement |
|-------|-------------|
| `manifestVersion` | `1.28` |
| `id` | Stable GUID, unchanged across versions |
| `version` | Semantic version |
| `developer` | `name`, public `websiteUrl`, `privacyUrl`, `termsOfUseUrl` |
| `name` | `short` required; `full` optional |
| `description` | `short` and `full` required |
| `accentColor` | Six-digit hex, e.g. `#2B579A` |
| `icons` | `color` and `outline` file names present in the package |
| `agentSkills` | One `folder` entry per skill, max 20 |
| `agentConnectors` | Optional, max 10 |

## Skill Rules
- `name`: kebab-case (lowercase alphanumerics, single hyphens, none leading, trailing or
  consecutive), 1-64 chars, equal to the folder leaf, unique across the manifest
  (duplicates are rejected by the packager).
- `description`: 1-1024 chars with realistic trigger phrases.
- Body under about 2,000 words; depth goes to explicitly linked `references/`.
- Extra frontmatter keys ship unchanged but never route; only `name` and `description` do.
- Managed container: no terminal, no package installs; describe use of available tools.

## Companion File Rules

| Rule | Limit |
|------|-------|
| Companion files per skill | 20 |
| Size per companion file | 5 MB |
| Total companion size per skill | 10 MB |

Relative paths only: no `..`, backslashes or null bytes. File names: no leading dot, no
Windows reserved names (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`, `LPT1`-`LPT9`); only
alphanumerics, hyphens, underscores, dots, spaces and `!`. Limits are product limits;
over 20 files -> move files to the skill that reads them or merge thin ones.

## Connector Rules
- Streamable HTTP over HTTPS, TLS 1.2+.
- `id` (unique in the manifest) and `displayName` required.
- `toolSource` optional; `remoteMcpServer` is its only supported property.
- `mcpToolDescription.file` required and shipped in the zip.
- `authorization.type`: `None`, `OAuthPluginVault`, `ApiKeyPluginVault` or
  `DynamicClientRegistration`; `referenceId` required except for `None`. Omit
  `authorization` when no configuration is needed.
- Tool names and descriptions specific and non-duplicative.
- Set `readOnlyHint` and `destructiveHint`; unannotated tools are treated as destructive.

## Quality Review and Tests
- Each skill routes from its description alone; exactly one skill owns each scenario.
- Each skill defines its output structure and states when not to use it.
- No passwords, API keys, client secrets, personal data or unapproved customer data.
- Test: intended requests activate; unrelated ones do not; similar skills route to the
  right owner; references reachable; connectors initialize and tools return expected
  results; auth and consent work; approval-gated actions never run unapproved; missing
  inputs are reported, not fabricated; pipeline stages refuse to start without the
  previous artifact.

## Deployment
1. Business owner, security and privacy review; validate connector auth and permissions.
2. Assign an owner; version with release notes.
3. Upload for personal testing, then publish to the tenant through Microsoft 365
   administration and assign to approved users or groups.
4. Monitor adoption, failures and connector usage; republish through governed release.

## Sources
- [Build plugins for Copilot Cowork](https://learn.microsoft.com/en-us/microsoft-365/copilot/cowork/cowork-plugin-development)
- [Manage plugins for Copilot Cowork](https://learn.microsoft.com/en-us/microsoft-365/copilot/cowork/cowork-manage-plugins)
