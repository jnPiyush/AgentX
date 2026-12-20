# Frontier CLI module 'loop-verify': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

<#
.SYNOPSIS
  Evaluate the commit-time loop gate and exit 0 (pass) or 1 (block).

.DESCRIPTION
  The pre-commit hook delegates here instead of parsing loop-state.json with
  grep and sed. Review metadata and current source must both remain valid.
#>
function Invoke-LoopGateCheck {
    param([switch]$ReturnOnSuccess)

    $staged = (Test-Flag @('--staged', '--accept-staged'))
    if ($staged) {
        if (Test-Flag @('--accept-staged')) {
            Remove-Item -LiteralPath (Join-Path (Get-LoopStateDirectory) 'loop-commit-acceptance.json') -Force -ErrorAction SilentlyContinue
        }
        try {
            if (Test-Flag @('--accept-staged')) { $stagedTree = (Invoke-LoopGit @('write-tree')).Trim() }
            $stagedScope = @(Get-LoopCoveredSnapshot -Staged)
        }
        catch { Write-CliOutput "BLOCK: cannot inspect staged scope: $_"; exit 1 }
        if ($stagedScope.Count -eq 0) {
            if (Test-Flag @('--accept-staged')) {
                Remove-Item -LiteralPath (Join-Path (Get-LoopStateDirectory) 'loop-commit-acceptance.json') -Force -ErrorAction SilentlyContinue
            }
            Write-CliOutput 'PASS: staged scope is exempt; no engineering evidence consumed'
            exit 0
        }
    }
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) {
        Write-CliOutput 'BLOCK: no quality loop found'
        exit 1
    }

    $status = if ($state.PSObject.Properties.Name -contains 'status') { [string]$state.status } else { '' }
    $consumed = ($state.PSObject.Properties.Name -contains 'loopConsumed') -and [bool]$state.loopConsumed
    if ($status -cne 'complete') {
        Write-CliOutput "BLOCK: quality loop status is '$status', not 'complete'"
        exit 1
    }
    if ($consumed) {
        Write-CliOutput 'BLOCK: quality loop was already consumed by a prior commit'
        exit 1
    }
    if (Test-Path -LiteralPath (Join-Path $Script:FRONTIER_STATE_DIR 'state' 'hydrafusion') -PathType Container) {
        try {
            . (Join-Path $Script:INSTALL_RUNTIME_DIR 'hydrafusion/engine.ps1')
            Assert-HydraFusionLoopDelivery -WorkspaceRoot $Script:ROOT -LoopState $state
        } catch {
            Write-CliOutput "BLOCK: $($_.Exception.Message)"
            exit 1
        }
    }

    $loopHealth = Get-LoopStateHealth -State $state
    if ($loopHealth.kind -ne 'healthy') {
        Write-CliOutput "BLOCK: quality loop is $($loopHealth.kind) ($($loopHealth.reason))"
        exit 1
    }

    $minIterations = [int](Get-LoopEffectiveMinIterations $state)
    $iteration = if ($state.PSObject.Properties.Name -contains 'iteration') { [int]$state.iteration } else { 0 }
    if ($iteration -lt $minIterations) {
        Write-CliOutput "BLOCK: quality loop completed below minimum iterations ($iteration/$minIterations)"
        exit 1
    }

    if (-not (Test-LoopHasSubagentReviewIteration $state)) {
        Write-CliOutput 'BLOCK: quality loop is missing a subagent reviewer pass'
        exit 1
    }

    $latestReviewEntry = Get-LoopLatestReviewEntry $state
    $latestReview = if ($latestReviewEntry) { Get-LoopReviewRecord $latestReviewEntry } else { $null }
    if (-not $latestReview) {
        Write-CliOutput 'BLOCK: quality loop is missing a subagent reviewer pass'
        exit 1
    }
    if ([string]$latestReview.verdict -cne 'approved') {
        Write-CliOutput "BLOCK: latest reviewer verdict is '$($latestReview.verdict)'"
        exit 1
    }

    $reviewHigh = 0
    $reviewMedium = 0
    foreach ($severity in @('high', 'medium')) {
        if ($latestReview.PSObject.Properties.Name -notcontains $severity) {
            Write-CliOutput 'BLOCK: reviewer record is missing HIGH/MEDIUM counts'
            exit 1
        }
        $rawCount = $latestReview.$severity
        $parsedCount = 0
        if ($null -eq $rawCount -or $rawCount -is [string] -or
            -not [int]::TryParse([string]$rawCount, [ref]$parsedCount) -or $parsedCount -lt 0) {
            Write-CliOutput 'BLOCK: reviewer record is missing HIGH/MEDIUM counts'
            exit 1
        }
        if ($severity -eq 'high') { $reviewHigh = $parsedCount } else { $reviewMedium = $parsedCount }
    }
    if (($latestReview.PSObject.Properties.Name -notcontains 'reviewer') -or
        [string]::IsNullOrWhiteSpace([string]$latestReview.reviewer)) {
        Write-CliOutput 'BLOCK: reviewer record is missing a reviewer id'
        exit 1
    }
    if ($reviewHigh -gt 0 -or $reviewMedium -gt 0) {
        Write-CliOutput "BLOCK: reviewer recorded $reviewHigh HIGH and $reviewMedium MEDIUM finding(s)"
        exit 1
    }

    $historyEntries = @($state.history)
    $lastWorkIndex = $historyEntries.Count - 1
    while ($lastWorkIndex -ge 0 -and
           (Test-LoopCompletionEntry $historyEntries[$lastWorkIndex]) -and
           (-not (Get-LoopReviewRecord $historyEntries[$lastWorkIndex]))) {
        $lastWorkIndex--
    }
    $reviewIndex = -1
    for ($index = 0; $index -lt $historyEntries.Count; $index++) {
        if ([object]::ReferenceEquals($historyEntries[$index], $latestReviewEntry)) { $reviewIndex = $index }
    }
    if ($reviewIndex -ne $lastWorkIndex) {
        Write-CliOutput 'BLOCK: work was recorded after the approved review'
        exit 1
    }

    try { Assert-LoopReviewCurrent $state }
    catch { Write-CliOutput "BLOCK: $($_.Exception.Message)"; exit 1 }

    if ($staged) {
        if ($latestReviewEntry.PSObject.Properties.Name -notcontains 'coveredScope' -or
            (ConvertTo-LoopScopeJson $latestReviewEntry.coveredScope) -cne (ConvertTo-LoopScopeJson $stagedScope)) {
            Write-CliOutput 'BLOCK: staged covered scope does not match approved evidence (legacy approvals require scoped review)'
            exit 1
        }
        $reviewPath = [string]$latestReviewEntry.evidence
        if (-not $reviewPath -or -not (Test-Path -LiteralPath $reviewPath -PathType Leaf) -or
            (Get-FileHash -LiteralPath $reviewPath -Algorithm SHA256).Hash -cne [string]$latestReviewEntry.evidenceSha256) {
            Write-CliOutput 'BLOCK: approved review evidence is missing or changed'
            exit 1
        }
        if (Test-Flag @('--accept-staged')) {
            try {
                $acceptedTree = (Invoke-LoopGit @('write-tree')).Trim()
                if ($acceptedTree -cne $stagedTree) { throw 'Index changed during covered scope acceptance.' }
                Write-JsonFile (Join-Path (Get-LoopStateDirectory) 'loop-commit-acceptance.json') ([ordered]@{
                    tree = $acceptedTree
                    stateSha256 = (Get-FileHash -LiteralPath $Script:LOOP_STATE_FILE -Algorithm SHA256).Hash
                })
            } catch {
                Write-CliOutput "BLOCK: cannot accept staged scope: $_"
                exit 1
            }
        }
    }
    Write-CliOutput "PASS: quality loop complete, approved by $($latestReview.reviewer) with zero HIGH and MEDIUM findings"
    if ($ReturnOnSuccess) { return }
    exit 0
}

function Invoke-LoopCancel {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state -or -not $state.active) { Write-CliOutput 'No active loop.'; return }
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $null = Set-LoopEngineeringPhase (Get-ActiveLoopEngineeringContext $state) -Stop -Source 'cancel'
    $state.active = $false; $state.status = 'cancelled'; $state.lastIterationAt = Get-Timestamp
    $state.history = @($state.history) + @([PSCustomObject]@{ iteration = $state.iteration; timestamp = Get-Timestamp; summary = 'Cancelled'; status = 'cancelled'; outcome = 'fail' })
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    Write-CliOutput "$($C.y)  Loop cancelled at iteration $($state.iteration).$($C.n)"
}

function Invoke-LoopVerify {
    # Records the post-completion test-suite outcome separately from history so
    # approval-binding checks keep reading only work and completion entries.
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state -or $state.status -ne 'complete') {
        Write-CliOutput "$($C.r)  [FAIL] loop verify needs a completed loop. Run 'frontier loop complete' first.$($C.n)"
        exit 1
    }
    $result = ([string](Get-Flag @('-r', '--result') '')).Trim().ToLowerInvariant()
    if ($result -notin @('passed', 'failed', 'declined')) {
        Write-CliOutput "$($C.r)  [FAIL] Use --result passed|failed|declined.$($C.n)"
        exit 1
    }
    $verification = [ordered]@{ result = $result; recordedAt = Get-Timestamp }
    $command = [string](Get-Flag @('--command') '')
    if ($command) { $verification.command = $command }
    if ($result -ne 'declined') {
        $evidencePath = [string](Get-Flag @('-e', '--evidence') '')
        $evidenceAbs = if (-not $evidencePath) { $null } elseif ([IO.Path]::IsPathRooted($evidencePath)) { $evidencePath } else { Join-Path (Get-Location) $evidencePath }
        if (-not $evidenceAbs -or -not (Test-Path -LiteralPath $evidenceAbs -PathType Leaf)) {
            Write-CliOutput "$($C.r)  [FAIL] '$result' needs -e <test-output-log> pointing to an existing file.$($C.n)"
            exit 1
        }
        if (-not (Test-LoopEvidenceFreshness -EvidencePath $evidenceAbs -State $state -ContextLabel 'loop verify')) { exit 1 }
        $archDir = Join-Path (Get-LoopStateDirectory) 'loop-evidence/verify'
        if (-not (Test-Path -LiteralPath $archDir)) { New-Item -ItemType Directory -Path $archDir -Force | Out-Null }
        $archived = Join-Path $archDir ('{0}-{1}-{2}' -f (Get-Date -Format 'yyyyMMddTHHmmssfff'), [guid]::NewGuid().ToString('N'), [IO.Path]::GetFileName($evidenceAbs))
        Copy-Item -LiteralPath $evidenceAbs -Destination $archived -Force
        $verification.evidence = $archived
        $verification.evidenceSha256 = (Get-FileHash -LiteralPath $archived -Algorithm SHA256).Hash
    }
    $head = if (Get-Command git -ErrorAction SilentlyContinue) { git -C $Script:ROOT rev-parse HEAD 2>$null } else { $null }
    if ($head -and $LASTEXITCODE -eq 0) {
        $verification.commit = ([string]$head).Trim()
        $verification.worktreeDirty = [bool](git -C $Script:ROOT status --porcelain 2>$null)
    }
    $previousVerification = if ($state.PSObject.Properties['verification']) { $state.verification } else { $null }
    $verificationHistory = @()
    if ($state.PSObject.Properties['verificationHistory']) {
        $verificationHistory = @($state.verificationHistory)
    } elseif ($previousVerification) {
        $verificationHistory = @($previousVerification)
    }
    $state | Add-Member -NotePropertyName verificationHistory -NotePropertyValue ($verificationHistory + @([PSCustomObject]$verification)) -Force
    # A declined rerun is not a new test result and must not hide an earlier failure.
    if ($result -ne 'declined' -or -not $previousVerification -or $previousVerification.result -eq 'declined') {
        $state | Add-Member -NotePropertyName verification -NotePropertyValue ([PSCustomObject]$verification) -Force
    }
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    $color = if ($result -eq 'passed') { $C.g } elseif ($result -eq 'failed') { $C.r } else { $C.y }
    Write-CliOutput "$color  Post-loop verification recorded: $result$($C.n)"
    if ($result -eq 'declined') { Write-CliOutput "$($C.d)  Declined means the suite was not run; it is not a pass.$($C.n)" }
}
