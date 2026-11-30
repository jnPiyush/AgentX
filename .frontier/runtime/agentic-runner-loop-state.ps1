# Loop state and research-first checks: part of agentic-runner.ps1, dot-sourced in order by it.

function Read-LoopState {
    param([string]$WorkspaceRoot)

    if (-not $WorkspaceRoot) { return $null }

    $statePath = Join-Path (Get-FrontierStateDirectory $WorkspaceRoot) 'state' 'loop-state.json'
    try {
        if (-not (Test-Path $statePath)) { return $null }
        return Get-Content $statePath -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
    } catch {
        Write-Verbose "Failed to read loop state from $statePath. $_"
        return $null
    }
}

function Write-LoopState {
    param(
        [string]$WorkspaceRoot,
        $State
    )

    if (-not $WorkspaceRoot -or -not $State) { return }

    $stateDir = Join-Path (Get-FrontierStateDirectory $WorkspaceRoot) 'state'
    $statePath = Join-Path $stateDir 'loop-state.json'
    if (-not (Test-Path $stateDir)) {
        New-Item -ItemType Directory -Path $stateDir -Force | Out-Null
    }

    $State | ConvertTo-Json -Depth 20 | Set-Content $statePath -Encoding utf8
}

function Get-LoopStateLastTouchedUtc {
    param($State)

    if (-not $State) { return $null }

    foreach ($propertyName in @('lastIterationAt', 'startedAt')) {
        if (-not ($State.PSObject.Properties.Name -contains $propertyName)) { continue }
        $rawValue = $State.$propertyName
        if (-not $rawValue) { continue }

        try {
            if ($rawValue -is [datetime]) {
                $parsedDate = [datetime]$rawValue
                if ($parsedDate.Kind -eq [System.DateTimeKind]::Unspecified) {
                    $parsedDate = [datetime]::SpecifyKind($parsedDate, [System.DateTimeKind]::Utc)
                }
                return ([datetimeoffset]$parsedDate).ToUniversalTime()
            }

            return ([datetimeoffset]::Parse(
                [string]$rawValue,
                [cultureinfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::RoundtripKind)).ToUniversalTime()
        } catch {
            continue
        }
    }

    return $null
}

function Get-LoopStateSyncStaleReason {
    param(
        $State,
        [int]$ExpectedIssueNumber = 0
    )

    if (-not $State) { return $null }

    if ($ExpectedIssueNumber -gt 0 -and ($State.PSObject.Properties.Name -contains 'issueNumber') -and $State.issueNumber) {
        try {
            if ([int]$State.issueNumber -ne $ExpectedIssueNumber) {
                return "loop belongs to issue #$($State.issueNumber), not #$ExpectedIssueNumber"
            }
        } catch {
            return 'loop issue number is invalid'
        }
    }

    $lastTouched = Get-LoopStateLastTouchedUtc $State
    if (-not $lastTouched) {
        return 'loop timestamp is missing or invalid'
    }

    $ageHours = ([datetimeoffset]::UtcNow - $lastTouched).TotalHours
    if ($ageHours -ge 8) {
        return ('loop last updated {0:N1} hours ago' -f $ageHours)
    }

    return $null
}

function Get-EffectiveLoopMinIterationCount {
    param($State)

    if (-not $State) { return 0 }

    $taskClass = Get-LoopTaskClassFromState -State $State
    $defaultMin = switch ($taskClass) {
        'high-risk'        { $Script:DEFAULT_HIGH_RISK_LOOP_MIN_ITERATIONS }
        'complex-delivery' { $Script:DEFAULT_COMPLEX_LOOP_MIN_ITERATIONS }
        'auto-fix-review'  { $Script:DEFAULT_AUTO_FIX_LOOP_MIN_ITERATIONS }
        'agent-x'          { $Script:DEFAULT_AGENT_X_LOOP_MIN_ITERATIONS }
        default            { $Script:DEFAULT_STANDARD_LOOP_MIN_ITERATIONS }
    }

    $storedMin = 0
    if (($State.PSObject.Properties.Name -contains 'minIterations') -and $State.minIterations) {
        try { $storedMin = [int]$State.minIterations } catch { $storedMin = 0 }
    }

    return [Math]::Max($storedMin, $defaultMin)
}

function Get-LoopTaskClassFromState {
    param($State)

    if (-not $State) { return 'standard' }

    $explicitTaskClass = ''
    if ($State.PSObject.Properties.Name -contains 'taskClass' -and $State.taskClass) {
        $explicitTaskClass = ([string]$State.taskClass).Trim().ToLowerInvariant()
    }

    if ($explicitTaskClass -eq 'high-risk') { return 'high-risk' }

    $fingerprint = @(
        if ($State.PSObject.Properties.Name -contains 'taskType') { [string]$State.taskType } else { '' }
        if ($State.PSObject.Properties.Name -contains 'prompt') { [string]$State.prompt } else { '' }
        if ($State.PSObject.Properties.Name -contains 'completionCriteria') { [string]$State.completionCriteria } else { '' }
    ) -join "`n"
    $normalized = $fingerprint.ToLowerInvariant()

    if ($normalized -match '\b(secur(?:ity|e|ed|ing)?|auth(?:entication|enticate(?:d|s)?|enticating|orization|orize(?:d|s)?|orizing)?|credential(?:s)?|password(?:s)?|passphrase(?:s)?|secret(?:s)?|jwt|oauth|oidc|api[- ]?key(?:s)?|cryptograph(?:y|ic|ically)?|encrypt(?:s|ed|ing|ion)?|decrypt(?:s|ed|ing|ion)?|cipher(?:s)?|payment(?:s)?|billing|financial|migrat(?:e|es|ed|ing|ion|ions)|database schema|production|releas(?:e|es|ed|ing)?|deploy(?:s|ed|ing|ment|ments)?|rollback(?:s)?|infrastructure|rbac|permission(?:s)?|compliance|privacy|pii|breaking change|hotfix(?:es)?)\b|\bsession[- ]?(handling|management|token|cookie|auth(?:entication|orization)?)\b') {
        return 'high-risk'
    }

    if ($explicitTaskClass -eq 'complex-delivery') { return 'complex-delivery' }
    if ($explicitTaskClass -eq 'standard') { return 'standard' }
    if ($explicitTaskClass -eq 'auto-fix-review') { return 'auto-fix-review' }
    if ($explicitTaskClass -eq 'agent-x') { return 'agent-x' }

    $role = if ($State.PSObject.Properties.Name -contains 'role') { ([string]$State.role).Trim().ToLowerInvariant() } else { '' }
    switch -Regex ($role) {
        '^(auto-fix-reviewer|auto-fix|reviewer-auto)$' { return 'auto-fix-review' }
        '^(autonomous|frontier|frontier-auto|frontier orchestration fde|frontier e2e sdlc)$' { return 'agent-x' }
        '^(engineer|implementation)$' { return 'complex-delivery' }
    }

    if ($normalized -match '\b(auto-fix|auto fix|apply safe fix|apply.*fixes|reviewer.*fix|fix.*review)\b') {
        return 'auto-fix-review'
    }

    if ($normalized -match '\b(autonomous|orchestrat|classify.*route)\b') {
        return 'agent-x'
    }

    if ($normalized -match '\b(bug|hotfix|regression|prd|product requirement|tech spec|technical spec|specification|adr|architecture doc|review|brainstorm|clarification|docs|documentation)\b') {
        return 'standard'
    }

    if ($normalized -match '\b(implement|implementation|build|create|ship|refactor|feature|endpoint|component|screen|prototype|wireframe|ux|ui|frontend|backend|model|training|data science|evaluation pipeline|notebook|agent|workflow|all_tests_passing|coverage)\b') {
        return 'complex-delivery'
    }

    return 'standard'
}

function Get-RunnerSelfReviewMinIteration {
    param(
        [string]$AgentName,
        [string]$Prompt,
        $LoopState,
        [int]$MaxReviewerIterations,
        $ConfiguredMinimum = $null
    )

    if ($null -ne $ConfiguredMinimum -and [int]$ConfiguredMinimum -gt 0) {
        return [Math]::Min(
            [Math]::Max([int]$ConfiguredMinimum, $Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS),
            [Math]::Max($MaxReviewerIterations, $Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS))
    }

    return $Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS
}

function Sync-AgenticLoopState {
    param(
        [string]$WorkspaceRoot,
        [int]$IssueNumber,
        [int]$Iterations,
        [string]$ExitReason,
        [string]$FinalText,
        $SelfReview,
        [switch]$SkipLoopStateSync
    )

    if ($SkipLoopStateSync -or -not $WorkspaceRoot) { return }

    $state = Read-LoopState -WorkspaceRoot $WorkspaceRoot
    if (-not $state -or -not $state.active) { return }

    $staleReason = Get-LoopStateSyncStaleReason -State $state -ExpectedIssueNumber $IssueNumber
    if ($staleReason) { return }

    $timestamp = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
    $effectiveIterations = [Math]::Max([int]$state.iteration, [Math]::Max($Iterations, 1))
    $summaryPreview = Get-BoundedPreview -Text (([string]$FinalText -replace '\s+', ' ').Trim()) -MaxChars 140
    $historyStatus = 'in-progress'
    $historyOutcome = 'partial'
    $summary = ''

    switch ($ExitReason) {
        'text_response' {
            $minimumIterations = Get-EffectiveLoopMinIterationCount -State $state
            if ($effectiveIterations -lt $minimumIterations) {
                # Preserve the actual number of passes. Inflating the counter here
                # let a low self-review maximum fabricate the mandatory five
                # quality iterations in durable state.
                $state.iteration = $effectiveIterations
                $state.active = $true
                $state.status = 'active'
                $state.lastIterationAt = $timestamp
                $historyStatus = 'in-progress'
                $historyOutcome = 'partial'
                $summary = "Agentic run produced a response before the minimum quality iterations were met ($effectiveIterations/$minimumIterations)."
            } else {
                $state.iteration = $effectiveIterations
                # The runner's self-review is evidence, not the independent
                # verdict required by loop complete. Keep the loop active so an
                # attributable reviewer can append that verdict through the CLI.
                $state.active = $true
                $state.status = 'active'
                if ([int]$state.maxIterations -le $effectiveIterations) {
                    $state.maxIterations = $effectiveIterations + 1
                }
                $state.lastIterationAt = $timestamp
                $historyStatus = 'iterated'
                $historyOutcome = 'pass'
                $summary = if ($summaryPreview) {
                    "Agentic run completed its work and self-review; independent review is required. $summaryPreview"
                } else {
                    'Agentic run completed its work and self-review; independent review is required.'
                }
            }
        }
        'human_required' {
            $state.iteration = $effectiveIterations
            $state.lastIterationAt = $timestamp
            $summary = 'Agentic run paused for human clarification.'
        }
        default {
            $state.iteration = $effectiveIterations
            $state.lastIterationAt = $timestamp
            $historyOutcome = if ($ExitReason -eq 'empty_response') { 'partial' } else { 'fail' }
            $summary = "Agentic run ended with $ExitReason."
        }
    }

    $history = if (($state.PSObject.Properties.Name -contains 'history') -and $state.history) {
        @($state.history)
    } else {
        @()
    }
    $updatedHistory = @($history)
    $historyRecord = [PSCustomObject]@{
        iteration = $state.iteration
        timestamp = $timestamp
        summary   = $summary
        status    = $historyStatus
        outcome   = $historyOutcome
    }
    if ($historyOutcome -eq 'pass' -and $SelfReview) {
        # Recorded under 'selfReview', deliberately NOT 'review': a self-review is
        # evidence, not an approval. Writing it as a review record would either
        # mint the verdict the gate exists to demand from an independent reviewer,
        # or (with a non-approving verdict) permanently trap the loop in a state
        # only hand-editing could clear.
        $historyRecord | Add-Member -NotePropertyName selfReview -NotePropertyValue ([PSCustomObject]@{
            approved   = [bool]$SelfReview.approved
            reviewer   = 'agentic-runner-self-review'
            high       = [int]$SelfReview.high
            medium     = [int]$SelfReview.medium
            low        = [int]$SelfReview.low
            recordedAt = $timestamp
        }) -Force
    }
    $updatedHistory += $historyRecord
    $state.history = $updatedHistory

    Write-LoopState -WorkspaceRoot $WorkspaceRoot -State $state
}

function Test-IsResearchReadOnlyTool([string]$ToolName) {
    return $ToolName -in @('file_read', 'grep_search', 'list_dir', 'repository_context')
}

function Test-IsResearchMutationTool([string]$ToolName) {
    return $ToolName -in @('file_write', 'file_edit')
}

function Test-AgenticLoopResultSucceeded($Result) {
    return $null -ne $Result -and ([string]$Result.exitReason -ceq 'text_response')
}

function Test-ResearchFirstToolUse {
    param(
        [string]$Mode,
        [int]$ExplorationCount,
        [string]$ToolName
    )

    $result = @{
        blocked = $false
        explorationDelta = 0
        reason = ''
    }

    if ($Mode -eq 'off') {
        return $result
    }

    if (Test-IsResearchReadOnlyTool -ToolName $ToolName) {
        $result.explorationDelta = 1
        return $result
    }

    if ($Mode -eq 'enforced' -and (Test-IsResearchMutationTool -ToolName $ToolName) -and $ExplorationCount -lt $Script:RESEARCH_FIRST_MIN_STEPS) {
        $result.blocked = $true
        $result.reason = "Research-first mode requires at least $($Script:RESEARCH_FIRST_MIN_STEPS) read-only exploration steps before '$ToolName'."
    }

    return $result
}
