# Frontier 9.10.0

This minor release packages the lean-context work described in the
[changelog](https://github.com/jnPiyush/AgentX/blob/master/CHANGELOG.md): always-on
instructions, skills, agents and templates trimmed for frontier models,
diagram-first templates, current Agent Framework scaffolds, a packable Power
Platform example and the `cross-spawn` 7.1.1 fix (TD-023). It also carries the
unpublished 9.9.1 and 9.9.2 changes. Release pull request:
[#487](https://github.com/jnPiyush/AgentX/pull/487).

## Install

Download `agentx-9.10.0.vsix` from the
[v9.10.0 GitHub release](https://github.com/jnPiyush/AgentX/releases/tag/v9.10.0),
or build it locally (below). Use **Extensions: Install from VSIX...**, then reload
VS Code. The extension requires VS Code 1.134.0+. Applicable runtime features also
require Node.js and PowerShell 7.4+.

## Build and Verify

From the repository root:

```powershell
node scripts/stamp-version.js --set 9.10.0
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action generate
npm --prefix vscode-extension run package
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict
node vscode-extension/scripts/copy-assets.js --check --json
Get-FileHash vscode-extension/agentx-9.10.0.vsix -Algorithm SHA256
```

## Publication

Merging the stamped `version.json` to `master` runs `auto-release.yml`: the
release preflight (`npm audit --omit=dev --audit-level=high` for the extension and
the MCP runtime) must pass, then the workflow creates the `v9.10.0` tag and GitHub
release and attaches the VSIX, MCP archive, SBOMs and provenance. Do not push a
local `v9.10.0` tag first; the workflow skips releases whose tag already exists.
Marketplace publication stays manual: run `publish-marketplace.yml` with
`tag: v9.10.0` when authorized.

## Verification Limits

Local checks before merge: strict install manifest, bundled-asset parity, token
budgets, frontmatter, skill and reference validators, stage-gate, scaffold and
routing behavior suites, `npm audit` clean for the extension and MCP runtime, and
VSIX packaging and inspection. The aggregate suite has two failures that also fail
on `master` (a harness-audit hook test and the metered-run journal test). Packaging
does not certify every UI interaction, accessibility or agent/provider integration,
and the lean instructions have not yet been compared with the previous release on
real tasks.

## Known Issues

- The video-studio companion's Remotion dev tooling reports zod and Remotion
  advisories (7 high, 2 moderate). They are dev dependencies, not shipped in the
  VSIX or MCP runtime, so the CI dependency scan (production only) does not count
  them; a full `npm audit` and Dependabot still report them.
- The Power Platform example is verified by `pac solution pack` and `unpack`
  only; importing into an environment is not exercised by Frontier.
- Known issues listed in the 9.9.2 and 9.9.0 guides remain unless the changelog
  says they are fixed.
