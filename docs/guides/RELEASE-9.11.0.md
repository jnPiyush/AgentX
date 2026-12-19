# Frontier 9.11.0

Mission Control opens while the issue provider loads. Select a status count
on Overview to open the corresponding Progress list. Search or filter the
board, then open an issue for its description, checklist and related issues.

Requests shows the latest reply or update, skills read, subagents and tool
outcomes. Code graph searches the full index, including nodes outside the
initial map. Select a symbol for incoming and outgoing links and source files.

## Install

In VS Code 1.134.0 or newer, run **Extensions: Install from VSIX...**, select
`agentx-9.11.0.vsix`, reload the window and run **Frontier: Open Mission Control**.
Applicable runtime features require Node.js and PowerShell 7.4 or newer.
To roll back, install the previous VSIX and reload the window.

## Build and Verify

From a clean checkout of this source version, in PowerShell:

```powershell
npm --prefix vscode-extension ci
pwsh -NoProfile -File scripts/install-manifest.ps1 -Action verify -Strict
npm --prefix vscode-extension run package
node vscode-extension/scripts/copy-assets.js --check --json
Get-FileHash vscode-extension/agentx-9.11.0.vsix -Algorithm SHA256
```

## Verification Limits

Requests uses available local Copilot transcripts. It lists the 12 most recent
chats, pages through 60 requests at a time and shows up to 8,000 characters
of assistant text and the latest 200 calls per request. Missing outcomes are
not successes. The timeline does not contain raw tool output. Code graph
requires a built graphify index and draws up to 120 nodes and 480 links at once.

## Publication

The local VSIX is separate from GitHub and Marketplace publication. After the
version bump reaches `master` and release preflight passes, `auto-release.yml`
creates `v9.11.0` and uploads release artifacts. Do not push a tag ahead of it.
Marketplace publication is a separate manual step.