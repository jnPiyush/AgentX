---
name: "Create Cowork Plugin Package"
agent: "Frontier E2E SDLC"
description: "Create an upload-ready Microsoft 365 Copilot Cowork plugin zip with manifest.json, icons, and one or more agent skills, MCP connectors, or both."
argument-hint: "name=... capability=... skills=... [connector=none] [outputDir=artifacts/cowork-plugins]"
inputs:
  name:
    description: "Short name for the Cowork plugin"
    required: true
    default: ""
  capability:
    description: "Business capability the plugin supports"
    required: true
    default: ""
  skills:
    description: "Comma-separated list of specialized skills to bundle, or none for a connector-only package"
    required: false
    default: ""
  connector:
    description: "MCP connector requirement, or none for a skills-only package"
    required: false
    default: "none"
  outputDir:
    description: "Directory where the package source and zip will be created"
    required: false
    default: "artifacts/cowork-plugins"
---

# Create Cowork Plugin Package

Build plugin `{{name}}` for `{{capability}}` with skills `{{skills}}` and connector
`{{connector}}` under `{{outputDir}}`.

1. Read `.github/skills/development/cowork-plugin-creator/SKILL.md` in full before authoring files.
2. Split `{{capability}}` into non-overlapping skills (one stage, task or domain each, explicit boundaries). Declare at least one skill or one connector.
3. Create `{{outputDir}}/<plugin-name>/manifest.json` with `manifestVersion`, a stable GUID `id`, `version`, `developer`, `name`, `description`, `icons`, `agentSkills` and any `agentConnectors`; no fields outside the supported schema.
4. Add `color.png` at 192x192 pixels and `outline.png` at 32x32 pixels; reference both from `icons`.
5. Create `skills/<skill-name>/SKILL.md` per skill. The frontmatter `name` must be kebab-case and match its folder name exactly; the description needs realistic trigger phrases.
6. Register every skill folder in `agentSkills`. Add `references/` or `scripts/` only when a skill needs them.
7. If `{{connector}}` is not `none`, add an `agentConnectors` entry with an HTTPS `mcpServerUrl`, a packaged `mcpToolDescription` file under `tools/`, and an `authorization` `type` of `None`, `OAuthPluginVault`, `ApiKeyPluginVault` or `DynamicClientRegistration`; all but `None` need a vault `referenceId`. Never embed credentials.
8. No TODOs, placeholders, secrets, personal or customer-sensitive data, or unsupported claims. Never fabricate endpoints, tool names, credentials or data.
9. Require human review before sending, publishing, deleting, approving, or taking another consequential action.
10. Run `.github/skills/development/cowork-plugin-creator/scripts/New-CoworkPluginPackage.ps1` on the source directory.
11. Verify the zip holds `manifest.json`, both icons and every registered skill folder at the archive root, with no wrapper directory.
12. Return the zip path, packaged files and a skill table (Skill | Purpose | Triggers). The final deliverable must be the zip file, not only a Markdown response or source directory.

Ask only for genuinely missing essentials. Next steps for the user: upload for personal
testing in Microsoft 365 Copilot Cowork, check routing, connector access and approval
prompts, then publish through Microsoft 365 administration after business, security and
privacy review.
