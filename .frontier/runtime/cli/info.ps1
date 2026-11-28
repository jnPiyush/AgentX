# Frontier CLI module 'info': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# VERSION
# ---------------------------------------------------------------------------

function Invoke-VersionCmd {
    $ver = Read-JsonFile $Script:VERSION_FILE
    if (-not $ver) { Write-CliOutput 'Frontier version unknown.'; return }
    if ($Script:JsonOutput) { $ver | ConvertTo-Json -Depth 5; return }
    $installed = if ($ver.installedAt) { "$($ver.installedAt)".Substring(0, 10) } else { '?' }
    $provider = Get-FrontierProvider
    Write-CliOutput "`n$($C.c)  Frontier $($ver.version)$($C.n)"
    Write-CliOutput "$($C.d)  Provider: $provider  |  Installed: $installed$($C.n)`n"
}

# ---------------------------------------------------------------------------
# TOKENS: Token budget management
# ---------------------------------------------------------------------------

function Invoke-TokensCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'check' }
    $scriptPath = Resolve-FrontierRuntimeScript 'scripts/token-counter.ps1'
    if (-not $scriptPath) {
        Write-CliOutput "$($C.r)  Error: scripts/token-counter.ps1 not found in the workspace or Frontier runtime.$($C.n)"
        exit 1
    }
    # Keep a lone extra flag an array: splatting a string passes one character per argument.
    $extra = @($Script:SubArgs | Select-Object -Skip 1)
    & pwsh -NoProfile -File $scriptPath -Action $action @extra
    exit $LASTEXITCODE
}

# ---------------------------------------------------------------------------
# SCORE: Agent output quality scoring
# ---------------------------------------------------------------------------

function Invoke-ScoreCmd {
    $role = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { '' }
    if (-not $role) { Write-CliOutput 'Usage: frontier score <engineer|architect|pm> [issue-number]'; exit 1 }
    $issue = if ($Script:SubArgs.Count -gt 1) { [int]$Script:SubArgs[1] } else { 0 }
    $scriptPath = Resolve-FrontierRuntimeScript 'scripts/score-output.ps1'
    if (-not $scriptPath) {
        Write-CliOutput "$($C.r)  Error: scripts/score-output.ps1 not found in the workspace or Frontier runtime.$($C.n)"
        exit 1
    }
    $arguments = @('-NoProfile', '-File', $scriptPath, '-Role', $role)
    if ($issue -gt 0) { $arguments += @('-IssueNumber', $issue) }
    & pwsh @arguments
    exit $LASTEXITCODE
}

# ---------------------------------------------------------------------------
# HELP
# ---------------------------------------------------------------------------

function Invoke-HelpCmd {
    Write-CliOutput @"

$($C.c)  Frontier CLI$($C.n)
$($C.d)  ---------------------------------------------$($C.n)

$($C.w)  Commands:$($C.n)
  ready                            Show unblocked work, sorted by priority
  ship <issue>                     One-command pipeline: plan->work->review->scrub->test->compound
  scrub [path] [-Fix] [-Production]  Presentation-layer scan for filler/comment-rot; -Fix applies safe deletions
  deslop [path] [-Production]      Alias of scrub for production code hygiene gates
  antislop [path] [-Production]    Alias of scrub for AI-slop release gates
  research <action>                Metric-driven experimentation loop (start/attempt/end/status)
  learn                            Capture observations from current session (alias of 'discover run')
  promote                          Stage stable patterns as skills for review (alias of 'graduate run')
  patterns                         Inspect discovered patterns and graduation candidates
  manifest <action>                Install manifest: generate | verify | list
  state [-a agent -s status]       Show/update agent states
  deps <issue>                     Check dependencies for an issue
    audit harness                    Run deterministic harness audit checks
  digest                           Generate weekly digest
  context [-q task] [-a role]       Bounded context from the repository graph (Frontier workspaces only)
    --tokens N --detail map|evidence --hops 0|1|2 --subsystem path
  context-parsers status|restore    Inspect or explicitly restore managed offline language parsers
    --max-chars <512..16000>        Context size limit (default 4000); --json includes cache metrics
    --sync                         Update the graph incrementally before answering (default reads the cache)
    --refresh                      Rebuild extraction while preserving curated map notes
    --start-refresh                Start a detached background refresh and return immediately
  cursor setup [--restore-mcp]      Configure Cursor commands, native hooks and ready MCP
  cursor read <canonical-path>     Read a framework contract from the installed runtime
  cursor status                   Inspect Cursor dependencies and the selected runtime
    workflow [agent-name]            List/show workflow steps for an agent
  loop <start|status|affected|iterate|complete|cancel|rollback>  Iterative refinement; affected = tests naming changed code
  loop verify --result <passed|failed|declined> [-e <log>] [--command <cmd>]  Record the post-loop test-suite outcome
  loop preflight [--force] --json                 Batched non-test checks and safe receipt reuse
  loop review-packet [--stage boundary|final]      Factual full-scope review packet with impact priorities
  loop reviewer-check --packet <path> --reviewer <id>  Calling-host file/diff diagnostic, not approval
  loop timing [--phase <phase>|--stop] --json      Attributed wall time and unreported intervals
  run <agent> <prompt>             Run agentic loop (LLM + tools via GitHub Models API)
    --engine <native|hydrafusion>    Execution engine (default: config executionEngine, else native)
    --feedback <report.json>         HydraFusion: independently recorded changes-requested feedback
  engine [status]                   Show the execution engine and CLI capabilities (no model calls)
  engine inspect <candidate>        Inspect an isolated candidate and its hashes
  engine accept <candidate> --review <report.json>  Apply a bound, independently approved candidate
  engine discard <candidate>        Remove an owned, stopped candidate workspace
  engine recover <candidate>        Stop a recorded interrupted child and reconcile its durable ledger
  hire <name>                      Scaffold a new custom agent definition
    watch [--execute] [--once]       Poll backlog; --once runs one deterministic cycle
  validate <issue> <role>          Pre-handoff validation
  hook <start|finish> <agent> [#]  Agent lifecycle hooks
    hooks install                    Install and verify hooks at Git's active hooks path
  config [show|get|set]            View/update configuration
  issue <create|list|get|update|close|comment>  Issue management
    bundle <create|list|get|resolve|promote>  Task bundle management
    parallel <assess|start|list|get|reconcile>  Bounded parallel delivery
    task <create|show|list|link-session|link|stage|accept|reconcile|where>  Durable task records; mutations need -ExpectedRevision
    backlog-sync [github] [--force]  Force sync local backlog to GitHub on demand
  lessons [list|query|show|stats|promote|archive|clean]  Learning pipeline management
  tokens [count|check|report|context]  Token budgets; context = always-on cost paid every request
  budget -File <request.json>     Offline context and token-cost preflight (no provider calls)
  score <engineer|architect|pm> [issue]  Score agent output quality
  stage-gate <plan|validate> -Stage <id> -Path <artifact> [-ReportPath <json>]  Stage-gate rubric evaluation
  discover [run|status|reset]      Analyze signals + git history for patterns
  graduate [run|list|publish <name>]  Stage high-confidence patterns as skills; publish after review
  sprint "<task>" [-i issue]       Full pipeline: plan -> build -> review -> hygiene -> discover
  git-sync [push|pull]             Push/pull data branch to/from remote
  diagnose [--verbose] [--json]    Aggregate workspace health checks (alias: doctor)
  version                          Show installed version
  help                             Show this help

$($C.w)  Config Commands:$($C.n)
  config show                        Show all config values
  config get <key>                   Get a config value
  config set <key> <value>           Set a config value
  config set enforceIssues true      Enable issue enforcement in local mode
    config set harnessEnforcementProfile strict   Require every enabled harness check
    config set harnessDisabledChecks loop-complete,evidence-recorded

$($C.w)  Issue Commands:$($C.n)
  issue create -t "Title" -l "type:story"
  issue list
  issue get -n 1
  issue update -n 1 -s "In Progress"
  issue close -n 1
  issue comment -n 1 -c "Started"

$($C.w)  Task Bundle Commands:$($C.n)
    bundle create -t "Slice work" --issue 42
    bundle list --all
    bundle get --id bundle-20260313-010203000-abc123
    bundle resolve --id <bundle> --state Archived --archive-reason "Merged into parent"
    bundle promote --id <bundle> --target story

$($C.w)  Bounded Parallel Commands:$($C.n)
    parallel assess --issue 42 --scope-independence independent --dependency-coupling low --artifact-overlap low --review-complexity bounded --recovery-complexity recoverable
    parallel start --id <parallel-id> --units-base64 <base64-json-array>
    parallel reconcile --id <parallel-id> --overlap-review pass --conflict-review pass --acceptance-evidence pass --owner-approval approved

$($C.w)  Audit Commands:$($C.n)
    audit harness --profile balanced
    audit harness --profile strict --disable-check progress-log-present

$($C.w)  Flags:$($C.n)
  --json / -j                      Output as JSON

"@
}
