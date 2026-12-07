---
name: "cowork-plugin-creator"
description: 'Create upload-ready Microsoft 365 Copilot Cowork plugin zips with manifest.json, icons, agent skills and MCP connectors. Use when authoring, converting, reviewing or packaging a Cowork plugin.'
metadata:
  author: "Frontier"
  version: "1.1.0"
  created: "2026-08-17"
  updated: "2026-08-17"
compatibility:
  frameworks: ["microsoft-365-copilot-cowork"]
  platforms: ["windows", "linux", "macos"]
prerequisites: ["PowerShell 7+"]
allowed-tools: "read_file apply_patch run_in_terminal"
---

# Cowork Plugin Creator

## When to Use

- Build, convert or repair a Cowork plugin (M365 app package `.zip`) that bundles
  skills, MCP connectors or both.
- A single standalone skill with no manifest, icons or connectors ->
  [Cowork Skill Creator](../cowork-skill-creator/SKILL.md).

## Why This Is a Skill

Encodes the Cowork manifest schema, package layout and limits, and bundles a
packager that rejects anything upload would reject.

## Prerequisites

- PowerShell 7+; `color.png` 192x192 and `outline.png` 32x32.
- For connectors: an HTTPS MCP endpoint and its tool-description file.

## Decision Guide

- Single workflow, no manifest -> cowork-skill-creator.
- External data or actions -> add an `agentConnectors` entry and tool file.
- Instruction-only analysis -> skills-only package.
- Sequential pipeline -> one orchestrator skill (order, handoffs, gates; no stage
  work) plus one skill per stage, each naming its input and output artifact.

## Core Rules

- Layout: `manifest.json`, `color.png`, `outline.png`, `skills/<name>/SKILL.md`
  (optional `references/`, `scripts/`), `tools/` for connector files. `manifest.json`
  at the archive root; no wrapper folder.
- Manifest: `manifestVersion` `1.28`, root `additionalProperties: false` (no extra
  fields); stable GUID `id`; `version` major.minor.patch; `developer` name,
  websiteUrl, privacyUrl, termsOfUseUrl; `name.short`; `description.short` and
  `full`; six-digit hex `accentColor`; `icons.color`/`outline`; optional
  `description.features` 1-3 entries (title <= 45, description <= 120 chars).
- `agentSkills`: one `{ "folder": "./skills/<name>" }` per skill, max 20; only
  registered folders ship. `agentConnectors`: max 10.
- Skill `name`: kebab-case, 1-64 chars, equal to the folder leaf, unique in the
  manifest; `description` 1-1024 chars with trigger phrases.
- Per skill: max 20 companion files, 5 MB each, 10 MB total; relative paths, no
  `..`, backslashes, hidden names or Windows reserved names.
- Connector: unique `id`, `displayName`, `toolSource.remoteMcpServer` over HTTPS
  (TLS 1.2+), `mcpToolDescription.file` shipped in the zip. `authorization.type`:
  `None`, `OAuthPluginVault`, `ApiKeyPluginVault` or `DynamicClientRegistration`;
  `referenceId` required except `None`. Set `readOnlyHint`/`destructiveHint`.
- Author for a managed container: no terminal, no package installs, outbound only
  through a declared connector. No secrets or personal data in the package.
- Require user review before sending, publishing, deleting or approving.

## Workflow

1. Capture capability, skill inventory and connector needs from the
   [authoring guide](references/cowork-plugin-authoring-guide.md).
2. Author each skill from the [skill template](assets/SKILL.template.md).
3. Fill `manifest.json` from the [manifest template](assets/manifest.template.json).
4. Add icons and any `tools/` description files.
5. Package:
   `./.github/skills/development/cowork-plugin-creator/scripts/New-CoworkPluginPackage.ps1 -PluginPath <dir> -OutputPath <name>.zip`
6. Return the zip path, not just a manifest draft.

## Checklist

- Skills are non-overlapping, registered, uniquely named and match their folders.
- Icons have the required sizes and match `icons`.
- Every connector ships its `mcpToolDescription.file`.
- Packager succeeded; the final response links the `.zip`.

## Pitfalls

- One broad skill claiming the whole domain; routing collides.
- Copying shared templates into every stage folder until the 20-file limit trips.

## Troubleshooting

- Name/folder mismatch or uppercase name -> rename to kebab-case on both sides.
- Over 20 companions -> move files to the skill that uses them or merge thin ones.
- Symbolic link or junction -> replace it with real files.
- Packager excludes `.gitkeep`, `.gitignore`, `.gitattributes`, `.DS_Store`,
  `Thumbs.db`, `.git`, `.svn`, `.hg`, `__pycache__`, `node_modules`, `.venv`; all
  other files ship.

## Rationalization Table

| Excuse | Reality |
|--------|---------|
| "Extra manifest fields add clarity." | The schema rejects unknown fields. |
| "Zipping the plugin folder is enough." | A wrapper folder breaks upload. |
| "Every skill folder is picked up." | Only `agentSkills` entries ship as skills. |
| "Credentials ease testing." | Use connector authorization with a vault `referenceId`. |

## References

- [Plugin authoring guide](references/cowork-plugin-authoring-guide.md)
- [Manifest template](assets/manifest.template.json)
- [Skill template](assets/SKILL.template.md)
- [New-CoworkPluginPackage.ps1](scripts/New-CoworkPluginPackage.ps1)
