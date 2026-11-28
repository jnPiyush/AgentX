# Frontier CLI module 'parallel': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# PARALLEL: Bounded parallel delivery
# ---------------------------------------------------------------------------

function Get-BoundedParallelDirectory {
    return $Script:BOUNDED_PARALLEL_DIR
}

function Get-BoundedParallelFilePath([string]$parallelId) {
    return Join-Path (Get-BoundedParallelDirectory) ("$parallelId.json")
}

function New-BoundedParallelId {
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmssfff')
    $suffix = [System.Guid]::NewGuid().ToString('N').Substring(0, 6)
    return "parallel-$stamp-$suffix"
}

function Format-ParallelScopeIndependence([string]$value) {
    switch ($value.Trim().ToLowerInvariant()) {
        'independent' { return 'independent' }
        'loosely-coupled' { return 'loosely-coupled' }
        'loosely_coupled' { return 'loosely-coupled' }
        'coupled' { return 'coupled' }
        default { throw "Unsupported scope independence '$value'." }
    }
}

function Format-ParallelRisk([string]$value, [string]$fieldName) {
    $normalized = $value.Trim().ToLowerInvariant()
    if ($normalized -notin @('low', 'medium', 'high')) {
        throw "Unsupported $fieldName '$value'. Use low, medium, or high."
    }
    return $normalized
}

function Format-ParallelReviewComplexity([string]$value) {
    switch ($value.Trim().ToLowerInvariant()) {
        'bounded' { return 'bounded' }
        'heightened' { return 'heightened' }
        'high' { return 'high' }
        default { throw "Unsupported review complexity '$value'. Use bounded, heightened, or high." }
    }
}

function Format-ParallelRecoveryComplexity([string]$value) {
    switch ($value.Trim().ToLowerInvariant()) {
        'recoverable' { return 'recoverable' }
        'contained' { return 'contained' }
        'high' { return 'high' }
        default { throw "Unsupported recovery complexity '$value'. Use recoverable, contained, or high." }
    }
}

function Format-TaskUnitIsolationMode([string]$value, [string]$default = 'logical') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'logical' { return 'logical' }
        'file_scoped' { return 'file_scoped' }
        'file-scoped' { return 'file_scoped' }
        'branch_scoped' { return 'branch_scoped' }
        'branch-scoped' { return 'branch_scoped' }
        'worktree_scoped' { return 'worktree_scoped' }
        'worktree-scoped' { return 'worktree_scoped' }
        default { throw "Unsupported isolation mode '$value'." }
    }
}

function Format-TaskUnitStatus([string]$value, [string]$default = 'Ready') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'ready' { return 'Ready' }
        'in progress' { return 'In Progress' }
        'in-progress' { return 'In Progress' }
        'in review' { return 'In Review' }
        'in-review' { return 'In Review' }
        'done' { return 'Done' }
        'blocked' { return 'Blocked' }
        'abandoned' { return 'Abandoned' }
        default { throw "Unsupported task-unit status '$value'." }
    }
}

function Format-TaskUnitMergeReadiness([string]$value, [string]$default = 'Not Ready') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'not ready' { return 'Not Ready' }
        'ready for review' { return 'Ready For Review' }
        'ready for reconciliation' { return 'Ready For Reconciliation' }
        'do not merge' { return 'Do Not Merge' }
        default { throw "Unsupported task-unit merge readiness '$value'." }
    }
}

function Format-ReconciliationVerdict([string]$value, [string]$fieldName) {
    switch ($value.Trim().ToLowerInvariant()) {
        'pending' { return 'pending' }
        'pass' { return 'pass' }
        'fail' { return 'fail' }
        default { throw "Unsupported $fieldName '$value'. Use pending, pass, or fail." }
    }
}

function Format-OwnerApproval([string]$value) {
    switch ($value.Trim().ToLowerInvariant()) {
        'pending' { return 'pending' }
        'approved' { return 'approved' }
        'rejected' { return 'rejected' }
        default { throw "Unsupported owner approval '$value'. Use pending, approved, or rejected." }
    }
}

function Get-BoundedParallelDecision($assessment) {
    if ($assessment.scope_independence -notin @('independent', 'loosely-coupled')) { return 'ineligible' }
    if ($assessment.dependency_coupling -ne 'low') { return 'ineligible' }
    if ($assessment.artifact_overlap -ne 'low') { return 'ineligible' }
    if ($assessment.review_complexity -ne 'bounded') { return 'ineligible' }
    if ($assessment.recovery_complexity -ne 'recoverable') { return 'ineligible' }
    return 'eligible'
}

function Get-BoundedParallelReviewLevel($assessment) {
    if ((Get-BoundedParallelDecision $assessment) -eq 'eligible') { return 'tightened' }
    return 'sequential-only'
}

function Get-BoundedParallelRuns {
    $directory = Get-BoundedParallelDirectory
    if (-not (Test-Path $directory)) { return @() }
    return @(
        Get-ChildItem -Path $directory -Filter '*.json' -File |
            ForEach-Object { Read-JsonFile $_.FullName } |
            Where-Object { $_ -and $_.PSObject.Properties['parallel_id'] }
    )
}

function Get-BoundedParallelRun([string]$parallelId) {
    if ([string]::IsNullOrWhiteSpace($parallelId)) { return $null }
    return Read-JsonFile (Get-BoundedParallelFilePath $parallelId)
}

function Save-BoundedParallelRun($run) {
    Write-JsonFile (Get-BoundedParallelFilePath ([string]$run.parallel_id)) $run
}

function Get-BoundedParallelSummary($run) {
    $units = @($run.units)
    $unitCount = @($units).Count
    $blockedCount = @($units | Where-Object {
        $_.status -in @('Blocked', 'Abandoned') -or ([string]$_.summary_signal).Trim().ToLowerInvariant() -eq 'blocked'
    }).Count
    $readyForReconciliationCount = @($units | Where-Object {
        $_.merge_readiness -eq 'Ready For Reconciliation' -and $_.status -eq 'Done' -and
        ([string]$_.summary_signal).Trim().ToLowerInvariant() -ne 'blocked'
    }).Count
    $summaryState = if ($blockedCount -gt 0) {
        'blocked'
    } elseif ($unitCount -eq 0) {
        'assessed'
    } elseif ($readyForReconciliationCount -eq $unitCount) {
        'ready-for-reconciliation'
    } else {
        'active'
    }
    $closeoutReady = $unitCount -gt 0 -and $blockedCount -eq 0 -and
        $readyForReconciliationCount -eq $unitCount -and $run.reconciliation.final_decision -eq 'passed'

    return [PSCustomObject]@{
        unit_count = $unitCount
        blocked_count = $blockedCount
        ready_for_reconciliation_count = $readyForReconciliationCount
        summary_state = $summaryState
        closeout_ready = $closeoutReady
    }
}

function ConvertTo-TaskUnits([string]$encodedUnits) {
    if ([string]::IsNullOrWhiteSpace($encodedUnits)) { throw 'Task units are required. Use --units-base64 with a JSON array.' }
    try {
        $json = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($encodedUnits))
        $parsed = ConvertFrom-Json $json -Depth 10
    } catch {
        throw 'Task units must be a valid base64-encoded JSON array.'
    }
    if ($parsed -isnot [System.Collections.IEnumerable]) {
        throw 'Task units must be a JSON array.'
    }
    $units = @()
    $index = 1
    foreach ($unit in @($parsed)) {
        $title = [string]$unit.title
        $scopeBoundary = [string]$unit.scope_boundary
        $owner = [string]$unit.owner
        $recoveryGuidance = [string]$unit.recovery_guidance
        $isolationMode = if ($unit.PSObject.Properties['isolation_mode']) { [string]$unit.isolation_mode } else { '' }
        $status = if ($unit.PSObject.Properties['status']) { [string]$unit.status } else { '' }
        $mergeReadiness = if ($unit.PSObject.Properties['merge_readiness']) { [string]$unit.merge_readiness } else { '' }
        $summarySignal = if ($unit.PSObject.Properties['summary_signal']) { [string]$unit.summary_signal } else { '' }

        if (-not $title -or -not $scopeBoundary -or -not $owner -or -not $recoveryGuidance) {
            throw 'Each task unit requires title, scope_boundary, owner, and recovery_guidance.'
        }
        $units += @([PSCustomObject]@{
            unit_id = ("unit-{0:D2}" -f $index)
            title = $title
            scope_boundary = $scopeBoundary
            owner = $owner
            isolation_mode = Format-TaskUnitIsolationMode $isolationMode
            status = Format-TaskUnitStatus $status
            merge_readiness = Format-TaskUnitMergeReadiness $mergeReadiness
            recovery_guidance = $recoveryGuidance
            summary_signal = if ($summarySignal) { $summarySignal } else { $title }
        })
        $index++
    }
    return $units
}

function New-ParallelReviewFinding($run, [string]$title, [string]$summary) {
    $directory = Get-TaskBundleFindingDirectory
    if (-not (Test-Path $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    $findingId = "FINDING-$($run.parallel_id)"
    $findingPath = Join-Path $directory "$findingId.md"
    if (-not (Test-Path $findingPath)) {
        $content = @(
            '---',
            "id: $findingId",
            "title: $title",
            "source_review: bounded-parallel:$($run.parallel_id)",
            "source_issue: $(if ($run.parent_context.issue_number) { $run.parent_context.issue_number } else { '' })",
            'severity: medium',
            'status: Backlog',
            "priority: $($run.priority)",
            'owner: engineer',
            'promotion: required',
            'suggested_type: story',
            'labels: type:story,source:bounded-parallel',
            "evidence: $((@($run.parent_context.plan_reference, $run.parallel_id) | Where-Object { $_ }) -join ',' )",
            'backlog_issue: ',
            "created: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd'))",
            "updated: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd'))",
            '---',
            '',
            "# Review Finding: $title",
            '',
            '## Summary',
            '',
            $summary,
            ''
        ) -join "`n"
        Set-Content -Path $findingPath -Value $content -Encoding utf8
    }
    return ConvertTo-RelativeWorkspacePath $findingPath
}

function Invoke-ParallelCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'list' }
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })
    switch ($action) {
        'assess' { Invoke-ParallelAssess }
        'start' { Invoke-ParallelStart }
        'list' { Invoke-ParallelList }
        'get' { Invoke-ParallelGet }
        'reconcile' { Invoke-ParallelReconcile }
        default { Write-CliOutput "Unknown parallel action: $action"; exit 1 }
    }
}

function Invoke-ParallelAssess {
    $title = Get-DecodedFlag @('-t', '--title') @('--title-base64') 'Bounded parallel delivery'
    $issueNumber = [int](Get-Flag @('-i', '--issue') '0')
    $planReference = Get-Flag @('--plan')
    try {
        $context = Resolve-TaskBundleContext -issueNumber $issueNumber -planReference $planReference
        $assessment = [PSCustomObject]@{
            scope_independence = Format-ParallelScopeIndependence (Get-Flag @('--scope-independence') 'coupled')
            dependency_coupling = Format-ParallelRisk (Get-Flag @('--dependency-coupling') 'high') 'dependency coupling'
            artifact_overlap = Format-ParallelRisk (Get-Flag @('--artifact-overlap') 'high') 'artifact overlap'
            review_complexity = Format-ParallelReviewComplexity (Get-Flag @('--review-complexity') 'high')
            recovery_complexity = Format-ParallelRecoveryComplexity (Get-Flag @('--recovery-complexity') 'high')
        }
        $assessment | Add-Member -NotePropertyName 'decision' -NotePropertyValue (Get-BoundedParallelDecision $assessment) -Force
        $assessment | Add-Member -NotePropertyName 'required_review_level' -NotePropertyValue (Get-BoundedParallelReviewLevel $assessment) -Force

        $run = [PSCustomObject]@{
            parallel_id = New-BoundedParallelId
            title = $title
            priority = 'p1'
            mode = 'opt-in'
            parent_context = [PSCustomObject]@{
                issue_number = $context.issueNumber
                issue_title = $context.issueTitle
                plan_reference = $context.planReference
                thread_id = $context.threadId
                source = $context.source
            }
            assessment = $assessment
            units = @()
            reconciliation = [PSCustomObject]@{
                state = 'pending'
                overlap_review = 'pending'
                conflict_review = 'pending'
                acceptance_evidence = 'pending'
                owner_approval = 'pending'
                follow_up_disposition = 'none'
                follow_up_references = @()
                final_decision = 'blocked'
            }
            created_at = Get-Timestamp
            updated_at = Get-Timestamp
        }
        $run | Add-Member -NotePropertyName 'parent_summary' -NotePropertyValue (Get-BoundedParallelSummary $run) -Force
        Save-BoundedParallelRun $run
        if ($Script:JsonOutput) { $run | ConvertTo-Json -Depth 10 } else { Write-CliOutput "$($C.g)Recorded bounded parallel assessment $($run.parallel_id): $($assessment.decision).$($C.n)" }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-ParallelStart {
    $parallelId = Get-Flag @('--id', '-n')
    $unitsBase64 = Get-Flag @('--units-base64')
    if ([string]::IsNullOrWhiteSpace($parallelId)) { Write-CliOutput 'Error: --id is required'; exit 1 }
    $run = Get-BoundedParallelRun $parallelId
    if (-not $run) { Write-CliOutput "Error: Bounded parallel record '$parallelId' was not found."; exit 1 }
    if ($run.assessment.decision -ne 'eligible') { Write-CliOutput "Error: Bounded parallel record '$parallelId' is ineligible and must remain sequential."; exit 1 }

    try {
        $run.units = @(ConvertTo-TaskUnits $unitsBase64)
        foreach ($field in @('state', 'overlap_review', 'conflict_review', 'acceptance_evidence', 'owner_approval')) {
            $run.reconciliation.$field = 'pending'
        }
        $run.reconciliation.final_decision = 'blocked'
        $run.updated_at = Get-Timestamp
        $run.parent_summary = Get-BoundedParallelSummary $run
        Save-BoundedParallelRun $run
        if ($Script:JsonOutput) { $run | ConvertTo-Json -Depth 10 } else { Write-CliOutput "$($C.g)Started bounded parallel run $parallelId with $(@($run.units).Count) task units.$($C.n)" }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-ParallelList {
    $runs = @(Get-BoundedParallelRuns)
    if ($Script:JsonOutput) { $runs | ConvertTo-Json -Depth 10; return }
    if ($runs.Count -eq 0) { Write-CliOutput "$($C.y)No bounded parallel records found.$($C.n)"; return }
    foreach ($run in $runs) {
        Write-CliOutput "$($run.parallel_id) [$($run.assessment.decision)] $($run.title) -> $($run.parent_summary.summary_state)"
    }
}

function Invoke-ParallelGet {
    $parallelId = Get-Flag @('--id', '-n')
    if ([string]::IsNullOrWhiteSpace($parallelId)) { Write-CliOutput 'Error: --id is required'; exit 1 }
    $run = Get-BoundedParallelRun $parallelId
    if (-not $run) { Write-CliOutput "Error: Bounded parallel record '$parallelId' was not found."; exit 1 }
    $run | ConvertTo-Json -Depth 10
}

function Invoke-ParallelReconcile {
    $parallelId = Get-Flag @('--id', '-n')
    $followUpTarget = Format-TaskBundleTargetType (Get-Flag @('--follow-up-target') 'none')
    $followUpTitle = Get-DecodedFlag @('--follow-up-title') @('--follow-up-title-base64')
    $followUpSummary = Get-DecodedFlag @('--follow-up-summary') @('--follow-up-summary-base64')
    if ([string]::IsNullOrWhiteSpace($parallelId)) { Write-CliOutput 'Error: --id is required'; exit 1 }

    $run = Get-BoundedParallelRun $parallelId
    if (-not $run) { Write-CliOutput "Error: Bounded parallel record '$parallelId' was not found."; exit 1 }

    try {
        $run.reconciliation.overlap_review = Format-ReconciliationVerdict (Get-Flag @('--overlap-review') 'pending') 'overlap review'
        $run.reconciliation.conflict_review = Format-ReconciliationVerdict (Get-Flag @('--conflict-review') 'pending') 'conflict review'
        $run.reconciliation.acceptance_evidence = Format-ReconciliationVerdict (Get-Flag @('--acceptance-evidence') 'pending') 'acceptance evidence'
        $run.reconciliation.owner_approval = Format-OwnerApproval (Get-Flag @('--owner-approval') 'pending')

        $summary = Get-BoundedParallelSummary $run
        $allUnitsReady = $summary.unit_count -gt 0 -and $summary.blocked_count -eq 0 -and
            $summary.ready_for_reconciliation_count -eq $summary.unit_count
        $passed = (
            $run.reconciliation.overlap_review -eq 'pass' -and
            $run.reconciliation.conflict_review -eq 'pass' -and
            $run.reconciliation.acceptance_evidence -eq 'pass' -and
            $run.reconciliation.owner_approval -eq 'approved' -and
            $allUnitsReady
        )
        $run.reconciliation.final_decision = if ($passed) { 'passed' } else { 'blocked' }
        $run.reconciliation.state = if ($passed) { 'passed' } else { 'blocked' }

        if (-not $passed -and $followUpTarget -ne 'none' -and $followUpTitle) {
            $reference = ''
            $followUpBody = if ($followUpSummary) { $followUpSummary } else { $followUpTitle }
            switch ($followUpTarget) {
                'story' {
                    $issue = New-FrontierIssue $followUpTitle $followUpBody @('type:story', 'source:bounded-parallel')
                    $reference = "#$($issue.number)"
                }
                'feature' {
                    $issue = New-FrontierIssue $followUpTitle $followUpBody @('type:feature', 'source:bounded-parallel')
                    $reference = "#$($issue.number)"
                }
                'review-finding' {
                    $findingSummary = if ($followUpSummary) { $followUpSummary } else { 'Parallel reconciliation follow-up.' }
                    $reference = New-ParallelReviewFinding $run $followUpTitle $findingSummary
                }
            }
            if ($reference) {
                $run.reconciliation.follow_up_disposition = 'captured'
                $run.reconciliation.follow_up_references = @($run.reconciliation.follow_up_references) + @($reference)
            }
        }

        $run.updated_at = Get-Timestamp
        $run.parent_summary = Get-BoundedParallelSummary $run
        Save-BoundedParallelRun $run
        if ($Script:JsonOutput) { $run | ConvertTo-Json -Depth 10 } else { Write-CliOutput "$($C.g)Reconciled bounded parallel run $parallelId -> $($run.reconciliation.final_decision).$($C.n)" }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}
