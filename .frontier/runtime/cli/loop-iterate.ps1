# Frontier CLI module 'loop-iterate': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

<#
.SYNOPSIS
  Build a structured reviewer record from --verdict / --reviewer / severity flags.

.OUTPUTS
  $null when no reviewer flags were supplied, '__INVALID__' on a bad value, or
  the reviewer record object to attach to the iteration.
#>
function Get-LoopReviewFlagRecord {
    $verdictRaw = Get-Flag @('--verdict') ''
    $reviewer = Get-Flag @('--reviewer') ''
    # A trailing '--verdict' with no value would otherwise read as "no reviewer
    # flags at all" and silently drop the review pass with exit code 0.
    if ([string]::IsNullOrWhiteSpace($verdictRaw) -and ($Script:SubArgs -contains '--verdict')) {
        Write-CliOutput "$($C.r)  [FAIL] --verdict requires a value: 'approved' or 'changes-requested'.$($C.n)"
        return '__INVALID__'
    }
    $counts = @{}
    $supplied = @{}
    foreach ($severity in @('high', 'medium', 'low')) {
        $raw = Get-Flag @("--$severity") ''
        # Presence is decided on the STRING, not truthiness: a numeric 0 arriving
        # from a launcher that coerced the argument would otherwise look omitted,
        # and zero findings is exactly the value a clean review must record.
        $rawText = [string]$raw
        $supplied[$severity] = -not [string]::IsNullOrWhiteSpace($rawText)
        if (-not $supplied[$severity]) { $counts[$severity] = 0; continue }
        $parsed = 0
        if (-not [int]::TryParse($rawText, [ref]$parsed) -or $parsed -lt 0) {
            Write-CliOutput "$($C.r)  [FAIL] --$severity requires a non-negative integer.$($C.n)"
            return '__INVALID__'
        }
        $counts[$severity] = $parsed
    }

    $hasFindings = @($counts.Values | Where-Object { $_ -gt 0 }).Count -gt 0
    if (-not $verdictRaw) {
        if ($reviewer -or $hasFindings) {
            Write-CliOutput "$($C.r)  [FAIL] --verdict <approved|changes-requested> is required when recording reviewer findings.$($C.n)"
            return '__INVALID__'
        }
        return $null
    }

    $verdict = switch ($verdictRaw.Trim().ToLowerInvariant()) {
        'approved' { 'approved' }
        'changes-requested' { 'changes-requested' }
        'changes_requested' { 'changes-requested' }
        default { '' }
    }
    if (-not $verdict) {
        Write-CliOutput "$($C.r)  [FAIL] --verdict must be 'approved' or 'changes-requested'.$($C.n)"
        return '__INVALID__'
    }

    # An omitted count would otherwise record a zero-findings claim the reviewer
    # never made, so both blocking severities must be stated explicitly.
    foreach ($severity in @('high', 'medium')) {
        if (-not $supplied[$severity]) {
            Write-CliOutput "$($C.r)  [FAIL] --$severity is required with --verdict so the finding count is stated, not assumed.$($C.n)"
            return '__INVALID__'
        }
    }

    # An attributable reviewer is part of the evidence: an anonymous verdict
    # cannot be traced back to who or what produced it.
    if ([string]::IsNullOrWhiteSpace($reviewer)) {
        Write-CliOutput "$($C.r)  [FAIL] --reviewer <id> is required with --verdict so the review is attributable.$($C.n)"
        return '__INVALID__'
    }

    return [PSCustomObject]@{
        verdict = $verdict
        reviewer = $reviewer.Trim()
        high = $counts['high']
        medium = $counts['medium']
        low = $counts['low']
        recordedAt = Get-Timestamp
    }
}

function Get-LoopRecoveryAdvice {
    param($State, [string]$Summary, $Preflight)

    $failedEntries = @($State.history | Where-Object {
        $null -ne $_ -and $_.PSObject.Properties['outcome'] -and [string]$_.outcome -eq 'fail' -and
        (-not $_.PSObject.Properties['status'] -or [string]$_.status -ne 'rollback')
    })
    $priorRules = @($failedEntries | Where-Object { $_.PSObject.Properties['recoveryRule'] } | ForEach-Object { [string]$_.recoveryRule })
    $normSummary = $Summary.Trim().ToLowerInvariant()
    $currentFp = if ($Preflight -and $Preflight.snapshot) { [string]$Preflight.snapshot.fingerprint } else { '' }

    $rule = 'R0'
    $label = 'New error'
    $action = 'Fix what the check reports and rerun verification.'

    if ($normSummary -match '\b(enoent|econnreset|etimedout|path not found|not recognized|missing.*dependency|environment|permission denied|registry)\b') {
        $rule = 'R6'
        $label = 'Environment error'
        $action = 'Apply the environment/dependency remedy from AGENTS.md or ask the human.'
    } elseif ($normSummary -match '\b(retrieval miss|file not found|symbol not found|not found in workspace)\b' -and $failedEntries.Count -ge 1) {
        $rule = 'R4'
        $label = 'Two or more retrieval misses'
        $action = 'Query the repository code graph (frontier context) and pass exact paths to a fresh sub-agent.'
    } elseif ($failedEntries.Count -ge 2 -and $normSummary -match '\b(tool fail|command fail|exit code)\b') {
        $rule = 'R3'
        $label = 'Tool or command repeated failure (3+ times)'
        $action = 'Switch tool approach or inspect command flags before retrying.'
    } else {
        $sameSummaryAndFp = @($failedEntries | Where-Object {
            $priorFp = if ($_.PSObject.Properties['snapshotFingerprint']) { [string]$_.snapshotFingerprint }
                elseif ($_.PSObject.Properties['preflight'] -and $_.preflight) { [string]$_.preflight.fingerprint } else { '' }
            ([string]$_.summary).Trim().ToLowerInvariant() -eq $normSummary -and $priorFp -and $priorFp -eq $currentFp
        })
        $sameSummary = @($failedEntries | Where-Object {
            ([string]$_.summary).Trim().ToLowerInvariant() -eq $normSummary
        })
        if ($sameSummaryAndFp.Count -ge 1) {
            $rule = 'R1'
            $label = 'Same error with the same files as an earlier attempt'
            $action = 'Stop circular retries and ask the human for clarification.'
        } elseif ($sameSummary.Count -ge 1) {
            $rule = 'R2'
            $label = 'Same error twice'
            $action = 'Delegate to a fresh sub-agent with a different approach or evaluate parallel options.'
        } elseif ($Preflight -and $Preflight.snapshot -and @($Preflight.snapshot.changedPaths).Count -eq 0) {
            $rule = 'R5'
            $label = 'Failure identical to pre-work baseline'
            $action = 'Ask the human (the check or baseline may be suspect).'
        }
    }

    if ($priorRules -contains $rule -and $rule -ne 'R0') {
        $rule = 'R7'
        $label = 'A recovery rule fired a second time'
        $action = 'Escalate and ask the human before further retries.'
    }

    return [PSCustomObject]@{
        rule      = $rule
        label     = $label
        action    = $action
        attempt   = ($failedEntries.Count + 1)
        escalate  = (($failedEntries.Count + 1) -ge 5 -or $rule -in @('R1', 'R5', 'R7'))
    }
}

function Invoke-LoopIterate {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) { Write-CliOutput 'No loop state found.'; exit 1 }
    $consumed = ($state.PSObject.Properties.Name -contains 'loopConsumed') -and [bool]$state.loopConsumed
    if ($consumed) {
        Write-CliOutput "$($C.r)  [FAIL] Quality loop was consumed by a prior commit. Start a fresh loop before iterating.$($C.n)"
        exit 1
    }
    if (-not $state.active) {
        Write-CliOutput "$($C.r)  [FAIL] Quality loop is not active (status: $($state.status)). Start a fresh loop before iterating.$($C.n)"
        exit 1
    }
    $baseline = Read-LoopBaseline

    $next = $state.iteration + 1
    if ($next -gt $state.maxIterations) {
        $state.active = $false
        $state.history = @($state.history) + @([PSCustomObject]@{ iteration = $next; timestamp = Get-Timestamp; summary = 'Max iterations reached'; status = 'stopped'; outcome = 'fail' })
        Write-JsonFile $Script:LOOP_STATE_FILE $state
        Write-CliOutput "$($C.r)  Max iterations ($($state.maxIterations)) reached. Loop stopped.$($C.n)"
        exit 1
    }

    $summary = Get-Flag @('-s', '--summary') "Iteration $next"
    $outcomeRaw = Get-Flag @('-o', '--outcome') 'partial'
    $outcome = if ($outcomeRaw -in @('pass', 'fail', 'partial')) { $outcomeRaw } else { 'partial' }
    $reviewRecord = Get-LoopReviewFlagRecord
    # Exit non-zero: a caller that only checks $LASTEXITCODE would otherwise treat
    # a rejected reviewer pass as recorded and discover the loss at loop complete.
    if ($reviewRecord -is [string] -and $reviewRecord -eq '__INVALID__') { exit 1 }
    $currentPassing = Get-LoopPassingCount 'loop iterate'
    if ($currentPassing -is [string]) { exit 1 }
    if (-not (Test-LoopPassingBaseline -Baseline $baseline -CurrentPassing $currentPassing -ContextLabel 'loop iterate')) { exit 1 }

    # Evidence requirement: every iterate call must point to a real artifact
    # (test report, coverage file, lint output, scan json, etc.). Bypass only via
    # FRONTIER_SKIP_EVIDENCE_GATE=1 -- intended for legacy/manual flows.
    $evidencePath = Get-Flag @('-e', '--evidence') ''
    $evidenceOk = $false
    $evidenceAbs = $null
    if ($evidencePath) {
        $evidenceAbs = if ([System.IO.Path]::IsPathRooted($evidencePath)) { $evidencePath } else { Join-Path (Get-Location) $evidencePath }
        if (Test-Path -LiteralPath $evidenceAbs -PathType Leaf) { $evidenceOk = $true }
    }
    if (-not $evidenceOk) {
        if ((Get-FrontierEnvironmentValue 'SKIP_EVIDENCE_GATE') -ne '1') {
            Write-CliOutput "$($C.r)  [FAIL] loop iterate requires --evidence <path-to-existing-file>$($C.n)"
            Write-CliOutput "$($C.d)    Acceptable artifacts: test report (junit/trx), coverage xml, semgrep/gitleaks json, build log.$($C.n)"
            Write-CliOutput "$($C.d)    Example: frontier loop iterate -s 'fixed null deref' -e .frontier/state/loop-evidence/iter-2/test-report.xml$($C.n)"
            Write-CliOutput "$($C.d)    Bypass: `$env:FRONTIER_SKIP_EVIDENCE_GATE = '1' (legacy flows only).$($C.n)"
            exit 1
        } else {
            Write-CliOutput "$($C.y)  [WARN] Evidence gate bypassed (FRONTIER_SKIP_EVIDENCE_GATE).$($C.n)"
        }
    }

    # Archive the accepted artifact into a per-iteration folder. The artifact is
    # COPIED, never moved: callers routinely pass a deliverable, source file, or
    # build output that must survive the call.
    #
    # Two independent staleness checks, because neither is sufficient alone:
    #   1. FRESHNESS  -- the file must have been written after the previous
    #      iteration was recorded. Catches re-submitting an old report.
    #   2. IDENTITY   -- the SHA-256 must not match an already-accepted
    #      artifact. Catches regenerating a file whose contents did not change.
    # Touching a stale file defeats (2) but not (1); regenerating identical
    # output defeats (1) but not (2).
    $archivedPath = $null
    if ($evidenceOk) {
        if (-not (Test-LoopEvidenceFreshness -EvidencePath $evidenceAbs -State $state -ContextLabel 'loop iterate')) { exit 1 }

        $evidenceHash = $null
        try { $evidenceHash = (Get-FileHash -LiteralPath $evidenceAbs -Algorithm SHA256).Hash } catch { $evidenceHash = $null }
        if (-not $evidenceHash) {
            # Fail closed: without a digest the reuse guard cannot function, so
            # accepting the artifact would silently disable the control.
            Write-CliOutput "$($C.r)  [FAIL] Could not hash the evidence artifact; refusing to accept it.$($C.n)"
            exit 1
        }

        $acceptedHashes = @()
        if (($state.PSObject.Properties.Name -contains 'acceptedEvidenceHashes') -and $state.acceptedEvidenceHashes) {
            $acceptedHashes = @($state.acceptedEvidenceHashes)
        }
        if ($evidenceHash -and ($acceptedHashes -contains $evidenceHash)) {
            Write-CliOutput "$($C.r)  [FAIL] This evidence artifact was already accepted in an earlier iteration (identical SHA-256).$($C.n)"
            Write-CliOutput "$($C.d)    Regenerate the artifact so it reflects the current iteration, then retry.$($C.n)"
            exit 1
        }

        $loopDir = Get-LoopStateDirectory
        $archDir = Join-Path $loopDir "loop-evidence/iter-$next"
        if (-not (Test-Path -LiteralPath $archDir)) { New-Item -ItemType Directory -Path $archDir -Force | Out-Null }
        $stamp = (Get-Date -Format 'yyyyMMddTHHmmssfff')
        $leaf = [System.IO.Path]::GetFileName($evidenceAbs)
        $archivedPath = Join-Path $archDir "$stamp-$leaf"
        try {
            Copy-Item -LiteralPath $evidenceAbs -Destination $archivedPath -Force
        } catch {
            Write-CliOutput "$($C.r)  [FAIL] Could not archive evidence (copy): $_$($C.n)"
            exit 1
        }
        if ($evidenceHash) {
            $state | Add-Member -NotePropertyName acceptedEvidenceHashes -NotePropertyValue (@($acceptedHashes) + @($evidenceHash)) -Force
        }
    }

    # Feature-level evaluation: only the review iteration runs the non-test preflight.
    $preflight = $null
    if ($reviewRecord) {
        . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
        $engineering = Get-ActiveLoopEngineeringContext $state
        $preflight = Invoke-LoopEngineeringPreflight $engineering -Delivery
        Assert-LoopEngineeringStillCurrent $state
        if (-not $preflight.passed) {
            throw "Current non-test preflight failed: $($preflight.artifactPath). A review cannot be recorded."
        }
    }
    $state.iteration = $next
    $state.lastIterationAt = Get-Timestamp
    $entry = [PSCustomObject]@{ iteration = $next; timestamp = Get-Timestamp; summary = $summary; status = 'in-progress'; outcome = $outcome }
    if ($preflight) {
        $entry | Add-Member -NotePropertyName preflight -NotePropertyValue @{
            path = $preflight.artifactPath; sha256 = $preflight.artifactSha256
            fingerprint = $preflight.snapshot.fingerprint; passed = $preflight.passed
            deliveryFingerprint = $preflight.snapshot.deliveryFingerprint
        }
    }
    $recoveryAdvice = $null
    if ($outcome -eq 'fail') {
        $recoveryInput = $preflight
        if (-not $recoveryInput) {
            # A failed checkpoint fingerprints the files without running checks, so R1 and R5 still apply.
            . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
            $recoveryInput = [PSCustomObject]@{ snapshot = Get-LoopEngineeringSnapshot (Get-ActiveLoopEngineeringContext $state) }
            $entry | Add-Member -NotePropertyName snapshotFingerprint -NotePropertyValue ([string]$recoveryInput.snapshot.fingerprint)
        }
        $recoveryAdvice = Get-LoopRecoveryAdvice -State $state -Summary $summary -Preflight $recoveryInput
        $entry | Add-Member -NotePropertyName recoveryRule -NotePropertyValue $recoveryAdvice.rule
        $entry | Add-Member -NotePropertyName recoveryAction -NotePropertyValue $recoveryAdvice.action
    }
    if ($reviewRecord) {
        $entry | Add-Member -NotePropertyName review -NotePropertyValue $reviewRecord
        $entry | Add-Member -NotePropertyName coveredScope -NotePropertyValue @(Get-LoopCoveredScope $state)
    }
    if ($archivedPath) {
        $entry | Add-Member -NotePropertyName evidence -NotePropertyValue $archivedPath
        $entry | Add-Member -NotePropertyName evidenceOriginal -NotePropertyValue $evidenceAbs
        $entry | Add-Member -NotePropertyName evidenceSha256 -NotePropertyValue $evidenceHash
    }
    if ($currentPassing -is [int]) { $entry | Add-Member -NotePropertyName passingTests -NotePropertyValue $currentPassing }
    elseif ($currentPassing -is [System.Collections.IDictionary]) { $entry | Add-Member -NotePropertyName passingSuites -NotePropertyValue ([PSCustomObject]$currentPassing) }
    $state.history = @($state.history) + @($entry)
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    if ($reviewRecord) {
        if ($reviewRecord.verdict -eq 'changes-requested') { $null = Set-LoopEngineeringPhase $engineering 'rework' -Source 'loop-record' }
        else { $null = Set-LoopEngineeringPhase $engineering -Stop -Source 'loop-record' }
    }
    if ($currentPassing -is [System.Collections.IDictionary]) { Save-LoopSuiteCounts $baseline $currentPassing }

    # Budget warning
    $hasBudget = ($state.PSObject.Properties.Name -contains 'budgetMinutes') -and $state.budgetMinutes
    if ($hasBudget -and $state.startedAt) {
        try {
            $startTime = [datetimeoffset]::Parse($state.startedAt)
            $elapsed = ([datetimeoffset]::UtcNow - $startTime).TotalMinutes
            if ($elapsed -ge $state.budgetMinutes) {
                Write-CliOutput "$($C.r)  [WARN] Time budget of $($state.budgetMinutes)m exceeded (elapsed: $([Math]::Round($elapsed))m).$($C.n)"
            }
        } catch { Write-Verbose "Time budget check failed: $_" }
    }

    Write-CliOutput "`n$($C.c)  Iteration $next/$($state.maxIterations)$($C.n)"
    Write-CliOutput "$($C.d)  Summary: $(Format-LoopPreview $summary)  |  Outcome: $outcome$($C.n)"
    if ($reviewRecord) {
        Write-CliOutput "$($C.d)  Review: verdict=$($reviewRecord.verdict) reviewer=$($reviewRecord.reviewer) high=$($reviewRecord.high) medium=$($reviewRecord.medium) low=$($reviewRecord.low)$($C.n)"
    }
    if ($archivedPath) { Write-CliOutput "$($C.d)  Evidence archived to: $archivedPath$($C.n)" }
    if ($preflight) {
        Write-CliOutput "  Preflight: $($preflight.executedCount) executed, $($preflight.reusedCount) reused; suites not run. $($preflight.artifactPath)"
    } else {
        Write-CliOutput "$($C.d)  Preflight: runs on the review iteration.$($C.n)"
    }

    # Rollback suggestion and deterministic R0-R7 recovery advice when outcome=fail
    if ($outcome -eq 'fail') {
        if ($recoveryAdvice) {
            Write-CliOutput "$($C.y)  [RECOVERY $($recoveryAdvice.rule)] $($recoveryAdvice.label) (failed attempt #$($recoveryAdvice.attempt)): $($recoveryAdvice.action)$($C.n)"
            if ($recoveryAdvice.escalate) {
                Write-CliOutput "$($C.r)  [ESCALATE] Escalation threshold reached ($($recoveryAdvice.rule) / attempt $($recoveryAdvice.attempt)). Pause and ask the user before further retries.$($C.n)"
            }
        }
        $guidance = @(Get-LoopIterationGuidance (Get-LoopTaskClass $state))
        if ($reviewRecord -and $guidance.Count -gt 0) {
            $lastGate = ($guidance | Select-Object -Last 1).gate
            Write-CliOutput "$($C.y)  [WARN] Final/review iteration recorded as FAIL. Fix the findings then rollback:$($C.n)"
            Write-CliOutput "$($C.d)    frontier loop rollback -n <target> -r '<finding category>'$($C.n)"
            Write-CliOutput "$($C.d)    Gate: $lastGate$($C.n)"
        }
    }
    Write-CliOutput ''
}

function Invoke-LoopRollback {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) { Write-CliOutput 'No loop state found.'; exit 1 }
    if (-not $state.active) { Write-CliOutput "$($C.r)  No active loop to roll back.$($C.n)"; exit 1 }

    $targetRaw = Get-Flag @('-n', '--to') ''
    $reason    = Get-Flag @('-r', '--reason') ''

    $target = 0
    if ($targetRaw -notmatch '^\d+$' -or -not [int]::TryParse($targetRaw, [ref]$target)) {
        Write-CliOutput "$($C.r)  [FAIL] loop rollback requires --to <iteration-number>.$($C.n)"
        Write-CliOutput "$($C.d)    Example: frontier loop rollback -n 3 -r 'Security bug found in subagent review'$($C.n)"
        Write-CliOutput "$($C.d)    Rollback resets the counter so the next 'loop iterate' lands on the target iteration.$($C.n)"
        exit 1
    }

    $current = [int]$state.iteration

    if ($target -lt 1 -or $target -gt $current) {
        Write-CliOutput "$($C.r)  [FAIL] Target must be 1..$current (current iteration). Got: $target$($C.n)"
        exit 1
    }
    if ($target -eq $current) {
        Write-CliOutput "$($C.y)  [WARN] Already at iteration $current. Rollback to the same iteration is a no-op.$($C.n)"
        return
    }

    $reasonText = if ($reason) { ": $reason" } else { '' }
    # Set iteration to target-1 so the next 'loop iterate' records as target
    $state.iteration = $target - 1
    $state.lastIterationAt = Get-Timestamp
    $entry = [PSCustomObject]@{
        iteration = $target
        timestamp = Get-Timestamp
        summary   = "Rolled back from iteration $current to $target$reasonText"
        status    = 'rollback'
        outcome   = 'fail'
    }
    $state.history = @($state.history) + @($entry)
    Write-JsonFile $Script:LOOP_STATE_FILE $state

    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $null = Set-LoopEngineeringPhase (Get-ActiveLoopEngineeringContext $state) 'rework' -Source 'rollback'
    Write-CliOutput "`n$($C.y)  Loop rolled back: iteration $current -> $target$($C.n)"
    if ($reason) { Write-CliOutput "$($C.d)  Reason: $reason$($C.n)" }
    Write-CliOutput "$($C.d)  Next 'frontier loop iterate' will be recorded as iteration $target.$($C.n)"

    # Show the target iteration's focus/gate so the agent knows what to do next
    $guidance = @(Get-LoopIterationGuidance (Get-LoopTaskClass $state))
    if ($guidance.Count -gt 0) {
        $focus = $guidance | Where-Object { $_.n -eq $target } | Select-Object -First 1
        if (-not $focus) { $focus = $guidance[-1] }
        if ($focus) {
            Write-CliOutput "$($C.w)  Resume focus (iteration $target):$($C.n) $($focus.focus)"
            Write-CliOutput "$($C.d)  Gate: $($focus.gate)$($C.n)"
        }
    }
    Write-CliOutput ''
}
