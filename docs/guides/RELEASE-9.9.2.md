# Frontier 9.9.2

This patch packages the Mission Control repairs in the
[changelog](https://github.com/jnPiyush/AgentX/blob/master/CHANGELOG.md). It also
carries the 9.9.1 changes, which were tagged locally but never published. Local
packaging and tagging do not publish to the Marketplace or create a GitHub release.

## Install

Use **Extensions: Install from VSIX...** with
`vscode-extension/agentx-9.9.2.vsix`, then reload VS Code. The extension requires
VS Code 1.134.0+. Applicable runtime features also require Node.js and
PowerShell 7.4+.

## Build and Verify

From the repository root:

```powershell
node scripts/stamp-version.js --set 9.9.2
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action generate
npm --prefix vscode-extension run package
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict
node vscode-extension/scripts/copy-assets.js --check --json
Get-FileHash vscode-extension/agentx-9.9.2.vsix -Algorithm SHA256
```

The local annotated tag is `v9.9.2`. Do not push it or publish the VSIX without
separate authorization. Publication remains the manual workflow described in the
[9.9.0 release guide](RELEASE-9.9.0.md).

## Verification Limits

The release changes only version metadata, installer pins and documentation on
top of `master` commit `208fc1c8`. Quality Gates run 47121352534 on the identical
source tree (`e71a744f`) **failed overall** on the `cross-spawn` audit below.
Before that audit, the same step passed 1,276 unit tests (1 pending), the coverage
thresholds (86.29% lines) and the two extension-host end-to-end tests. The audit
failure skipped the later CI gates: MCP runtime tests, extension lint and agent
deliverable validation. Those were run locally instead: the MCP runtime suite
passed 29 tests plus its smoke test, and ESLint reported 0 errors and 0 warnings.
Agent deliverable validation was not run. Packaging, archive inspection and
isolated installation do not certify every UI interaction, accessibility or
agent/provider integration.

## Known Issues

- `cross-spawn` 7.0.6, pulled in by `@modelcontextprotocol/sdk`, matches critical
  advisory GHSA-ghv9-86vm-4v8m (TD-023). Until the override moves to 7.1.0,
  which the build network's registry did not yet serve:
  - the dependency scan, the Quality Gates extension step and the MCP audit fail;
  - the auto-release `release-preflight` job runs the same audit, so merging
    this version will **not** create the tag, GitHub release or VSIX
    automatically (this is why `v9.9.1` was never published);
  - publication therefore needs either the 7.1.0 override first (add
    `"cross-spawn": "7.1.0"` to the `overrides` in `vscode-extension/package.json`
    and `.frontier/runtime/mcp-server/package.json`, then `npm install` on a
    network that reaches the public registry), or a manual Marketplace upload of
    the locally built VSIX with the advisory accepted as a known risk.
- CodeQL reports pre-existing file-system race and property-injection alerts in
  code outside this patch.
- Known issues listed in the 9.9.0 guide remain unless the changelog says they
  are fixed.
