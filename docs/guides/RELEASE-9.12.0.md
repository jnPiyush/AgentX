# Frontier 9.12.0

`frontier run` selects enabled offering plugins by request. Inspect the
selection with `frontier plugin activate "your request" -NoState`. The
[Modernization example](https://github.com/jnPiyush/AgentX/tree/v9.12.0/examples/plugins/modernization-offering)
shows how an offering supplies agents, skills, templates, workflow and rubric.
Plugins are not enabled by installing the extension.

## Install or upgrade

In VS Code 1.134.0 or newer, run **Extensions: Install from VSIX...**, select
`agentx-9.12.0.vsix` and reload. Runtime commands require Node.js and PowerShell
7.4 or newer. If you used `HVE_PLUGIN_HOME`, set `FRONTIER_PLUGIN_HOME` to the
same directory before restarting. The default is `~/.frontier/plugins-store`.

Upgrade standalone runtimes as a unit: runner, repository and HydraFusion
modules moved into subdirectories. To replace a different installed version,
run the downloaded installer with `-Force` (PowerShell) or `--force` (Bash).
To roll back, reinstall the previous VSIX or the matching standalone release.
See the [changelog](https://github.com/jnPiyush/AgentX/blob/v9.12.0/CHANGELOG.md)
for removed skills, prompts and instruction files.

## Build and verify

From a clean checkout of this version:

```powershell
npm --prefix vscode-extension ci
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict
node scripts/stamp-version.js --package-vsix
node vscode-extension/scripts/copy-assets.js --check
Get-FileHash vscode-extension/agentx-9.12.0.vsix -Algorithm SHA256
```

The release workflow creates `v9.12.0` after preflight on `master` and
publishes a separately built VSIX with provenance. Do not push a tag ahead
of the workflow: an existing tag skips release preflight. Marketplace
publication is manual.
