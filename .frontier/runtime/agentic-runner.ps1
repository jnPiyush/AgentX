#!/usr/bin/env pwsh
# ---------------------------------------------------------------------------
# Frontier CLI -- Agentic Loop Runner
# ---------------------------------------------------------------------------
#
# Provides an LLM-powered agentic loop for the CLI, equivalent to the VS Code
# extension's AgenticLoop. Current execution supports GitHub-hosted providers,
# with provider-aware readiness checks for follow-on local runtimes.
#
# Features:
#   - Calls GitHub Models API (Claude, GPT, Gemini) with tool schemas
#   - Executes guarded workspace file tools (file_read, file_write, file_edit,
#     grep_search, list_dir); terminal_exec is fail-closed until externally sandboxed
#   - Loop detection (repeated-call circuit breaker)
#   - Agent-to-agent clarification via shared JSON ledger
#   - Session persistence in .frontier/sessions/
#   - Streaming progress output
#
# Usage (called by frontier-cli.ps1, not directly):
#   . .frontier/runtime/agentic-runner.ps1
#   $result = Invoke-AgenticLoop -Agent 'engineer' -Prompt 'Fix the tests'
#
# Requirements:
#   - PowerShell 7+
#   - gh CLI authenticated for GitHub-hosted providers
#   - claude CLI authenticated for Claude Code provider readiness checks
# ---------------------------------------------------------------------------

#Requires -Version 7.0

. (Join-Path $PSScriptRoot 'agentic-runner-core.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-providers.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-session-summary.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-loop-state.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-models.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-usage.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-tools.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-api.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-claude-code.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-llm.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-agents.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-sessions.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-boundaries.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-clarification.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-self-review.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-clarification-loop.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-learnings.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-hydrafusion.ps1')
. (Join-Path $PSScriptRoot 'agentic-runner-loop.ps1')
