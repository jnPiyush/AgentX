# Frontier CLI module 'agents': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# HIRE: Scaffold a new custom agent definition
# ---------------------------------------------------------------------------

function Invoke-HireCmd {
    $agentName = Get-Flag @('-n', '--name')
    if (-not $agentName -and $Script:SubArgs.Count -gt 0 -and $Script:SubArgs[0] -notmatch '^-') {
        $agentName = $Script:SubArgs[0]
    }
    $description = Get-Flag @('-d', '--description')
    $model = Get-Flag @('-m', '--model') 'gpt-4.1'
    $role = Get-Flag @('-r', '--role') 'Engineer'

    if (-not $agentName) {
        Write-CliOutput "`n$($C.c)  Frontier Hire - Create a Custom Agent$($C.n)"
        Write-CliOutput "$($C.d)  Scaffold a new agent definition in .github/agents/$($C.n)`n"

        # Interactive prompts
        Write-CliOutput "$($C.w)  Agent display name$($C.n) $($C.d)(e.g. Security Auditor)$($C.n): " -NoNewline
        $agentName = (Read-Host).Trim()
        if (-not $agentName) { Write-CliOutput "$($C.r)  Name is required. Aborting.$($C.n)"; return }

        Write-CliOutput "$($C.w)  Description$($C.n) $($C.d)(optional, press Enter to skip)$($C.n): " -NoNewline
        $inputDesc = (Read-Host).Trim()
        if ($inputDesc) { $description = $inputDesc }

        Write-CliOutput "$($C.w)  Role$($C.n) $($C.d)[Engineer / Architect / Researcher / Analyst / DevOps / Tester / Designer]$($C.n) $($C.d)(default: Engineer)$($C.n): " -NoNewline
        $inputRole = (Read-Host).Trim()
        if ($inputRole) { $role = $inputRole }

        Write-CliOutput "$($C.w)  Model$($C.n) $($C.d)[gpt-4.1 / claude-opus-4.8 / o4-mini / gpt-4.1-mini]$($C.n) $($C.d)(default: gpt-4.1)$($C.n): " -NoNewline
        $inputModel = (Read-Host).Trim()
        if ($inputModel) { $model = $inputModel }

        Write-CliOutput ''
    }

    $agentId = $agentName.ToLower() -replace '[^a-z0-9]+', '-' -replace '^-|-$', ''
    if (-not $description) { $description = "$agentName agent for the $role role" }

    $agentsDir = Join-Path $Script:ROOT '.github' 'agents'
    if (-not (Test-Path $agentsDir)) { New-Item -ItemType Directory -Path $agentsDir -Force | Out-Null }

    $fileName = "$agentId.agent.md"
    $filePath = Join-Path $agentsDir $fileName

    if (Test-Path $filePath) {
        Write-CliOutput "$($C.y)  Agent '$agentId' already exists at $fileName.$($C.n)"
        Write-CliOutput "$($C.d)  Use a different name or delete the existing file.$($C.n)"
        $global:LASTEXITCODE = 1
        return
    }

        $content = @"
---
name: $agentName
description: "$description"
model: "$model"
tools:
    - "any"
constraints:
    - "Follow workspace coding standards"
    - "Validate all outputs before delivery"
    - "Operate within the $role domain"
---

# $agentName

**Role**: $role

## Mission

$description

## Use When

- Use this agent when the task clearly aligns to the $role role.
- Use it when $description is the main requested outcome.
- Use it when a dedicated workflow is needed instead of a generic agent response.

## Responsibilities

- Translate the request into a focused $role workflow.
- Produce concrete outputs that match the stated mission and repository conventions.
- Surface blockers, assumptions, and tradeoffs early.
- Finish with verification before delivery.

## Constraints

- Follow workspace coding standards
- Validate all outputs before delivery
- Operate within the $role domain

## Workflow

1. Clarify the requested outcome and gather the minimum context required.
2. Plan the work around the stated mission and role-specific boundaries.
3. Execute the task with outputs that stay inside the described scope.
4. Review the result for correctness, completeness, and safety before delivery.

## Deliverables

- Primary deliverables relevant to the $role role.
- Supporting notes or evidence needed to explain decisions and validation.
- Clear next steps when additional work remains outside the current scope.

## Self-Review Checklist

Before completing work, verify:

- [ ] The output directly supports the stated mission.
- [ ] The result stays inside the $role role boundaries.
- [ ] Constraints and repository conventions were followed.
- [ ] Risks, assumptions, and validation outcomes are clearly stated.
"@

    Set-Content $filePath -Value $content -Encoding utf8
    Write-CliOutput "`n$($C.g)  [PASS] Agent '$agentName' hired!$($C.n)"
    Write-CliOutput "$($C.d)  Definition: $fileName$($C.n)"
    Write-CliOutput "$($C.d)  Model: $model  |  Role: $role$($C.n)"
    Write-CliOutput "$($C.d)  Review the generated workflow sections and tailor them to your domain.$($C.n)`n"
}

# ---------------------------------------------------------------------------
# WATCH: Background daemon - polls backlog and auto-routes work
# ---------------------------------------------------------------------------

function Invoke-WatchCmd {
    $intervalMinutes = [int](Get-Flag @('--interval', '-i') '5')
    $maxConcurrent = [int](Get-Flag @('--max-concurrent', '-c') '1')
    $timeoutMinutes = [int](Get-Flag @('--timeout', '-t') '0')
    $dryRun = Test-Flag @('--dry-run', '-n')
    $execute = Test-Flag @('--execute', '-x')
    $runOnce = Test-Flag @('--once')
    $statusOnly = Test-Flag @('--status', '-s')

    if ($statusOnly) {
        $watchState = Read-JsonFile (Join-Path $FRONTIER_STATE_DIR 'state' 'watch-state.json')
        if (-not $watchState) {
            Write-CliOutput 'No watch session active.'
            return
        }
        if ($Script:JsonOutput) { $watchState | ConvertTo-Json -Depth 5; return }
        Write-CliOutput "`n$($C.c)  Watch Status$($C.n)"
        Write-CliOutput "$($C.d)  Started: $($watchState.started)$($C.n)"
        Write-CliOutput "$($C.d)  Cycles: $($watchState.cycles)$($C.n)"
        Write-CliOutput "$($C.d)  Items routed: $($watchState.itemsRouted)$($C.n)"
        Write-CliOutput "$($C.d)  Items executed: $($watchState.itemsExecuted)$($C.n)"
        Write-CliOutput "$($C.d)  Last poll: $($watchState.lastPoll)$($C.n)`n"
        return
    }

    Write-CliOutput "`n$($C.c)  Frontier Watch - Continuous Backlog Monitor$($C.n)"
    Write-CliOutput "$($C.d)  Polls backlog every $intervalMinutes minutes for unblocked work.$($C.n)"
    if ($dryRun) { Write-CliOutput "$($C.y)  DRY RUN: Will report but not execute.$($C.n)" }
    if (-not $execute) {
        Write-CliOutput "$($C.y)  REPORT MODE: Add --execute to auto-run agents on ready items.$($C.n)"
    }
    Write-CliOutput "$($C.d)  Max concurrent: $maxConcurrent  |  Timeout: $(if ($timeoutMinutes -gt 0) { "$timeoutMinutes min" } else { 'none' })$($C.n)"
    Write-CliOutput "$($C.d)  Press Ctrl+C to stop.$($C.n)`n"

    # Initialize watch state
    $watchStateFile = Join-Path $FRONTIER_STATE_DIR 'state' 'watch-state.json'
    $watchState = [PSCustomObject]@{
        started       = Get-Timestamp
        lastPoll      = $null
        cycles        = 0
        itemsRouted   = 0
        itemsExecuted = 0
        active        = $true
    }
    Write-JsonFile $watchStateFile $watchState

    $startTime = [datetime]::UtcNow

    try {
        while ($true) {
            $watchState.cycles++
            $watchState.lastPoll = Get-Timestamp

            # Poll for ready items
            $all = Get-AllIssues
            $providerInfo = Get-FrontierProviderInfo
            $usesExplicitReadyState = $providerInfo.readyUsesExplicitReadyState -or ($providerInfo.name -eq 'github' -and (Test-GitHubProjectConfigured))
            $open = if ($usesExplicitReadyState) {
                @($all | Where-Object { $_.state -eq 'open' -and $_.status -eq 'Ready' })
            } else {
                @($all | Where-Object { $_.state -eq 'open' })
            }

            $ready = @($open | Where-Object {
                @(Get-UnresolvedIssueDependencies $_ $all).Count -eq 0
            } | Sort-Object { Get-IssuePriority $_ })

            if ($ready.Count -gt 0) {
                Write-CliOutput "$($C.c)  [$((Get-Date).ToString('HH:mm:ss'))] Found $($ready.Count) ready item(s):$($C.n)"
                foreach ($item in $ready) {
                    $p = Get-IssuePriority $item
                    $pLabel = if ($p -lt 9) { "P$p" } else { '  ' }
                    $typ = Get-IssueType $item
                    $agent = switch -Regex ($typ) {
                        'epic'          { 'product-manager' }
                        'bug'           { 'engineer' }
                        'spike'         { 'architect' }
                        'devops'        { 'devops' }
                        'data-science'  { 'data-scientist' }
                        'testing'       { 'tester' }
                        'fabric'        { 'fabric-engineer' }
                        'lowcode'       { 'power-platform-builder' }
                        'powerbi'       { 'powerbi-analyst' }
                        default         { 'engineer' }
                    }
                    Write-CliOutput "    [$pLabel] #$($item.number) ($typ) $($item.title) -> $agent"
                    $watchState.itemsRouted++

                    if ($execute -and -not $dryRun) {
                        Write-CliOutput "$($C.y)    Spawning $agent for #$($item.number)...$($C.n)"
                        try {
                            . (Join-Path $Script:INSTALL_RUNTIME_DIR 'agentic-runner.ps1')
                            $params = @{
                                Agent = $agent
                                Prompt = "Work on issue #$($item.number): $($item.title)"
                                MaxIterations = 10
                                WorkspaceRoot = $Script:ROOT
                                IssueNumber = [int]$item.number
                            }
                            if (Test-Flag @('--autonomous')) { $params.InteractionMode = 'autonomous' }
                            $result = Invoke-AgenticLoop @params
                            if (Test-AgenticLoopResultSucceeded -Result $result) {
                                $watchState.itemsExecuted++
                                Write-CliOutput "$($C.g)    [PASS] #$($item.number) completed ($($result.exitReason))$($C.n)"
                            } elseif ($result -and $result.exitReason -eq 'candidate_ready') {
                                Write-CliOutput "    [PENDING] #$($item.number): candidate $($result.sessionId) awaits independent acceptance."
                                $global:LASTEXITCODE = 3
                                Write-JsonFile $watchStateFile $watchState
                                return
                            } elseif ($result -and $result.exitReason -eq 'human_required') {
                                Write-CliOutput "    [PENDING] #$($item.number): session $($result.sessionId) awaits user input; watch is paused."
                                $global:LASTEXITCODE = 2
                                Write-JsonFile $watchStateFile $watchState
                                return
                            } else {
                                $exitReason = if ($result) { [string]$result.exitReason } else { 'no-result' }
                                Write-CliOutput "$($C.r)    [FAIL] #$($item.number) did not complete ($exitReason)$($C.n)"
                            }
                        } catch {
                            Write-CliOutput "$($C.r)    [FAIL] #$($item.number) error: $($_.Exception.Message)$($C.n)"
                        }
                    }
                }
            } else {
                Write-CliOutput "$($C.d)  [$((Get-Date).ToString('HH:mm:ss'))] No ready items. Sleeping $intervalMinutes min...$($C.n)"
            }

            Write-JsonFile $watchStateFile $watchState

            if ($runOnce) { break }

            if ($timeoutMinutes -gt 0) {
                $elapsed = ([datetime]::UtcNow - $startTime).TotalMinutes
                if ($elapsed -ge $timeoutMinutes) {
                    Write-CliOutput "`n$($C.y)  Watch timeout ($timeoutMinutes min) reached. Stopping.$($C.n)"
                    break
                }
            }

            Start-Sleep -Seconds ($intervalMinutes * 60)
        }
    } finally {
        $watchState.active = $false
        Write-JsonFile $watchStateFile $watchState
        Write-CliOutput "`n$($C.d)  Watch stopped. Cycles: $($watchState.cycles) | Routed: $($watchState.itemsRouted) | Executed: $($watchState.itemsExecuted)$($C.n)"
    }
}
