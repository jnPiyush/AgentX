# Frontier CLI module 'loop-2': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

<#
.SYNOPSIS
  True when a structured reviewer record is present in loop history.

.DESCRIPTION
  There is no free-text fallback. An earlier design kept one for loops started
  before the gate shipped, keyed on a `reviewGate` marker in loop-state.json --
  but that file is workspace-writable, so deleting one property downgraded the
  loop to the weaker contract and defeated all three implementations at once.
  No marker stored beside the thing it protects can be trusted, so the weaker
  contract was removed rather than guarded. A loop predating the gate simply
  records one reviewer verdict before completing.
#>
function Test-LoopHasSubagentReviewIteration {
    param($State)

    if (-not $State -or -not ($State.PSObject.Properties.Name -contains 'history')) {
        return $false
    }

    foreach ($historyEntry in @($State.history)) {
        if (-not $historyEntry) { continue }
        if (Get-LoopReviewRecord $historyEntry) { return $true }
    }

    return $false
}

function Get-LoopIterationGuidance {
    # Returns an ordered array of [n, focus, gate] objects for a given task class.
    # Used by 'loop start' (print the full table) and 'loop status' (show current-iteration focus).
    param([string]$TaskClass)

    switch ($TaskClass) {
        'high-risk' {
            return @(
                [PSCustomObject]@{ n=1; focus='Make it Work: satisfy the in-scope Spec/ADR/PRD acceptance criteria';     gate='Every in-scope criterion maps to a code path; feature functional' }
                [PSCustomObject]@{ n=2; focus='Make it Right: inspect edge cases + lint + non-test checks';              gate='Changed-surface non-test checks pass' }
                [PSCustomObject]@{ n=3; focus='Make it Secure: SAST + secrets + dependencies + applicable threat checks'; gate='Zero high/critical findings' }
                [PSCustomObject]@{ n=4; focus='Adversarial review: inspect failure paths and prepare test cases';       gate='Risks reviewed; test suites deferred for user consent' }
                [PSCustomObject]@{ n=5; focus='Independent Review + non-test final evidence';                            gate='Zero HIGH/MEDIUM; after completion ask whether to run suites' }
            )
        }
        'complex-delivery' {
            return @(
                [PSCustomObject]@{ n=1; focus='Make it Work: satisfy the in-scope Spec/ADR/PRD acceptance criteria'; gate='Every in-scope criterion maps to a code path; feature functional' }
                [PSCustomObject]@{ n=2; focus='Make it Right: inspect edge cases + lint + non-test checks';          gate='Changed-surface non-test checks pass' }
                [PSCustomObject]@{ n=3; focus='Independent Review + non-test final evidence';                         gate='Zero HIGH/MEDIUM; after completion ask whether to run suites' }
            )
        }
        'auto-fix-review' {
            return @(
                [PSCustomObject]@{ n=1; focus='Review findings + apply safe fixes + verify the changed surface'; gate='Safe fixes hold on the changed surface' }
                [PSCustomObject]@{ n=2; focus='Independent decision + non-test final evidence';        gate='Zero HIGH/MEDIUM; after completion ask whether to run suites' }
            )
        }
        'agent-x' {
            return @(
                [PSCustomObject]@{ n=1; focus='Classify + execute the bounded specialist phase';        gate='Scope and specialist deliverables addressed' }
                [PSCustomObject]@{ n=2; focus='Validate role boundaries, handoffs, and changed surfaces'; gate='Required checks and alignments pass' }
                [PSCustomObject]@{ n=3; focus='Independent Review + final evidence + Compound Capture';  gate='Zero HIGH/MEDIUM; completion evidence present' }
            )
        }
        default {
            return @(
                [PSCustomObject]@{ n=1; focus='Deliver + verify + independent review'; gate='Scope addressed; evidence present; zero HIGH/MEDIUM' }
            )
        }
    }
}

function Get-LoopStateHealth {
    param(
        $State,
        [Nullable[int]]$ExpectedIssue = $null
    )

    if (-not $State) {
        return [PSCustomObject]@{ kind = 'healthy'; reason = $null }
    }

    $staleReason = Get-LoopStateStaleReason -State $State -ExpectedIssue $ExpectedIssue
    if ($staleReason) {
        return [PSCustomObject]@{ kind = 'stale'; reason = $staleReason }
    }

    $maxIterations = if ($State.PSObject.Properties.Name -contains 'maxIterations') { [int]$State.maxIterations } else { 0 }
    $iteration = if ($State.PSObject.Properties.Name -contains 'iteration') { [int]$State.iteration } else { 0 }
    if ($maxIterations -le 0 -or $iteration -lt 0) {
        return [PSCustomObject]@{ kind = 'stuck'; reason = 'loop counters are missing or invalid' }
    }

    if ($State.active -and [string]$State.status -ne 'active') {
        return [PSCustomObject]@{ kind = 'stuck'; reason = "active loop has unexpected status '$($State.status)'" }
    }

    $history = @($State.history)
    if ($State.active -and $history.Count -eq 0) {
        return [PSCustomObject]@{ kind = 'stuck'; reason = 'active loop has no iteration history' }
    }

    if ($history.Count -gt 0) {
        $latest = $history[-1]
        # A rollback intentionally resets the counter below prior history - not a STUCK state.
        $isRolledBack = ($latest.PSObject.Properties.Name -contains 'status') -and ($latest.status -eq 'rollback')
        if (-not $isRolledBack -and $latest.iteration -gt $iteration) {
            return [PSCustomObject]@{ kind = 'stuck'; reason = "history iteration $($latest.iteration) is ahead of loop iteration $iteration" }
        }
    }

    $lastTouched = Get-LoopStateLastTouchedUtc $State
    if ($State.active -and $lastTouched) {
        $ageMinutes = ([datetimeoffset]::UtcNow - $lastTouched).TotalMinutes
        if ($ageMinutes -ge $Script:LOOP_STUCK_AFTER_MINUTES) {
            return [PSCustomObject]@{ kind = 'checkpoint-due'; reason = ('last evidence checkpoint was {0:N0} minutes ago' -f $ageMinutes) }
        }
    }

    return [PSCustomObject]@{ kind = 'healthy'; reason = $null }
}

function Get-LoopStateDirectory {
    return (Split-Path $Script:LOOP_STATE_FILE -Parent)
}

function Get-LoopBaselineFilePath {
    return (Join-Path (Get-LoopStateDirectory) 'tests-baseline.json')
}

function Get-CodeQualityBaselineFilePath {
    return (Join-Path (Get-LoopStateDirectory) 'code-quality-baseline.json')
}

function Invoke-LoopCheckProcess {
    param(
        [Parameter(Mandatory)][Diagnostics.ProcessStartInfo]$StartInfo,
        [ValidateRange(1, 300000)][int]$TimeoutMilliseconds = 30000,
        [AllowEmptyString()][string]$InputText = ''
    )

    $StartInfo.UseShellExecute = $false
    $StartInfo.RedirectStandardInput = $true
    $StartInfo.RedirectStandardOutput = $true
    $StartInfo.RedirectStandardError = $true
    $process = $null
    try {
        $watch = [Diagnostics.Stopwatch]::StartNew()
        $process = [Diagnostics.Process]::Start($StartInfo)
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $inputWrite = $process.StandardInput.WriteAsync($InputText)
        $inputWritten = $inputWrite.Wait($TimeoutMilliseconds)
        if ($inputWritten) {
            [void]$inputWrite.GetAwaiter().GetResult()
            $process.StandardInput.Close()
        }
        $remaining = [Math]::Max(1, $TimeoutMilliseconds - [int]$watch.ElapsedMilliseconds)
        $timedOut = -not $inputWritten -or -not $process.WaitForExit($remaining)
        if ($timedOut) {
            $process.Kill($true)
            if (-not $process.WaitForExit(10000)) {
                return [PSCustomObject]@{ exitCode = 1; stdout = ''; stderr = ''; timedOut = $true; output = 'Checker timed out; process-tree termination unconfirmed.' }
            }
        }
        if (-not [Threading.Tasks.Task]::WaitAll([Threading.Tasks.Task[]]@($stdout, $stderr), 5000)) {
            return [PSCustomObject]@{ exitCode = 1; stdout = ''; stderr = ''; timedOut = $timedOut; output = 'Checker output streams did not close; inspect remaining child processes.' }
        }
        $stdoutText = $stdout.GetAwaiter().GetResult()
        $stderrText = $stderr.GetAwaiter().GetResult()
        $output = ($stdoutText + $stderrText).Trim()
        if ($timedOut) {
            return [PSCustomObject]@{ exitCode = 1; stdout = $stdoutText; stderr = $stderrText; timedOut = $true; output = "Checker timed out after ${TimeoutMilliseconds}ms. Inspect the named checker and rerun it; evidence was not approved." }
        }
        return [PSCustomObject]@{ exitCode = $process.ExitCode; stdout = $stdoutText; stderr = $stderrText; timedOut = $false; output = $output }
    } catch {
        $failure = "Checker execution failed: $($_.Exception.Message)"
        if ($process) {
            try {
                if (-not $process.HasExited) {
                    $process.Kill($true)
                    if (-not $process.WaitForExit(10000)) { $failure += ' Process-tree termination unconfirmed.' }
                }
            } catch { $failure += " Cleanup failed: $($_.Exception.Message)" }
        }
        return [PSCustomObject]@{ exitCode = 1; stdout = ''; stderr = ''; timedOut = $false; output = $failure }
    } finally {
        if ($process) { $process.Dispose() }
    }
}

function Get-CodeQualityEvaluatorPath {
    $candidateRoots = if ($Script:ROOT -ne $Script:INSTALL_ROOT) { @($Script:INSTALL_ROOT) } else { @($Script:ROOT) }
    foreach ($basePath in $candidateRoots) {
        $candidate = Join-Path $basePath 'scripts/score-code-quality.ps1'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Invoke-CodeQualityEvaluator {
    param(
        [ValidateSet('Snapshot', 'Scope', 'Validate')][string]$Mode,
        [string]$ReportPath = '',
        [string]$BaselineSha256 = '',
        [switch]$IncludeExistingChanges
    )

    $scriptPath = Get-CodeQualityEvaluatorPath

    if (-not $scriptPath) {
        return [PSCustomObject]@{
            available = $false
            exitCode = 1
            result = $null
            output = @('Code-quality evaluator is missing from both workspace and installed runtime.')
        }
    }

    $arguments = @(
        '-NoProfile', '-NonInteractive', '-File', $scriptPath,
        '-Mode', $Mode,
        '-WorkspaceRoot', $Script:ROOT,
        '-BaselinePath', (Get-CodeQualityBaselineFilePath),
        '-Json'
    )
    if ($ReportPath) { $arguments += @('-ReportPath', $ReportPath) }
    if ($BaselineSha256) { $arguments += @('-BaselineSha256', $BaselineSha256) }
    if ($IncludeExistingChanges) { $arguments += '--IncludeExistingChanges' }
    $startInfo = [Diagnostics.ProcessStartInfo]::new('pwsh')
    $startInfo.WorkingDirectory = $Script:ROOT
    foreach ($argument in $arguments) { $startInfo.ArgumentList.Add([string]$argument) }
    $execution = Invoke-LoopCheckProcess -StartInfo $startInfo -TimeoutMilliseconds 90000
    $output = @($execution.output -split "`r?`n")
    $exitCode = $execution.exitCode
    $result = $null
    foreach ($line in @($output)) {
        try {
            $candidateResult = ([string]$line) | ConvertFrom-Json -Depth 20 -ErrorAction Stop
            if ($candidateResult.PSObject.Properties.Name -contains 'status') { $result = $candidateResult }
        } catch { continue }
    }
    $expectedStatuses = switch ($Mode) { 'Snapshot' { @('snapshotted') } 'Scope' { @('scoped') } default { @('passed', 'skipped') } }
    if ($exitCode -eq 0 -and (-not $result -or [string]$result.status -notin $expectedStatuses)) {
        $exitCode = 1
        $output += 'Code-quality evaluator returned no valid structured result.'
    }
    if ($Mode -eq 'Snapshot' -and $exitCode -eq 0) {
        $baselinePath = Get-CodeQualityBaselineFilePath
        $actualHash = if (Test-Path -LiteralPath $baselinePath -PathType Leaf) {
            (Get-FileHash -LiteralPath $baselinePath -Algorithm SHA256).Hash
        } else { '' }
        if (-not $actualHash -or [string]$result.baselineSha256 -cne $actualHash) {
            $exitCode = 1
            $output += 'Code-quality evaluator did not create the expected hashed baseline.'
        }
    }
    return [PSCustomObject]@{ available = $true; exitCode = $exitCode; output = $output; result = $result }
}

function Get-ActiveLoopEngineeringContext($State) {
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    return New-LoopEngineeringContext $Script:ROOT $Script:INSTALL_ROOT $Script:FRONTIER_STATE_DIR $State {
        param($file, $arguments, $directory, $timeout)
        $start = [Diagnostics.ProcessStartInfo]::new($file)
        $start.WorkingDirectory = $directory
        if ([IO.Path]::GetFileName($file) -in @('node', 'node.exe')) {
            [void]$start.Environment.Remove('NODE_OPTIONS')
            [void]$start.Environment.Remove('NODE_PATH')
        }
        foreach ($argument in $arguments) { $start.ArgumentList.Add([string]$argument) }
        Invoke-LoopCheckProcess -StartInfo $start -TimeoutMilliseconds $timeout
    }
}

function Invoke-LoopEngineeringAction([string]$Action) {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $state) { throw 'Start a quality loop before preparing verification or review evidence.' }
    $allowed = switch ($Action) {
        'preflight' { @('--force', '--json') }
        'review-packet' { @('--requirements', '--stage', '--json') }
        'reviewer-check' { @('--packet', '--reviewer', '--json') }
        'timing' { @('--phase', '--stop', '--json') }
    }
    for ($index = 0; $index -lt $Script:SubArgs.Count; $index++) {
        $argument = [string]$Script:SubArgs[$index]
        if ($argument -notin $allowed) { throw "Unsupported loop preparation argument '$argument'." }
        if ($argument -in @('--requirements', '--stage', '--packet', '--reviewer', '--phase')) {
            if (++$index -ge $Script:SubArgs.Count -or [string]::IsNullOrWhiteSpace($Script:SubArgs[$index])) {
                throw "A value is required after '$argument'."
            }
        }
    }
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $context = Get-ActiveLoopEngineeringContext $state
    switch ($Action) {
        'preflight' {
            $preflight = Invoke-LoopEngineeringPreflight $context -Force:(Test-Flag @('--force')) -Delivery
            $result = Get-LoopEngineeringBrief $preflight
        }
        'review-packet' {
            $scope = Invoke-CodeQualityEvaluator -Mode Scope -BaselineSha256 $state.codeQualityBaselineSha256
            if ($scope.exitCode -ne 0) { throw ($scope.output -join "`n") }
            $result = New-LoopEngineeringReviewPacket $context @($scope.result.files) `
                -Requirements (Get-Flag @('--requirements') '') -Stage (Get-Flag @('--stage') 'final')
        }
        'reviewer-check' {
            $result = Test-LoopEngineeringReviewer $context (Get-Flag @('--packet') '') (Get-Flag @('--reviewer') '')
        }
        'timing' {
            $result = Set-LoopEngineeringPhase $context (Get-Flag @('--phase') '') -Stop:(Test-Flag @('--stop'))
        }
    }
    [Console]::Out.WriteLine((ConvertTo-Json -InputObject $result -Depth 30 -Compress))
    if ($result.Contains('passed') -and -not $result.passed) { exit 1 }
}

function Assert-LoopEngineeringStillCurrent($Expected) {
    $current = Read-JsonFile $Script:LOOP_STATE_FILE
    if (-not $current -or -not $current.active -or
        (ConvertTo-LoopUtcOffset $current.startedAt) -ne (ConvertTo-LoopUtcOffset $Expected.startedAt) -or
        $current.iteration -ne $Expected.iteration -or
        $current.codeQualityBaselineSha256 -cne $Expected.codeQualityBaselineSha256) {
        throw 'The active loop changed during verification; this operation did not overwrite the newer loop.'
    }
}

function Get-LoopEvidenceRoot {
    return (Join-Path (Get-LoopStateDirectory) 'loop-evidence')
}

<#
.SYNOPSIS
  Convert a loop-state timestamp to a UTC DateTimeOffset.

.DESCRIPTION
  ConvertFrom-Json returns Kind=Utc for the 'Z'-suffixed values Get-Timestamp
  writes, but Kind=Local for offset-bearing values and Kind=Unspecified for
  bare ones. Blanket SpecifyKind(Utc) is wrong for the Local case -- it
  relabels 16:31+05:30 as 16:31Z, pushing the instant 5.5 hours into the
  future and rejecting genuinely fresh artifacts. Only an Unspecified value
  needs labelling; everything else converts.
#>
function ConvertTo-LoopUtcOffset([object]$Value) {
    if ($null -eq $Value) { return $null }
    try {
        if ($Value -is [datetime]) {
            if ($Value.Kind -eq [System.DateTimeKind]::Unspecified) {
                return [datetimeoffset]::new([datetime]::SpecifyKind($Value, [System.DateTimeKind]::Utc))
            }
            return ([datetimeoffset]$Value).ToUniversalTime()
        }
        return [datetimeoffset]::Parse(
            [string]$Value,
            [cultureinfo]::InvariantCulture,
            [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal)
    } catch {
        return $null
    }
}

<#
.SYNOPSIS
  Reject an evidence artifact written before the previous iteration.

.DESCRIPTION
  Complements the SHA-256 identity guard. Touching a stale file defeats the
  hash check but not this one; regenerating byte-identical output defeats
  this check but not the hash. Applied to BOTH 'loop iterate' and
  'loop complete' -- omitting it from complete left the exact bypass of
  generating a final gate log up front and submitting it at the end.

.OUTPUTS
  $true when the artifact is acceptable, $false when it is stale.
#>
function Test-LoopEvidenceFreshness {
    param(
        [Parameter(Mandatory)][string]$EvidencePath,
        [object]$State,
        [string]$ContextLabel = 'loop iterate'
    )

    $item = Get-Item -LiteralPath $EvidencePath -ErrorAction SilentlyContinue
    if (-not $item) { return $true }
    if (-not $State -or ($State.PSObject.Properties.Name -notcontains 'lastIterationAt')) { return $true }

    $lastIterationAt = ConvertTo-LoopUtcOffset $State.lastIterationAt
    if (-not $lastIterationAt) { return $true }

    $writtenAt = ([datetimeoffset]$item.LastWriteTimeUtc).ToUniversalTime()
    if ($writtenAt -lt $lastIterationAt) {
        Write-CliOutput "$($C.r)  [FAIL] $ContextLabel evidence artifact is older than the previous iteration.$($C.n)"
        Write-CliOutput "$($C.d)    Written:        $($writtenAt.ToString('o'))$($C.n)"
        Write-CliOutput "$($C.d)    Last iteration: $($lastIterationAt.ToString('o'))$($C.n)"
        Write-CliOutput "$($C.d)    Regenerate the artifact so it reflects the current state, then retry.$($C.n)"
        return $false
    }
    return $true
}

function Read-LoopBaseline {
    return (Read-JsonFile (Get-LoopBaselineFilePath))
}

function Reset-LoopEvidenceArtifacts {
    $evidenceRoot = Get-LoopEvidenceRoot
    if (Test-Path -LiteralPath $evidenceRoot) {
        Remove-Item -LiteralPath $evidenceRoot -Recurse -Force
    }
}

<#
.SYNOPSIS
  Prune long-abandoned ad-hoc directories under .frontier/state.

.DESCRIPTION
  Sessions accumulate one-off evidence folders (cursor-evidence,
  ver-evidence, release-evidence, ...). Nothing removed them, so the directory
  grew without bound and several sat empty for months.

  AGE IS REQUIRED IN EVERY CASE. An earlier version deleted empty directories
  immediately, with no time component, which destroyed a directory created
  moments earlier for an operation that had not yet written its first file.
  A directory is removed only when its own timestamp AND every file beneath it
  are older than the retention window.

  Deletions are unrecoverable -- .frontier/state is gitignored -- so the
  protected list covers every directory the loop and review flows write to,
  and any failure is swallowed rather than allowed to break the loop.
#>
function Remove-StaleStateDirectories {
    param([int]$RetentionDays = 30)

    # Every directory the loop, review, or release flows write to.
    $protected = @(
        'loop-evidence', 'loop-history', 'review-evidence',
        'evidence', 'final-evidence', 'session-evidence', 'cursor-evidence'
    )
    $stateDir = Get-LoopStateDirectory
    if (-not (Test-Path -LiteralPath $stateDir)) { return }

    $cutoff = (Get-Date).AddDays(-$RetentionDays)
    $removed = 0

    foreach ($dir in @(Get-ChildItem -LiteralPath $stateDir -Directory -ErrorAction SilentlyContinue)) {
        if ($dir.Name -in $protected) { continue }

        try {
            # The directory's own timestamp gates the empty case, so a freshly
            # created placeholder is never a candidate.
            if ($dir.LastWriteTime -ge $cutoff) { continue }

            $files = @(Get-ChildItem -LiteralPath $dir.FullName -Recurse -File -ErrorAction SilentlyContinue)
            $newestFile = if ($files.Count -gt 0) { ($files | Measure-Object -Property LastWriteTime -Maximum).Maximum } else { $null }
            if ($newestFile -and $newestFile -ge $cutoff) { continue }

            Remove-Item -LiteralPath $dir.FullName -Recurse -Force -ErrorAction Stop
            $removed++
        } catch {
            Write-Verbose "State cleanup skipped '$($dir.Name)': $_"
        }
    }

    if ($removed -gt 0) {
        Write-CliOutput "$($C.d)  Pruned $removed state director$(if ($removed -eq 1) { 'y' } else { 'ies' }) untouched for over $RetentionDays days.$($C.n)"
    }
}
