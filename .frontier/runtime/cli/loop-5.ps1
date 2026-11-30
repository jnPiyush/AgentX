# Frontier CLI module 'loop-5': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Invoke-LoopComplete {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state -or -not $state.active) { Write-CliOutput 'No active loop.'; exit 1 }
    $loopHealth = Get-LoopStateHealth -State $state
    if ($loopHealth.kind -eq 'checkpoint-due') {
        Write-CliOutput "$($C.r)  [FAIL] $($loopHealth.reason). Record fresh verification with 'frontier loop iterate' and obtain final review before completion; keep the existing loop history.$($C.n)"
        exit 1
    }
    if ($loopHealth.kind -ne 'healthy') {
        Write-CliOutput "$($C.r)  [FAIL] Quality loop is $($loopHealth.kind): $($loopHealth.reason). Start a fresh loop before completion.$($C.n)"
        exit 1
    }
    $baseline = Read-LoopBaseline
    $effectiveMinIterations = Get-LoopEffectiveMinIterations $state
    $state | Add-Member -NotePropertyName minIterations -NotePropertyValue $effectiveMinIterations -Force
    if ([int]$state.iteration -lt [int]$state.minIterations) {
        Write-CliOutput "$($C.y)  Minimum review iterations not yet met: $($state.iteration)/$($state.minIterations). Use 'frontier loop iterate' before completing.$($C.n)"
        exit 1
    }
    if (-not (Test-LoopHasSubagentReviewIteration $state)) {
        Write-CliOutput "$($C.r)  [FAIL] loop complete requires a subagent review iteration before completion.$($C.n)"
        Write-CliOutput "$($C.d)    Record the review pass with: frontier loop iterate -s 'Subagent Review: <findings>' -e <review-evidence> --verdict approved --reviewer <id> --high 0 --medium 0$($C.n)"
        exit 1
    }
    # Enforce the documented "zero HIGH, zero MEDIUM" bar against the recorded
    # verdict rather than the summary text.
    $latestReviewEntry = Get-LoopLatestReviewEntry $state
    $latestReview = if ($latestReviewEntry) { Get-LoopReviewRecord $latestReviewEntry } else { $null }
    if ($latestReview) {
        # Case-sensitive so the CLI, the extension runtime, and the bash hook all
        # accept exactly the same token.
        if ([string]$latestReview.verdict -cne 'approved') {
            Write-CliOutput "$($C.r)  [FAIL] Latest reviewer verdict is '$($latestReview.verdict)'. Address the findings, then record an approved review.$($C.n)"
            exit 1
        }
        # Fail CLOSED: a record whose counts are absent, null, or non-numeric is
        # not a zero-findings review -- [int]$null would silently coerce to 0 --
        # and an unattributable verdict is not evidence of who reviewed what.
        $reviewHigh = 0
        $reviewMedium = 0
        $countsValid = $true
        foreach ($severity in @('high', 'medium')) {
            if ($latestReview.PSObject.Properties.Name -notcontains $severity) { $countsValid = $false; break }
            $rawCount = $latestReview.$severity
            # Reject strings as well as null: the runtime requires a JSON number
            # and the hook's digit regex rejects a quoted count, so accepting
            # "0" here would make the three implementations disagree.
            if ($null -eq $rawCount -or $rawCount -is [string]) { $countsValid = $false; break }
            $parsedCount = 0
            if (-not [int]::TryParse([string]$rawCount, [ref]$parsedCount) -or $parsedCount -lt 0) {
                $countsValid = $false
                break
            }
            if ($severity -eq 'high') { $reviewHigh = $parsedCount } else { $reviewMedium = $parsedCount }
        }
        if ((-not $countsValid) -or
            ($latestReview.PSObject.Properties.Name -notcontains 'reviewer') -or
            [string]::IsNullOrWhiteSpace([string]$latestReview.reviewer)) {
            Write-CliOutput "$($C.r)  [FAIL] Reviewer record is missing HIGH/MEDIUM counts or a reviewer id. Re-record with --verdict <v> --reviewer <id> --high <n> --medium <n>.$($C.n)"
            exit 1
        }
        if ($reviewHigh -gt 0 -or $reviewMedium -gt 0) {
            Write-CliOutput "$($C.r)  [FAIL] Reviewer recorded $reviewHigh HIGH and $reviewMedium MEDIUM finding(s); both must be zero before completion.$($C.n)"
            exit 1
        }
        # An approval only covers what existed when it was given, so it must sit on
        # the last recorded work entry. Position is used rather than the iteration
        # NUMBER because 'loop rollback' deliberately re-uses numbers: rolling back
        # and re-iterating would otherwise let a stale approval match the current
        # iteration again. Trailing completion entries are ignored because
        # 'loop complete' appends one after this check runs.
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
            Write-CliOutput "$($C.r)  [FAIL] Work was recorded after the approved review. The approval must cover the final state; re-review before completing.$($C.n)"
            exit 1
        }
    }

    $baselineDigest = if ($state.PSObject.Properties.Name -contains 'codeQualityBaselineSha256') { [string]$state.codeQualityBaselineSha256 } else { '' }
    $baselinePath = Get-CodeQualityBaselineFilePath
    $actualBaselineDigest = if (Test-Path -LiteralPath $baselinePath -PathType Leaf) {
        try { (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash } catch { '' }
    } else { '' }
    if (-not $baselineDigest -or $actualBaselineDigest -cne $baselineDigest) {
        Write-CliOutput "$($C.r)  [FAIL] Code-quality baseline SHA-256 does not match the digest recorded at loop start. Start a fresh loop.$($C.n)"
        exit 1
    }

    foreach ($historyEntry in @($state.history)) {
        if (-not $historyEntry -or
            $historyEntry.PSObject.Properties.Name -notcontains 'iteration' -or
            [int]$historyEntry.iteration -lt 1 -or
            $historyEntry.PSObject.Properties.Name -notcontains 'evidence' -or
            -not $historyEntry.evidence) { continue }
        $recordedHash = if ($historyEntry.PSObject.Properties.Name -contains 'evidenceSha256') { [string]$historyEntry.evidenceSha256 } else { '' }
        $archivedHash = if (Test-Path -LiteralPath $historyEntry.evidence -PathType Leaf) {
            try { (Get-FileHash -LiteralPath $historyEntry.evidence -Algorithm SHA256).Hash } catch { '' }
        } else { '' }
        if (-not $recordedHash -or $archivedHash -cne $recordedHash) {
            Write-CliOutput "$($C.r)  [FAIL] Archived iteration $($historyEntry.iteration) evidence SHA-256 does not match its recorded digest. Re-run verification and review.$($C.n)"
            exit 1
        }
    }

    $reviewEvidencePath = ''
    if ($latestReviewEntry) {
        if (($latestReviewEntry.PSObject.Properties.Name -contains 'evidence') -and $latestReviewEntry.evidence) {
            $reviewEvidencePath = [string]$latestReviewEntry.evidence
        } elseif (($latestReviewEntry.PSObject.Properties.Name -contains 'evidenceOriginal') -and $latestReviewEntry.evidenceOriginal) {
            $reviewEvidencePath = [string]$latestReviewEntry.evidenceOriginal
        }
    }
    $expectedReviewHash = if ($latestReviewEntry -and
        ($latestReviewEntry.PSObject.Properties.Name -contains 'evidenceSha256')) {
        [string]$latestReviewEntry.evidenceSha256
    } else { '' }
    $actualReviewHash = ''
    if ($reviewEvidencePath -and (Test-Path -LiteralPath $reviewEvidencePath -PathType Leaf)) {
        try { $actualReviewHash = (Get-FileHash -LiteralPath $reviewEvidencePath -Algorithm SHA256).Hash } catch { $actualReviewHash = '' }
    }
    if (-not $expectedReviewHash -or $actualReviewHash -cne $expectedReviewHash) {
        Write-CliOutput "$($C.r)  [FAIL] Archived review evidence SHA-256 does not match the digest recorded at approval. Re-run independent review.$($C.n)"
        exit 1
    }
    $currentPassing = Get-LoopPassingCount 'loop complete'
    if ($latestReviewEntry.PSObject.Properties.Name -contains 'coveredScope' -and
        (ConvertTo-LoopScopeJson $latestReviewEntry.coveredScope) -cne (ConvertTo-LoopScopeJson @(Get-LoopCoveredScope $state))) {
        Write-CliOutput 'BLOCK: covered files changed after the approved review'
        exit 1
    }
    if ($currentPassing -is [string]) { exit 1 }
    if (-not (Test-LoopPassingBaseline -Baseline $baseline -CurrentPassing $currentPassing -ContextLabel 'loop complete')) { exit 1 }

    # Gate: every iteration entry after #1 must carry an evidence file path that still exists.
    if ((Get-FrontierEnvironmentValue 'SKIP_EVIDENCE_GATE') -ne '1') {
        $stale = @()
        foreach ($h in @($state.history)) {
            if ($null -eq $h) { continue }
            if ($h.PSObject.Properties.Name -notcontains 'iteration') { continue }
            if ([int]$h.iteration -lt 1) { continue }
            if ($h.PSObject.Properties.Name -notcontains 'status' -or $h.status -ne 'in-progress') { continue }
            # Only fail if the iteration explicitly promised evidence but the file is now missing
            # (stale path). Iterations without an 'evidence' field are pre-gate or legacy -- pass through.
            $promisedEvidence = ($h.PSObject.Properties.Name -contains 'evidence') -and $h.evidence
            if ($promisedEvidence -and -not (Test-Path -LiteralPath $h.evidence -PathType Leaf)) {
                $stale += $h.iteration
            }
        }
        if ($stale.Count -gt 0) {
            Write-CliOutput "$($C.r)  [FAIL] Cannot complete loop: stale evidence paths for iterations: $($stale -join ', ').$($C.n)"
            Write-CliOutput "$($C.d)    Re-run those iterations with: frontier loop iterate -s '<summary>' -e <evidence-file>$($C.n)"
            exit 1
        }
    }

    # Gate: loop complete itself must point to a final evidence artifact (e.g., quality-gate log).
    $finalEvidence = Get-Flag @('-e', '--evidence') ''
    $finalEvidenceAbs = $null
    if ($finalEvidence) {
        $finalEvidenceAbs = if ([System.IO.Path]::IsPathRooted($finalEvidence)) { $finalEvidence } else { Join-Path (Get-Location) $finalEvidence }
        if (-not (Test-Path -LiteralPath $finalEvidenceAbs -PathType Leaf)) { $finalEvidenceAbs = $null }
    }
    if (-not $finalEvidenceAbs -and (Get-FrontierEnvironmentValue 'SKIP_EVIDENCE_GATE') -ne '1') {
        if ($finalEvidence) {
            Write-CliOutput "$($C.r)  [FAIL] Evidence file not found: $finalEvidence$($C.n)"
            Write-CliOutput "$($C.d)  Provide fresh acceptance mapping, independent review and non-test verification evidence.$($C.n)"
            Write-CliOutput "$($C.d)    then: frontier loop complete -s '<summary>' -e .frontier/state/final-gate.json$($C.n)"
        } else {
            Write-CliOutput "$($C.r)  [FAIL] loop complete requires --evidence <final-gate-log> (e.g., the log of the focused checks you ran last).$($C.n)"
        }
        Write-CliOutput "$($C.d)    Bypass: `$env:FRONTIER_SKIP_EVIDENCE_GATE = '1' (legacy flows only).$($C.n)"
        exit 1
    }

    if ($finalEvidenceAbs -and -not (Test-LoopEvidenceFreshness -EvidencePath $finalEvidenceAbs -State $state -ContextLabel 'loop complete')) { exit 1 }
    $codeQualityFailure = "$($C.r)  [FAIL] Code-quality verification failed. For a checker timeout/startup error, inspect the checker and retry unchanged inputs. For stale hashes or review findings, rerun the affected checks and independent review.$($C.n)"
    # Report a missing evaluator before the preflight, whose tool fingerprint cannot match without it.
    if (-not (Get-CodeQualityEvaluatorPath)) {
        Write-CliOutput '  Code-quality evaluator is missing from both workspace and installed runtime.'
        Write-CliOutput $codeQualityFailure
        exit 1
    }
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $engineering = Get-ActiveLoopEngineeringContext $state
    $preflight = Invoke-LoopEngineeringPreflight $engineering -Delivery
    Assert-LoopEngineeringStillCurrent $state
    $reviewPreflight = Get-LoopEngineeringField $latestReviewEntry 'preflight'
    if (-not $preflight.passed -or -not $reviewPreflight -or $reviewPreflight.fingerprint -cne $preflight.snapshot.fingerprint) {
        throw 'Final preflight failed or source/contract/tool inputs changed after the review iteration. Refresh the affected checks and independent review.'
    }
    if (-not $Script:JsonOutput) { Write-CliOutput '  Checking code-quality evidence (90s limit)...' }
    $codeQualityGate = Invoke-CodeQualityEvaluator -Mode Validate -ReportPath $reviewEvidencePath -BaselineSha256 $baselineDigest
    $gateResult = $codeQualityGate.result
    if ($gateResult -and ($gateResult.PSObject.Properties.Name -contains 'message')) {
        # The full report repeats every dimension's evidence, and a failure message joins every failure;
        # print the outcome and each blocking failure once.
        $failures = @(if ($gateResult.PSObject.Properties.Name -contains 'failures') { $gateResult.failures })
        if ($failures.Count -gt 0) {
            Write-CliOutput "  Code-quality: $($gateResult.status) ($($failures.Count) issue(s))."
            $failures | Select-Object -First 10 | ForEach-Object { Write-CliOutput "    - $_" }
            if ($failures.Count -gt 10) { Write-CliOutput "    ... and $($failures.Count - 10) more" }
        } else {
            Write-CliOutput "  Code-quality: $($gateResult.status). $($gateResult.message)"
        }
    } else {
        $codeQualityGate.output | Select-Object -Last 20 | ForEach-Object { Write-CliOutput ([string]$_) }
    }
    if (-not $codeQualityGate.available -or $codeQualityGate.exitCode -ne 0) {
        Write-CliOutput $codeQualityFailure
        exit 1
    }

    if (Test-Path -LiteralPath (Join-Path $Script:FRONTIER_STATE_DIR 'state' 'hydrafusion') -PathType Container) {
        try {
            . (Join-Path $Script:INSTALL_RUNTIME_DIR 'hydrafusion.ps1')
            Assert-HydraFusionLoopDelivery -WorkspaceRoot $Script:ROOT -LoopState $state
        } catch {
            Write-CliOutput "$($C.r)  [FAIL] $($_.Exception.Message)$($C.n)"
            exit 1
        }
    }

    # Archive the final evidence. Copied, never moved -- the caller's artifact must
    # survive loop completion. The same SHA-256 reuse guard as 'loop iterate'
    # applies here: 'loop complete' is the gate the pre-commit hook keys on, so
    # recycling an already-accepted artifact must not satisfy it.
    $finalArchivedPath = $null
    if ($finalEvidenceAbs) {
        # Same freshness bar as 'loop iterate'. Without it, a final gate log
        # generated at session start could be held back and submitted here --
        # the identity guard would pass because it was never submitted before.
        $finalHash = $null
        try { $finalHash = (Get-FileHash -LiteralPath $finalEvidenceAbs -Algorithm SHA256).Hash } catch { $finalHash = $null }
        if (-not $finalHash) {
            Write-CliOutput "$($C.r)  [FAIL] Could not hash the final evidence artifact; refusing to accept it.$($C.n)"
            exit 1
        }

        $acceptedHashes = @()
        if (($state.PSObject.Properties.Name -contains 'acceptedEvidenceHashes') -and $state.acceptedEvidenceHashes) {
            $acceptedHashes = @($state.acceptedEvidenceHashes)
        }
        if ($acceptedHashes -contains $finalHash) {
            Write-CliOutput "$($C.r)  [FAIL] This final artifact was already accepted in an earlier iteration (identical SHA-256).$($C.n)"
            Write-CliOutput "$($C.d)    'loop complete' requires a FRESH final artifact -- regenerate it, then retry.$($C.n)"
            exit 1
        }

        $loopDir = Get-LoopStateDirectory
        $archDir = Join-Path $loopDir "loop-evidence/complete"
        if (-not (Test-Path -LiteralPath $archDir)) { New-Item -ItemType Directory -Path $archDir -Force | Out-Null }
        $stamp = (Get-Date -Format 'yyyyMMddTHHmmssfff')
        $leaf = [System.IO.Path]::GetFileName($finalEvidenceAbs)
        $finalArchivedPath = Join-Path $archDir "$stamp-$leaf"
        try {
            Copy-Item -LiteralPath $finalEvidenceAbs -Destination $finalArchivedPath -Force
        } catch {
            Write-CliOutput "$($C.r)  [FAIL] Could not archive final evidence (copy): $_$($C.n)"
            exit 1
        }
        $state | Add-Member -NotePropertyName acceptedEvidenceHashes -NotePropertyValue (@($acceptedHashes) + @($finalHash)) -Force
    }

    $null = Set-LoopEngineeringPhase $engineering -Stop -Source 'loop-record'
    $summary = Get-Flag @('-s', '--summary') 'Criteria met'
    $state.active = $false; $state.status = 'complete'; $state.lastIterationAt = Get-Timestamp
    $testSuitePrompt = 'Would you like to run the test suite now?'
    $state | Add-Member -NotePropertyName postLoopTestPrompt -NotePropertyValue $testSuitePrompt -Force
    # Explicitly mark as not yet consumed so the pre-commit gate can reliably
    # detect the completed-but-not-consumed state without relying on field absence.
    # The pre-commit hook (or post-commit hook as a fallback) will flip this to
    # true when a code commit actually consumes the loop.
    if ($state.PSObject.Properties.Name -contains 'loopConsumed') {
        $state.loopConsumed = $false
    } else {
        $state | Add-Member -NotePropertyName loopConsumed -NotePropertyValue $false -Force
    }
    # 'kind' distinguishes this record from a WORK entry. The agentic runner also
    # writes status='complete' entries for real work, so the approval-binding
    # check below cannot use status to decide what is safe to skip.
    $completionEntry = [PSCustomObject]@{ iteration = $state.iteration; timestamp = Get-Timestamp; summary = $summary; status = 'complete'; outcome = 'pass'; kind = 'completion' }
    if ($finalArchivedPath) {
        $completionEntry | Add-Member -NotePropertyName evidence -NotePropertyValue $finalArchivedPath
        $completionEntry | Add-Member -NotePropertyName evidenceOriginal -NotePropertyValue $finalEvidenceAbs
    }
    if ($currentPassing -is [int]) { $completionEntry | Add-Member -NotePropertyName passingTests -NotePropertyValue $currentPassing }
    elseif ($currentPassing -is [System.Collections.IDictionary]) { $completionEntry | Add-Member -NotePropertyName passingSuites -NotePropertyValue ([PSCustomObject]$currentPassing) }
    $state.history = @($state.history) + @($completionEntry)
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    Write-CliOutput "`n$($C.g)  [PASS] Loop Complete! Iterations: $($state.iteration)/$($state.maxIterations) (minimum $($state.minIterations))$($C.n)"
    if ($finalArchivedPath) { Write-CliOutput "$($C.d)  Final evidence archived to: $finalArchivedPath$($C.n)" }
    Write-CliOutput '  Test suites are separate from loop completion.'
    Write-CliOutput "  $testSuitePrompt Ask the user and wait for explicit approval."
    Write-CliOutput "$($C.d)  Record the outcome with 'frontier loop verify --result passed|failed|declined [-e <log>]'.$($C.n)"
    Write-CliOutput ''
}

function Assert-LoopReviewCurrent($State) {
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $entry = Get-LoopLatestReviewEntry $State
    if (-not $entry -or -not $entry.PSObject.Properties['evidence'] -or
        -not $entry.PSObject.Properties['evidenceSha256'] -or
        -not (Test-Path -LiteralPath $entry.evidence -PathType Leaf) -or
        (Get-FileHash -LiteralPath $entry.evidence -Algorithm SHA256).Hash -cne $entry.evidenceSha256) {
        throw 'Archived review evidence SHA-256 no longer matches approval; run a fresh independent review.'
    }
    if (-not $State.PSObject.Properties['codeQualityBaselineSha256'] -or -not $State.codeQualityBaselineSha256) {
        throw 'The approved loop has no bound implementation baseline; start a new loop.'
    }
    $context = Get-ActiveLoopEngineeringContext $State
    $snapshot = Get-LoopEngineeringSnapshot $context
    $reviewPreflight = Get-LoopEngineeringField $entry 'preflight'
    if (-not $reviewPreflight -or (Get-LoopEngineeringField $reviewPreflight 'deliveryFingerprint') -cne $snapshot.deliveryFingerprint) {
        throw 'Source, contract or tool inputs changed after approval; refresh checks and independent review.'
    }
    $gate = Invoke-CodeQualityEvaluator -Mode Validate -ReportPath $entry.evidence -BaselineSha256 $State.codeQualityBaselineSha256
    if (-not $gate.available -or $gate.exitCode -ne 0) {
        throw "Current code-quality verification failed: $($gate.output -join ' ')"
    }
}
