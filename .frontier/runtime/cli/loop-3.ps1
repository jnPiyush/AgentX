# Frontier CLI module 'loop-3': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function ConvertFrom-LoopPassingValue([string]$Raw) {
    # An integer is the legacy single baseline; 'suite=count[,suite=count]' reports only the suites that ran.
    $value = $Raw.Trim()
    $parsed = 0
    if ($value -match '^[0-9]+$' -and [int]::TryParse($value, [ref]$parsed)) { return $parsed }

    $suites = [ordered]@{}
    foreach ($part in ($value -split ',')) {
        $pair = [regex]::Match($part.Trim(), '^([A-Za-z0-9][A-Za-z0-9._/-]*)[ \t]*=[ \t]*([0-9]+)$')
        if (-not $pair.Success -or -not [int]::TryParse($pair.Groups[2].Value, [ref]$parsed)) { return '__INVALID__' }
        $suite = $pair.Groups[1].Value.ToLowerInvariant()
        if ($suites.Contains($suite)) { return '__INVALID__' }
        $suites[$suite] = $parsed
    }
    return $suites
}

function Get-LoopPassingCount([string]$contextLabel) {
    $raw = Get-JoinedFlagValue @('--passing')
    if (-not $raw) {
        if (Test-Flag @('--passing')) {
            Write-CliOutput "$($C.r)  [FAIL] $contextLabel requires a value after --passing; omit the flag when tests are deferred.$($C.n)"
            return '__INVALID__'
        }
        return $null
    }

    $parsed = ConvertFrom-LoopPassingValue $raw
    if ($parsed -is [string]) {
        Write-CliOutput "$($C.r)  [FAIL] $contextLabel requires --passing <non-negative-integer> or <suite>=<count>[,<suite>=<count>].$($C.n)"
    }
    return $parsed
}

function Test-LoopIntegerBaseline($Baseline) {
    return [bool]($Baseline -and ($Baseline.PSObject.Properties.Name -contains 'passing') -and $null -ne $Baseline.passing -and "$($Baseline.passing)" -ne '')
}

function Test-LoopPassingBaseline {
    param(
        $Baseline,
        $CurrentPassing,
        [string]$ContextLabel
    )

    if ($null -eq $CurrentPassing) { return $true }

    $hasCount = Test-LoopIntegerBaseline $Baseline
    if ($hasCount -and $CurrentPassing -isnot [int]) {
        Write-CliOutput "$($C.r)  [FAIL] $ContextLabel requires --passing <count> because tests-baseline.json is set to $($Baseline.passing).$($C.n)"
        Write-CliOutput "$($C.d)    An integer baseline needs an integer count; per-suite counts apply only without one.$($C.n)"
        return $false
    }
    if ($hasCount -and $CurrentPassing -lt [int]$Baseline.passing) {
        Write-CliOutput "$($C.r)  [FAIL] $ContextLabel would regress passing tests: current=$CurrentPassing baseline=$($Baseline.passing).$($C.n)"
        return $false
    }

    if ($CurrentPassing -is [System.Collections.IDictionary]) {
        # Each suite is compared only with its own last count, so unaffected suites need no rerun.
        $recordedSuites = if ($Baseline -and ($Baseline.PSObject.Properties.Name -contains 'suites')) { $Baseline.suites } else { $null }
        foreach ($suite in @($CurrentPassing.Keys)) {
            $last = if ($recordedSuites) { $recordedSuites.PSObject.Properties[$suite] } else { $null }
            if ($last -and [int]$CurrentPassing[$suite] -lt [int]$last.Value) {
                Write-CliOutput "$($C.r)  [FAIL] $ContextLabel would regress passing tests for ${suite}: current=$($CurrentPassing[$suite]) last=$($last.Value).$($C.n)"
                return $false
            }
        }
    } elseif (-not $hasCount) {
        Write-CliOutput "$($C.d)  An integer count is compared only with an integer baseline (loop baseline -c <count>).$($C.n)"
    }

    return $true
}

function Save-LoopSuiteCounts($Baseline, [System.Collections.IDictionary]$Counts) {
    $suites = [ordered]@{}
    if ($Baseline -and ($Baseline.PSObject.Properties.Name -contains 'suites') -and $Baseline.suites) {
        foreach ($property in $Baseline.suites.PSObject.Properties) { $suites[$property.Name] = [int]$property.Value }
    }
    foreach ($suite in $Counts.Keys) { $suites[$suite] = [int]$Counts[$suite] }
    $record = if ($Baseline) { $Baseline } else { [PSCustomObject]@{ capturedAt = Get-Timestamp; passing = $null } }
    $record | Add-Member -NotePropertyName suites -NotePropertyValue ([PSCustomObject]$suites) -Force
    Write-JsonFile (Get-LoopBaselineFilePath) $record
}

function Invoke-LoopBaseline {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) {
        Write-CliOutput 'No loop state found. Run `frontier loop start` first.'
        return
    }

    $countRaw = Get-JoinedFlagValue @('-c', '--count')
    if (-not $countRaw) {
        $baseline = Read-LoopBaseline
        $hasCount = Test-LoopIntegerBaseline $baseline
        $pairs = @(if ($baseline -and ($baseline.PSObject.Properties.Name -contains 'suites') -and $baseline.suites) {
                $baseline.suites.PSObject.Properties | ForEach-Object { "$($_.Name)=$($_.Value)" }
            })
        if ($hasCount) { Write-CliOutput "$($C.c)  Loop baseline passing tests: $($baseline.passing)$($C.n)" }
        if ($pairs.Count -gt 0) { Write-CliOutput "$($C.c)  Suite counts: $($pairs -join ', ')$($C.n)" }
        if (-not $hasCount -and $pairs.Count -eq 0) { Write-CliOutput 'No tests baseline recorded.' }
        return
    }

    $count = ConvertFrom-LoopPassingValue $countRaw
    if ($count -is [string]) {
        Write-CliOutput "$($C.r)  [FAIL] loop baseline requires --count <non-negative-integer> or <suite>=<count>[,<suite>=<count>].$($C.n)"
        exit 1
    }
    if ($count -is [System.Collections.IDictionary]) {
        $current = Read-LoopBaseline
        if (Test-LoopIntegerBaseline $current) {
            Write-CliOutput "$($C.r)  [FAIL] This loop has an integer baseline ($($current.passing)); per-suite baselines apply only without one. Start a new loop to switch.$($C.n)"
            exit 1
        }
        # Explicit, so it may lower a suite's count after an intentional change such as removed tests.
        Save-LoopSuiteCounts $current $count
        Write-CliOutput "$($C.g)  [PASS] Suite baselines set: $(@($count.Keys | ForEach-Object { "$_=$($count[$_])" }) -join ', ').$($C.n)"
        return
    }

    $baselineFile = Get-LoopBaselineFilePath
    $baseline = [PSCustomObject]@{
        capturedAt = Get-Timestamp
        issue      = if ($state.PSObject.Properties.Name -contains 'issueNumber') { $state.issueNumber } else { $null }
        passing    = $count
        note       = 'Recorded via: frontier loop baseline -c <passing-count>. iterate/complete reject counts below baseline.'
    }
    Write-JsonFile $baselineFile $baseline
    Write-CliOutput "$($C.g)  [PASS] Loop baseline set to $count passing tests.$($C.n)"
}

function Format-LoopPreview([string]$Text, [int]$Max = 160) {
    $line = ($Text -replace '\s+', ' ').Trim()
    if ($line.Length -le $Max) { return $line }
    return $line.Substring(0, $Max - 3) + '...'
}

<#
.SYNOPSIS
  List the test files that reference implementation files changed since loop start.

.DESCRIPTION
  A test is affected when its text names a changed file by file name, path without
  extension, or a distinctive stem (compound, camelCase or 8+ characters, so words
  such as 'config' or 'API' do not match everything). The list informs the post-loop
  test offer, not execution or proof of coverage; unmatched files are reported.
#>
function Invoke-LoopAffected {
    $scope = Invoke-CodeQualityEvaluator -Mode Scope
    if (-not $scope.available -or $scope.exitCode -ne 0) {
        $scope.output | Select-Object -Last 5 | ForEach-Object { Write-CliOutput ([string]$_) }
        Write-CliOutput "$($C.r)  [FAIL] Could not list the implementation files changed since loop start.$($C.n)"
        exit 1
    }
    $changed = @($scope.result.files | ForEach-Object { [string]$_.path } | Where-Object { $_ })
    $gitAvailable = [bool](Get-Command git -ErrorAction SilentlyContinue)
    $listed = @(if ($gitAvailable) { & git -C $Script:ROOT ls-files --cached --others --exclude-standard 2>$null })
    if (-not $gitAvailable -or $LASTEXITCODE -ne 0) {
        Write-CliOutput "$($C.r)  [FAIL] loop affected needs a git workspace to find test files.$($C.n)"
        exit 1
    }
    $testPattern = '(^|/)(__tests__|[Tt]ests?|specs?)/|[._-](test|spec)s?\.[A-Za-z0-9]+$|[a-z0-9]Tests?\.[A-Za-z0-9]+$|(^|/)test_[^/]+\.py$'
    $codePattern = '\.(ps1|psm1|sh|bash|js|cjs|mjs|ts|tsx|jsx|py|cs|fs|go|rs|java|kt|rb|php|swift|c|cc|cpp)$'
    # The index still lists tracked files deleted from the working tree.
    $testFiles = @($listed | ForEach-Object { ([string]$_).Replace('\', '/') } |
        Where-Object { $_ -cmatch $testPattern -and $_ -match $codePattern -and (Test-Path -LiteralPath (Join-Path $Script:ROOT $_) -PathType Leaf) } |
        Sort-Object -Unique)

    $matchers = @(foreach ($path in $changed) {
        $tokens = @([IO.Path]::GetFileName($path))
        $withoutExtension = $path -replace '\.[^./]+$', ''
        if ($path.Contains('/')) { $tokens += $withoutExtension }
        if ($path.EndsWith('.py') -and $path.Contains('/')) { $tokens += $withoutExtension.Replace('/', '.') }
        $stem = [IO.Path]::GetFileNameWithoutExtension($path)
        if ($stem.Length -ge 8 -or $stem -match '[-_]' -or $stem -cmatch '[a-z][A-Z]') { $tokens += $stem }
        $alternation = @($tokens | Select-Object -Unique | Sort-Object Length -Descending | ForEach-Object { [regex]::Escape($_) }) -join '|'
        [PSCustomObject]@{ path = $path; regex = [regex]::new("(?<![A-Za-z0-9_-])(?:$alternation)(?![A-Za-z0-9_-])", 'IgnoreCase') }
    })
    $affected = [System.Collections.Generic.List[object]]::new()
    $skipped = 0
    foreach ($testFile in $testFiles) {
        $fullPath = Join-Path $Script:ROOT $testFile
        $content = try {
            if ((Get-Item -LiteralPath $fullPath -ErrorAction Stop).Length -le 2MB) { [IO.File]::ReadAllText($fullPath) }
        } catch { $null }
        if ($null -eq $content) { $skipped++; continue }
        $covers = @($matchers | Where-Object { $_.regex.IsMatch($content) } | ForEach-Object { $_.path })
        if ($covers.Count -gt 0) { $affected.Add([PSCustomObject]@{ path = $testFile; covers = $covers }) }
    }

    if ($Script:JsonOutput) {
        [PSCustomObject]@{ changed = $changed; testFiles = $testFiles.Count; skipped = $skipped; affected = @($affected) } | ConvertTo-Json -Depth 5 -Compress
        return
    }
    if ($changed.Count -eq 0) {
        Write-CliOutput "$($C.d)  No implementation files changed since loop start; include edited tests in the post-loop offer.$($C.n)"
        return
    }
    Write-CliOutput "$($C.c)  Affected tests: $($affected.Count) of $($testFiles.Count) test files cover $($changed.Count) changed file(s).$($C.n)"
    foreach ($entry in @($affected | Select-Object -First 25)) {
        $more = if ($entry.covers.Count -gt 3) { ', ...' } else { '' }
        Write-CliOutput "    $($entry.path)  <- $(@($entry.covers | Select-Object -First 3) -join ', ')$more"
    }
    if ($affected.Count -gt 25) { Write-CliOutput "    ... and $($affected.Count - 25) more" }
    $untested = @($changed | Where-Object { $changedPath = $_; @($affected | Where-Object { $_.covers -contains $changedPath }).Count -eq 0 })
    if ($untested.Count -gt 0) {
        $more = if ($untested.Count -gt 5) { ', ...' } else { '' }
        Write-CliOutput "$($C.y)  Not named by any test: $(@($untested | Select-Object -First 5) -join ', ')$more$($C.n)"
    }
    if ($skipped -gt 0) { Write-CliOutput "$($C.y)  Skipped $skipped test file(s) that are over 2 MB or unreadable.$($C.n)" }
    Write-CliOutput "$($C.d)  Use these candidates for the post-loop user question. This command does not run suites.$($C.n)"
}

function Invoke-LoopStart {
    $prompt = Get-Flag @('-p', '--prompt')
    if (-not $prompt) { Write-CliOutput 'Error: --prompt required'; exit 1 }
    $max = [int](Get-Flag @('-m', '--max') '20')
    $criteria = Get-Flag @('-c', '--criteria') 'TASK_COMPLETE'
    $issue = [int](Get-Flag @('-i', '--issue') '0')
    if (-not $issue) { $issue = $null }
    $role = Get-Flag @('-r', '--role') ''
    $includeExistingChanges = Test-Flag @('--include-existing-changes')
    $taskClass = Get-LoopTaskClass ([PSCustomObject]@{ prompt = $prompt; completionCriteria = $criteria; maxIterations = $max; role = $role })
    $min = Get-LoopDefaultMinIterations ([PSCustomObject]@{ prompt = $prompt; completionCriteria = $criteria; taskClass = $taskClass; maxIterations = $max })
    if ($max -lt $min) {
        Write-CliOutput "$($C.r)Error: --max must be at least $min for task class '$taskClass'.$($C.n)"
        exit 1
    }
    $budgetRaw = Get-Flag @('-b', '--budget') ''
    $budget = $null
    if ($budgetRaw) {
        $parsed = 0
        if (-not [int]::TryParse($budgetRaw, [ref]$parsed) -or $parsed -le 0) {
            Write-CliOutput "$($C.r)Error: --budget must be a positive integer (got '$budgetRaw').$($C.n)"
            exit 1
        }
        $budget = $parsed
    }

    $existing = Read-JsonFile $Script:LOOP_STATE_FILE
    $loopHealth = Get-LoopStateHealth -State $existing -ExpectedIssue $issue

    # Any loop start is always a clean reset: counter back to 1, all old history
    # archived, all old evidence cleared. A new `loop start` is the explicit signal
    # that a new task is beginning, so prior iteration counts MUST NOT leak through.
    # Agents reading loop status mid-task were getting confused by stale iteration
    # numbers and history entries from earlier work.

    if ($existing -and $existing.active) {
        $resetReason = if ($loopHealth.kind -eq 'healthy') { 'new task started' } else { $loopHealth.reason }
        $existing.active = $false
        $existing.status = 'cancelled'
        $existing.lastIterationAt = Get-Timestamp
        $existing.history = @($existing.history) + @([PSCustomObject]@{
                iteration = $existing.iteration
                timestamp = Get-Timestamp
                summary   = "Auto-reset prior loop before starting new task ($resetReason)"
                status    = 'cancelled'
                outcome   = 'fail'
            })
        # Archive the cancelled loop alongside evidence so audit history is preserved
        try {
            $archiveDir = Join-Path (Split-Path $Script:LOOP_STATE_FILE -Parent) 'loop-history'
            if (-not (Test-Path $archiveDir)) { New-Item -ItemType Directory -Path $archiveDir -Force | Out-Null }
            $stamp = (Get-Date -Format 'yyyyMMddTHHmmss')
            $archivePath = Join-Path $archiveDir "loop-$stamp.json"
            Write-JsonFile $archivePath $existing
        } catch { Write-Verbose "Loop archive failed: $_" }
        Write-CliOutput "$($C.y)  Auto-reset prior loop (was iteration $($existing.iteration), $resetReason). Counter reset to 0.$($C.n)"
    }

    # Fresh loop means fresh evidence workspace: remove archived artifacts from the
    # prior loop so a new task cannot accidentally reason over stale evidence.
    try { Reset-LoopEvidenceArtifacts } catch { Write-Verbose "Loop evidence cleanup failed: $_" }
    try { Remove-StaleStateDirectories } catch { Write-Verbose "State directory cleanup failed: $_" }

    $codeQualitySnapshot = Invoke-CodeQualityEvaluator -Mode Snapshot -IncludeExistingChanges:$includeExistingChanges
    if (-not $codeQualitySnapshot.available -or $codeQualitySnapshot.exitCode -ne 0) {
        $codeQualitySnapshot.output | ForEach-Object { Write-CliOutput ([string]$_) }
        Write-CliOutput "$($C.r)  [FAIL] Could not capture the implementation baseline for the code-quality gate.$($C.n)"
        exit 1
    }

    $state = [PSCustomObject]@{
        active             = $true
        status             = 'active'
        prompt             = $prompt
        role               = $role
        taskClass          = $taskClass
        # Provenance only. No gate reads this: it was once the key for a free-text
        # fallback, and keying enforcement on a field inside the file being
        # enforced is what made that fallback trivially restorable.
        reviewGate         = 'structured'
        iteration          = 0
        minIterations      = $min
        maxIterations      = $max
        completionCriteria = $criteria
        issueNumber        = $issue
        budgetMinutes      = $budget
        startedAt          = Get-Timestamp
        lastIterationAt    = Get-Timestamp
        codeQualityBaselineSha256 = [string]$codeQualitySnapshot.result.baselineSha256
        codeQualityScopeMode = if ($includeExistingChanges) { 'include-existing-changes' } else { 'new-changes-only' }
        coveredBaseline    = @(if (-not $includeExistingChanges) { Get-LoopCoveredSnapshot })
        history            = @([PSCustomObject]@{ iteration = 0; timestamp = Get-Timestamp; summary = 'Loop started'; status = 'in-progress'; outcome = 'partial' })
    }
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    Initialize-LoopEngineering (Get-ActiveLoopEngineeringContext $state)
    Write-JsonFile $Script:LOOP_STATE_FILE $state

    # Snapshot tests-passing baseline so iterations cannot regress passing tests.
    # The baseline file is advisory: agents/CI write the actual count via
    # `frontier loop baseline -c <count>` before iterating. Stored next to loop state.
    $baselineFile = Get-LoopBaselineFilePath
    $baseline = [PSCustomObject]@{
        capturedAt = Get-Timestamp
        issue      = $issue
        passing    = $null
        note       = 'Set via: frontier loop baseline -c <count> or <suite>=<count>. iterate/complete reject counts below the baseline; suite counts are kept per suite.'
    }
    try { Write-JsonFile $baselineFile $baseline } catch { Write-Verbose "Baseline write failed: $_" }

    Write-CliOutput "`n$($C.c)  Iterative Loop Started$($C.n)"
    Write-CliOutput "$($C.d)  Iteration: 0/$max  |  Minimum review iterations: $min  |  Criteria: $criteria$($C.n)"
    if ($role)   { Write-CliOutput "$($C.d)  Role: $role  (task class: $taskClass)$($C.n)" }
    if ($budget) { Write-CliOutput "$($C.d)  Budget: $budget minutes$($C.n)" }
    if ($issue)  { Write-CliOutput "$($C.d)  Issue: #$issue$($C.n)" }
    Write-CliOutput "`n$($C.w)  Prompt:$($C.n) $(Format-LoopPreview $prompt 200)`n"
    $guidance = @(Get-LoopIterationGuidance $taskClass)
    if ($guidance.Count -gt 0) {
        Write-CliOutput "$($C.w)  Iteration Focuses:$($C.n)"
        foreach ($g in $guidance) {
            Write-CliOutput "$($C.c)    $($g.n).$($C.n) $($g.focus)"
            Write-CliOutput "$($C.d)       Gate: $($g.gate)$($C.n)"
        }
        Write-CliOutput ''
    }
    Write-CliOutput '  Preparation: loop preflight; loop review-packet; loop reviewer-check; loop timing.'
    if ($taskClass -eq 'high-risk') {
        Write-CliOutput '  Before implementation: prepare a boundary packet with loop review-packet --stage boundary and inspect ownership, contracts, recovery and delivery layout.'
    }
}

function Invoke-LoopStatus {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) {
        if ($Script:JsonOutput) { Write-CliOutput '{"active":false}' } else { Write-CliOutput '  No active loop.' }
        return
    }
    $effectiveMinIterations = Get-LoopEffectiveMinIterations $state
    $state | Add-Member -NotePropertyName minIterations -NotePropertyValue $effectiveMinIterations -Force
    if ($Script:JsonOutput) { $state | ConvertTo-Json -Depth 5; return }

    Write-CliOutput "`n$($C.c)  Iterative Loop Status$($C.n)"
    Write-CliOutput "$($C.d)  Status: $($state.status)  |  Active: $($state.active)  |  Iteration: $($state.iteration)/$($state.maxIterations)  |  Minimum review iterations: $($state.minIterations)$($C.n)"
    Write-CliOutput "$($C.d)  Criteria: $($state.completionCriteria)$($C.n)"

    # Budget info
    $hasBudget = ($state.PSObject.Properties.Name -contains 'budgetMinutes') -and $state.budgetMinutes
    if ($hasBudget -and $state.startedAt) {
        try {
            $startTime = [datetimeoffset]::Parse($state.startedAt)
            $elapsed = ([datetimeoffset]::UtcNow - $startTime).TotalMinutes
            $remaining = [Math]::Ceiling($state.budgetMinutes - $elapsed)
            if ($remaining -le 0) {
                Write-CliOutput "$($C.r)  Budget: EXCEEDED (budget was $($state.budgetMinutes)m, elapsed $([Math]::Round($elapsed))m)$($C.n)"
            } else {
                Write-CliOutput "$($C.d)  Budget: ${remaining}m remaining of $($state.budgetMinutes)m$($C.n)"
            }
        } catch { Write-Verbose "Loop budget display failed: $_" }
    }

    # Score trend from history
    $scored = @($state.history | Where-Object { $_.PSObject.Properties.Name -contains 'harnessScore' -and $null -ne $_.harnessScore })
    if ($scored.Count -gt 0) {
        $latest = $scored[-1].harnessScore
        if ($scored.Count -ge 2) {
            $prev = $scored[-2].harnessScore
            $delta = $latest - $prev
            $arrow = if ($delta -gt 0) { "+$delta" } elseif ($delta -lt 0) { "$delta" } else { "=$delta" }
            Write-CliOutput "$($C.d)  Harness score: $latest ($arrow from prev)$($C.n)"
        } else {
            Write-CliOutput "$($C.d)  Harness score: $latest$($C.n)"
        }
    }

    # Per-iteration focus hint (active loops only)
    if ($state.active) {
        $guidanceStatus = @(Get-LoopIterationGuidance (Get-LoopTaskClass $state))
        if ($guidanceStatus.Count -gt 0) {
            $iter = [int]$state.iteration
            # After a rollback, state.iteration is set to target-1 so the next
            # 'loop iterate' lands on the target.  Display the upcoming target
            # iteration (iter+1) so the status output matches what rollback told
            # the user ("Next iterate will be recorded as iteration <target>").
            $lastEntry = if ($state.history -and @($state.history).Count -gt 0) { @($state.history)[-1] } else { $null }
            $isRolledBack = $lastEntry `
                -and ($lastEntry.PSObject.Properties.Name -contains 'status') `
                -and ($lastEntry.status -eq 'rollback')
            if ($isRolledBack -or $iter -eq 0) { $iter = $iter + 1 }
            $currentFocus = $guidanceStatus | Where-Object { $_.n -eq $iter } | Select-Object -First 1
            if (-not $currentFocus) { $currentFocus = $guidanceStatus[-1] }  # past last defined -> show final gate
            Write-CliOutput "$($C.w)  Current focus (iteration $iter):$($C.n) $($currentFocus.focus)"
            Write-CliOutput "$($C.d)  Gate: $($currentFocus.gate)$($C.n)"
        }
    }

    $loopHealth = Get-LoopStateHealth $state
    if ($loopHealth.kind -eq 'checkpoint-due') {
        Write-CliOutput "$($C.y)  Evidence checkpoint due: $($loopHealth.reason). Record fresh verification with 'frontier loop iterate'; preserve the existing history.$($C.n)"
    }
    if ($loopHealth.kind -eq 'stale') {
        Write-CliOutput "$($C.y)  Staleness: $($loopHealth.reason). Start a new loop for the current task.$($C.n)"
    }
    elseif ($loopHealth.kind -eq 'stuck') {
        Write-CliOutput "$($C.y)  Health: STUCK. $($loopHealth.reason). Reset the loop before trusting it for handoff.$($C.n)"
    }
    if ($state.status -eq 'complete' -and $loopHealth.kind -eq 'stale') {
        Write-CliOutput "$($C.y)  Completion gate: STALE. A previous completed loop does not satisfy the current task.$($C.n)"
    }
    elseif ($loopHealth.kind -eq 'checkpoint-due') {
        Write-CliOutput "$($C.y)  Completion gate: BLOCKED until a fresh evidence checkpoint and final review are recorded; no reset is required for age alone.$($C.n)"
    }
    elseif ($loopHealth.kind -eq 'stuck') {
        Write-CliOutput "$($C.y)  Completion gate: BLOCKED. Loop data is stuck and must be reset before handoff.$($C.n)"
    }
    elseif ($state.status -eq 'complete') {
        Write-CliOutput "$($C.g)  Completion gate: SATISFIED (loop already completed).$($C.n)"
        $verification = if ($state.PSObject.Properties.Name -contains 'verification') { $state.verification } else { $null }
        if ($verification) {
            $verifiedCommit = if ($verification.PSObject.Properties.Name -contains 'commit') { " at $(([string]$verification.commit).Substring(0, [Math]::Min(12, ([string]$verification.commit).Length)))" } else { '' }
            Write-CliOutput "$($C.d)  Post-loop verification: $($verification.result)$verifiedCommit ($($verification.recordedAt))$($C.n)"
            if ($state.PSObject.Properties['verificationHistory'] -and @($state.verificationHistory).Count -gt 1) {
                $verificationHistory = @($state.verificationHistory)
                Write-CliOutput "$($C.d)  Verification history: $($verificationHistory.Count) records; latest entry: $($verificationHistory[-1].result). Inspect with 'frontier loop status --json'.$($C.n)"
            }
        } else {
            Write-CliOutput "$($C.y)  Post-loop verification: not run. Record it with 'frontier loop verify --result passed|failed|declined'.$($C.n)"
        }
    }
    elseif ($state.active -and ([int]$state.iteration -lt $effectiveMinIterations)) {
        Write-CliOutput "$($C.y)  Completion gate: BLOCKED until minimum iterations are met ($($state.iteration)/$effectiveMinIterations).$($C.n)"
    }
    elseif ($state.active) {
        Write-CliOutput "$($C.y)  Completion gate: Minimum iterations met. Run 'frontier loop complete -s <summary>' only after all quality gates pass.$($C.n)"
    }
    else {
        Write-CliOutput "$($C.y)  Completion gate: NOT SATISFIED. Loop must reach status 'complete' before handoff.$($C.n)"
    }
    if ($state.history -and $state.history.Count -gt 0) {
        Write-CliOutput "`n$($C.w)  History (last 5):$($C.n)"
        $recent = $state.history | Select-Object -Last 5
        foreach ($h in $recent) {
            $outcomeVal = if ($h.PSObject.Properties.Name -contains 'outcome') { $h.outcome } else { $null }
            $markStatus = if ($h.PSObject.Properties.Name -contains 'status') { $h.status } else { '' }
            $mark = if ($markStatus -eq 'rollback') { '[BACK]' } elseif ($outcomeVal -eq 'pass') { '[PASS]' } elseif ($outcomeVal -eq 'fail') { '[FAIL]' } elseif ($markStatus -eq 'complete') { '[PASS]' } else { '[...]' }
            $scorePart = if ($h.PSObject.Properties.Name -contains 'harnessScore' -and $null -ne $h.harnessScore) { " (score: $($h.harnessScore))" } else { '' }
            Write-CliOutput "$($C.d)    $mark Iteration $($h.iteration): $(Format-LoopPreview ([string]$h.summary))$scorePart$($C.n)"
        }
    }
    Write-CliOutput ''
}
