---
title: Frontier-only interfaces
description: Current Frontier names that replace the retired AgentX and HVE compatibility aliases.
---

AgentX/HVE compatibility aliases are no longer supported. Use current names:

- Editor settings and commands `frontier.*`; MCP tools `frontier_*`; orchestration
  role ID `frontier`.
- `FRONTIER_WORKSPACE_ROOT`, `FRONTIER_REPO_ROOT`, `FRONTIER_EXTENSION_ROOT` for
  workspace, server and launcher configuration. `AGENTX_*` and `HVE_*` variables
  are ignored.
- `FRONTIER_*` provider options (for example `FRONTIER_LLM_PROVIDER`,
  `FRONTIER_OPENAI_BASE_URL`). Provider-standard secrets such as
  `OPENAI_API_KEY` and `ANTHROPIC_API_KEY` keep their meaning.
- Installer overrides: `FRONTIER_MODE`, `FRONTIER_PATH`, `FRONTIER_AZURE`,
  `FRONTIER_NOSETUP`, `FRONTIER_INSTALL_ARCHIVE`. `AGENTX_LOCAL=true` was removed;
  use `FRONTIER_MODE=local`.
- MCP executable `frontier-mcp` only (`agentx-mcp` removed). User-level installers
  leave an existing `mcpServers.agentx` entry alone; delete it yourself once the
  `frontier` entry works, so tools are not registered twice.
- Editor credentials saved only under AgentX/HVE keys are not read, migrated or
  deleted; re-enter them under the Frontier namespace.
- Plugins use `engines.frontier`, not `engines.agentx` or `engines.hve`; the
  catalog skips releases and folders with old keys. Bundled plugins declare
  `>=8.4.0 <10.0.0`. Add Plugin prefers compatible installed sources, then the
  published catalog, then the compatible source archive. The source registry has
  no verified published releases yet; old 8.x records and placeholder checksums
  are not offered.
- Councils written with the old `agentx:role-instruction` marker fall back to
  other resolution paths; re-run the council to record
  `frontier:role-instruction`.

The `jnPiyush.agentx` extension ID and `jnPiyush/AgentX` repository coordinate
are unchanged. Version upgrades, state modes and ownership checks keep their
safety checks.
