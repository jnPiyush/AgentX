---
title: Cursor
description: Use Frontier in Cursor through thin commands and rules over the installed runtime.
---

Cursor uses thin commands and rules over the installed Frontier runtime; no agent
or skill trees are copied.

## Extension-based setup

1. Run `Frontier: Initialize Repository Support` in the workspace.
2. Run `Frontier: Initialize Cursor` (18 role commands, scoped rules, native hooks,
   workspace-bound MCP entry).
3. Reload Cursor if commands or hooks do not appear.

PowerShell 7.4+ and Node.js 18+ must be available to the editor's child
processes; the extension bundles
the pinned MCP server/SDK. Setup downloads nothing and changes no global
settings. Existing servers, hooks and rules are preserved; a conflicting
`frontier` server name or malformed JSON is reported, not overwritten. Setup binds
workspace launchers to this installation (falling back to sibling version
directories and Cursor extension locations, never an unrelated VS Code install).

## Standalone setup

Use `install.ps1 -Cursor` or `install.sh --cursor`; otherwise MCP and hook
registration stay off until:

```powershell
pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 cursor setup --restore-mcp
```

Restoration runs `npm ci --ignore-scripts --omit=dev` from the existing lock; a
failure blocks registration. Never use it to repair an installed extension;
reinstall the extension instead. Re-run setup after updating: unmodified
Frontier-owned files update, edited overrides are kept and listed. Concurrent
setups are rejected; after an interrupted setup, confirm the process stopped,
then delete `.frontier/cursor-setup.lock` and retry. Installs without Cursor
opt-in exclude the optional user JSON from the manifest (the 26 private canonical
templates are still tracked).

## Runtime and hook behavior

```powershell
pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 cursor status
pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 cursor read .github/AGENT-PROTOCOL.md
pwsh -NoProfile -File .\.frontier\runtime\frontier.ps1 cursor read .github/agents/engineer.agent.md
```

- `cursor read` resolves framework contracts from the installed runtime; follow
  referenced contract paths with the same command. For gate scripts without a
  Frontier command, use the script under `assetRoot` (from `cursor status`) and
  pass the workspace selector (for example `-WorkspaceRoot` for
  `score-code-quality.ps1`).
- `sessionStart` injects the cached graph primer via `additional_context`; it
  does not start a quality loop. `preToolUse` maps Cursor tools to the Frontier
  policy engine. Hook errors deny the tool. Run shell tools from the workspace
  root.
- MCP tools keep the shared policy and host/server permissions. Direct MCP
  file-write methods are denied even without a provider name; read-only tools and
  subagent dispatch need no editing loop.
- Hooks run `.frontier/runtime/cursor-hook.js`, which caches the runtime in
  `.frontier/state/cursor-runtime.json` and re-resolves when the wrapper changes
  or the runtime disappears. Only policy-checked tools start PowerShell.
- MCP starts through a small Node launcher that resolves the runtime via the
  workspace wrapper. Resolution allows 120 seconds and reports a retry
  instruction on timeout. Policy processing has a 30-second deadline inside a
  60-second hook budget; failures deny.
- Setup migrates unchanged PowerShell hook entries and removes unmodified files
  Frontier no longer ships. Reinstalling the runtime keeps the Cursor binding when
  its ownership record exists.

The standard feature-level loop, independent review and post-loop test consent
apply (no separate Cursor iteration minimum). Hooks are application-level
controls, not an OS sandbox; disabling them removes enforcement. Cloud-host hook
support may differ.
