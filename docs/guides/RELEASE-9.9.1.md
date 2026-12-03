# Frontier 9.9.1

This patch packages the Mission Control and workspace-initialization fixes in
the [changelog](https://github.com/jnPiyush/AgentX/blob/master/CHANGELOG.md). Local packaging and tagging do not publish
to the Marketplace or create a GitHub release.

## Install

Use **Extensions: Install from VSIX...** with
`vscode-extension/agentx-9.9.1.vsix`, then reload VS Code. The extension requires
VS Code 1.134.0+. Applicable runtime features also require Node.js and
PowerShell 7.4+.

## Build and Verify

From the repository root:

```powershell
node scripts/stamp-version.js --set 9.9.1
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action generate
npm --prefix vscode-extension run package
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict
node vscode-extension/scripts/copy-assets.js --check --json
Get-FileHash vscode-extension/agentx-9.9.1.vsix -Algorithm SHA256
```

The requested local annotated tag is `v9.9.1`. Do not push it or publish the VSIX
without separate authorization. Publication remains the manual workflow described
in the [9.9.0 release guide](RELEASE-9.9.0.md).

## Verification Limits

The earlier focused Mission Control run reported 81 passing and three fixture
failures. Those fixtures were repaired, compiled and independently reviewed, but
the repaired suite has not been rerun. Packaging, archive inspection and isolated
installation do not certify extension-host UI behavior, accessibility or every
agent/provider integration. No fresh suite-pass claim is made for this release.
Known issues listed in the 9.9.0 guide remain unless explicitly fixed in the
9.9.1 changelog.