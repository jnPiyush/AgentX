# Frontier 9.9.0 - Manual Release Guide

Prepared on 2026-10-19 from source based on commit `2b6fedf9`.
Rebased on 2026-11-30 onto master `f9da12f5`, which adds Mission Control, the
modular CLI and durable task records; see the
[changelog](../../CHANGELOG.md#990---2026-11-30).
The 2026-10-19 package predates that rebase and must not be uploaded.
Merging this version bump to master runs `auto-release.yml`, which creates tag
`v9.9.0` and a GitHub release with a VSIX built in CI. Marketplace publication
stays manual: `publish-marketplace.yml` runs only when started by hand.

## Package identity

- Extension ID: `jnPiyush.agentx`
- Display name: Frontier - Hypervelocity Engineering
- Version: `9.9.0`
- Local package: `vscode-extension/agentx-9.9.0.vsix`
- Requirements: VS Code 1.134.0+, Git, Node.js and PowerShell 7.4+ for
  applicable runtime features. GitHub CLI is optional for GitHub integration.

## Highlights

- Data-only offering plugins with manifest validation, digest confirmation,
  a global lifecycle store, routing and reproducible package authoring.
- Session provenance, configured templates, budgeted skill selection and
  context-load reporting.
- Mission Control as one webview with six pages, a modular CLI and durable
  task records through `frontier task`.
- Deduplicated extension assets, contribution discovery and setup helpers.
- Plugin-store, UTF-8 subprocess, StrictMode and model-discovery fixes.

## Known issues retained by agreement

1. `scripts/check-harness-compliance.ps1` prefixes a supplied baseline with
   `origin/` and suppresses comparison errors. Commit SHAs or invalid refs can
   produce a false empty comparison. Independently inspect release scope; do
   not interpret this script's success as proof that a supplied SHA was checked.
2. The initialization unit test invokes bare `bash`. On Windows, put Git Bash
   before the WSL stub on PATH. This is a test-environment limitation, not proof
   that generated launchers are broken.
3. `scripts/audit-vscode-mock.ps1` flags type-only `MessageItem` and
   `McpServerDefinitionProvider` annotations as missing runtime APIs.
4. Registry descriptions for `anthropic-claude`, `reasoning-models` and
   `iterative-loop` lag their source frontmatter.
5. Subpackage tests need their locked dependencies installed separately.
   A missing local dependency is not, by itself, a source-code defect.
6. Prior checks reported 98 inherited token-budget overages. These have not
   been remediated in this release-preparation scope.

## Verification boundaries

Packaging and static checks do not certify every agent, provider or workflow.
Historical CI and test results are not fresh release-candidate evidence.
Test suites and interactive extension-host smoke tests remain pending unless
separately executed and recorded. Do not publish as fully tested on the strength
of an archive inspection alone.

## Build locally

From the repository root:

```powershell
node scripts\stamp-version.js --set 9.9.0
pwsh -NoProfile -File scripts\install-manifest.ps1 -Action generate
npm --prefix vscode-extension run package
pwsh -NoProfile -File scripts\install-manifest.ps1 -Action verify -Strict
node vscode-extension\scripts\copy-assets.js --check --json
Get-FileHash vscode-extension\agentx-9.9.0.vsix -Algorithm SHA256
```

Use the existing lockfile to restore dependencies with
`npm ci --prefix vscode-extension` only when the build reports missing tools
or dependencies. Retain the final archive and its SHA-256 together.

## Manual installation and smoke checks

1. In a separate VS Code window or test profile, select
   **Extensions: Install from VSIX...** and choose `agentx-9.9.0.vsix`.
2. Reload and verify the extension ID and version in Extensions.
3. Open a trusted disposable project. Confirm the Mission Control view, that
   **Frontier: Open Mission Control** shows its six pages (Overview, Workflow,
   Telemetry, Visuals, Skills & packs, Setup) and `@frontier` chat
   registration, then run a read-only Frontier operation.
4. Confirm that opening a folder alone does not scaffold repository files.
5. Explicitly exercise workspace setup, one configured provider, MCP startup
   and a representative plugin/template workflow before publication.
6. Review Output and the extension-host logs for errors.

Do not use a production repository or real credentials for unneeded smoke checks.

## Publish manually

1. Complete the desired test suites and smoke checks and review the known issues.
2. Sign in to the Visual Studio Marketplace publisher management page for
   `jnPiyush`.
3. Select the existing `agentx` extension and upload the verified 9.9.0 VSIX.
4. Confirm Marketplace processing and install the published version to verify
   that it matches the local package identity.
5. The tag and GitHub release come from the auto-release workflow on merge.
   Upload the VSIX attached to that release rather than a separate rebuild.

Marketplace publication has no automatic trigger.

## Rollback

Retain the previous VSIX. If a regression appears during local smoke checks,
install the previous package using **Extensions: Install from VSIX...** and
reload VS Code. Preserve workspace data and private extension state; do not
delete it as a rollback shortcut. Marketplace rollback/version policy is a
separate publisher decision.
