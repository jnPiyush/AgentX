#!/usr/bin/env pwsh
# ---------------------------------------------------------------------------
# Frontier CLI - Unified PowerShell 7 implementation (cross-platform)
# ---------------------------------------------------------------------------
# Replaces cli.mjs - runs on Windows, macOS, Linux via PowerShell 7+.
#
# Usage:
#   pwsh .frontier/runtime/frontier-cli.ps1 ready
#   pwsh .frontier/runtime/frontier-cli.ps1 issue create -t "Title" -l "type:story"
#   pwsh .frontier/runtime/frontier-cli.ps1 state -a engineer -s working -i 42
#   pwsh .frontier/runtime/frontier-cli.ps1 deps 42
#   pwsh .frontier/runtime/frontier-cli.ps1 workflow engineer
#   pwsh .frontier/runtime/frontier-cli.ps1 loop start -p "Fix tests" -m 20
#   pwsh .frontier/runtime/frontier-cli.ps1 run engineer "Fix the failing tests"
#   pwsh .frontier/runtime/frontier-cli.ps1 validate 42 engineer
#   pwsh .frontier/runtime/frontier-cli.ps1 hooks install
#   pwsh .frontier/runtime/frontier-cli.ps1 digest
#   pwsh .frontier/runtime/frontier-cli.ps1 version
#   pwsh .frontier/runtime/frontier-cli.ps1 help
# ---------------------------------------------------------------------------

#Requires -Version 7.0
# PSScriptAnalyzer file-level suppressions
# PSUseSingularNouns: Internal collection-returning helpers use plural names by design.
# PSUseShouldProcessForStateChangingFunctions: These are private internal helpers, not exported cmdlets.
# PSAvoidUsingWriteHost: Write-CliOutput is the sanctioned console-output wrapper; Console::Write is used only for prompt styling.
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Scope = 'Function', Target = '*')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Scope = 'Function', Target = '*')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Scope = 'Function', Target = 'Write-CliOutput')]
param(
    [Alias('h')]
    [switch]$Help
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------

$workspaceRootOverride = $env:FRONTIER_WORKSPACE_ROOT
$defaultWorkspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
$Script:ROOT = if ($workspaceRootOverride) { $workspaceRootOverride } else { $defaultWorkspaceRoot }
$Script:INSTALL_ROOT = $defaultWorkspaceRoot
$Script:INSTALL_RUNTIME_DIR = $PSScriptRoot
. (Join-Path $PSScriptRoot 'workspace-state.ps1')
$Script:FRONTIER_STATE_DIR = Get-FrontierStateRoot $Script:ROOT
$Script:STATE_FILE = Join-Path $FRONTIER_STATE_DIR 'state' 'agent-status.json'
$Script:LOOP_STATE_FILE = Join-Path $FRONTIER_STATE_DIR 'state' 'loop-state.json'
$Script:LOOP_STALE_AFTER_HOURS = 8
$Script:LOOP_STUCK_AFTER_MINUTES = 90
$Script:LOOP_STANDARD_MIN_ITERATIONS  = 1
$Script:LOOP_AUTO_FIX_MIN_ITERATIONS  = 2
$Script:LOOP_COMPLEX_MIN_ITERATIONS   = 3
$Script:LOOP_FRONTIER_MIN_ITERATIONS = 3
$Script:LOOP_HIGH_RISK_MIN_ITERATIONS = 5
$Script:ISSUES_DIR = Join-Path $FRONTIER_STATE_DIR 'issues'
$Script:TASK_BUNDLES_DIR = Join-Path $ROOT 'docs' 'execution' 'task-bundles'
$Script:BOUNDED_PARALLEL_DIR = Join-Path $ROOT 'docs' 'execution' 'bounded-parallel'
$Script:DIGESTS_DIR = Join-Path $FRONTIER_STATE_DIR 'digests'
$Script:CONFIG_FILE = Join-Path $FRONTIER_STATE_DIR 'config.json'
$Script:VERSION_FILE = Join-Path $FRONTIER_STATE_DIR 'version.json'

# Command modules: function definitions only, loaded in this fixed order before any top-level code runs.
foreach ($frontierCliModule in @(
    'core',
    'providers',
    'ado',
    'backlog-1',
    'backlog-2',
    'issue-sync',
    'git-data',
    'bundles-1',
    'bundles-2',
    'parallel',
    'issues-1',
    'issues-2',
    'work',
    'loop-1',
    'loop-2',
    'loop-3',
    'loop-4',
    'loop-5',
    'loop-6',
    'validate',
    'git-hooks',
    'config',
    'audit',
    'info',
    'policy-hook-1',
    'policy-hook-2',
    'agent-hooks',
    'engine-run',
    'lessons-1',
    'lessons-2',
    'diagnose',
    'agents',
    'discover',
    'graduate',
    'sprint',
    'wrappers'
)) { . (Join-Path $PSScriptRoot 'cli' "$frontierCliModule.ps1") }

$Script:ProviderInferencePrompted = $false

    # --- ADO MCP transport ---------------------------------------------------------
    # Frontier's built-in ADO work-item provider uses MCP only.
    # Tool overrides: adapters.ado.mcpTools (hashtable: get/create/update/comment/query/list).
    # Server override: adapters.ado.mcpCommand (defaults to 'npx -y @azure-devops/mcp <org>').

    $Script:AdoMcpProcess = $null
    $Script:AdoMcpRequestId = 0
    $Script:AdoMcpInitialized = $false

# ---------------------------------------------------------------------------
# Git-backed persistence helpers
# ---------------------------------------------------------------------------
# When config.persistence = 'git', issues and memory are stored on a Git
# orphan branch (agentx/data) using low-level plumbing commands. The working
# tree and real index are never touched.
# ---------------------------------------------------------------------------

$Script:DATA_BRANCH = 'agentx/data'
$Script:EMPTY_TREE_HASH = '4b825dc642cb6eb9a060e54bf899d15f3277a76d'

# ANSI colors (disabled when NO_COLOR env is set per https://no-color.org/)
if ($env:NO_COLOR) {
    $Script:C = @{ r = ''; g = ''; y = ''; b = ''; m = ''; c = ''; w = ''; d = ''; n = '' }
} else {
    $Script:C = @{
        r = "`e[31m"; g = "`e[32m"; y = "`e[33m"; b = "`e[34m"
        m = "`e[35m"; c = "`e[36m"; w = "`e[37m"; d = "`e[90m"; n = "`e[0m"
    }
}

# ---------------------------------------------------------------------------
# Parse CLI args
# ---------------------------------------------------------------------------

$Script:CliArgs = @(if ($Help) { 'help' } else { $args })
$requestedCommand = if ($CliArgs.Count -gt 0) { $CliArgs[0] } else { 'help' }
$Script:Command = if ($requestedCommand -in @('-h', '--help', '/?')) { 'help' } else { $requestedCommand }
$Script:SubArgs = @(if ($CliArgs.Count -gt 1) { $CliArgs[1..($CliArgs.Count - 1)] } else { @() })

$Script:JsonOutput = Test-Flag @('--json', '-j')

# ---------------------------------------------------------------------------
# Main router
# ---------------------------------------------------------------------------

$stateLease = if ($Script:Command -eq 'workspace-state') { $null } else { Enter-FrontierStateLease $Script:ROOT }
try {
switch ($Script:Command) {
    'workspace-state' {
        if ($Script:SubArgs.Count -ne 1 -or $Script:SubArgs[0] -notin @('info', 'check-transition', 'use-repository', 'recover')) {
            throw 'Usage: frontier workspace-state info|check-transition|use-repository|recover'
        }
        if ($Script:SubArgs[0] -eq 'info') {
            $binding = Get-FrontierStateBinding $Script:ROOT
            $result = @{ workspaceRoot = $Script:ROOT; stateRoot = $binding.root; storageMode = $binding.mode
                authority = $binding.authority; runtimeRoot = $Script:INSTALL_RUNTIME_DIR
                repositoryContextEnabled = (Test-FrontierRepositoryContextEnabled $Script:ROOT)
                hostToolEnforcement = 'Host-owned tools retain host permissions; Frontier gates cover Frontier-owned workflows.' }
        } elseif ($Script:SubArgs[0] -eq 'recover') {
            $result = Repair-FrontierStateMarkers $Script:ROOT
        } else {
            $result = Set-FrontierRepositoryStateMode $Script:ROOT -ValidateOnly:($Script:SubArgs[0] -eq 'check-transition')
        }
        Write-CliOutput ($result | ConvertTo-Json -Compress)
    }
    'ready'    { Invoke-ReadyCmd }
    'state'    { Invoke-StateCmd }
    'deps'     { Invoke-DepsCmd }
    'audit'    { Invoke-AuditCmd }
    'digest'   { Invoke-DigestCmd }
    'context'  { Invoke-RepositoryContextCmd }
    'context-parsers' { Invoke-ContextParsersCmd }
    'workflow'  { Invoke-WorkflowCmd }
    'loop'     { Invoke-LoopCmd }
    'validate'  { Invoke-ValidateCmd }
    'hook'     { Invoke-AgentHookCmd }
    'hooks'    { Invoke-HooksCmd }
    'policy-hook' { Invoke-PolicyHookCmd }
    'cursor' { Invoke-CursorCmd }
    'config'   { Invoke-ConfigCmd }
    'issue'    { Invoke-IssueCmd }
    'bundle'   { Invoke-BundleCmd }
    'parallel' { Invoke-ParallelCmd }
    'backlog-sync' { Invoke-BacklogSyncCmd }
    'lessons'  { Invoke-LessonsCmd }
    'git-sync' { Invoke-GitSyncCmd }
    'run'      { Invoke-RunCmd; exit $global:LASTEXITCODE }
    'engine'   { Invoke-EngineCmd; exit $global:LASTEXITCODE }
    'hire'     { Invoke-HireCmd }
    'watch'    { $global:LASTEXITCODE = 0; Invoke-WatchCmd; if ($global:LASTEXITCODE -in @(2, 3)) { exit $global:LASTEXITCODE } }
    'tokens'   { Invoke-TokensCmd }
    'stage-gate' { Invoke-StageGateCmd }
    'budget'   { Invoke-BudgetCmd }
    'provenance' { Invoke-ProvenanceCmd }
    'templates'  { Invoke-TemplatesCmd }
    'plugin'     { Invoke-PluginCmd }
    'plugins'    { Invoke-PluginCmd }
    'recommend-skills' { Invoke-RecommendSkillsCmd }
    'context-load'     { Invoke-ContextLoadCmd }
    'check-context-load' { Invoke-ContextLoadCmd }
    'task'             { Invoke-TaskCmd }
    'score'    { Invoke-ScoreCmd }
    'discover' { Invoke-DiscoverCmd }
    'graduate' { Invoke-GraduateCmd }
    'sprint'   { $global:LASTEXITCODE = 0; Invoke-SprintCmd; exit $global:LASTEXITCODE }
    'scrub'    { Invoke-ScrubCmd }
    'deslop'   { Invoke-ScrubCmd }
    'antislop' { Invoke-ScrubCmd }
    'dream'    { Invoke-DreamCmd }
    'research' { Invoke-ResearchCmd }
    'ship'     { Invoke-ShipCmd }
    'takeoff'  { Invoke-TakeoffCmd }
    'land'     { Invoke-LandCmd }
    'ghcp-review-resolve' { Invoke-GhcpReviewResolveCmd }
    'manifest' { Invoke-ManifestCmd }
    'scan'        { Invoke-ScanCmd }
    'stocktake'   { Invoke-StocktakeCmd }
    'route'       { Invoke-RouteCmd }
    'model-route' { Invoke-RouteCmd }
    'council'        { Invoke-CouncilCmd }
    'model-council'  { Invoke-CouncilCmd }
    'learn'    { $Script:SubArgs = @('run')    + @($Script:SubArgs); Invoke-DiscoverCmd }
    'promote'  { $Script:SubArgs = @('run')    + @($Script:SubArgs); Invoke-GraduateCmd }
    'patterns' { $Script:SubArgs = @('status') + @($Script:SubArgs); Invoke-DiscoverCmd }
    'diagnose' { Invoke-DiagnoseCmd }
    'doctor'   { Invoke-DiagnoseCmd }  # deprecated alias
    'version'  { Invoke-VersionCmd }
    'help'     { Invoke-HelpCmd }
    default {
        Write-CliOutput "Unknown command: $($Script:Command). Run 'frontier help' for usage."
        exit 1
    }
}
} finally { if ($stateLease) { $stateLease.Dispose() } }
