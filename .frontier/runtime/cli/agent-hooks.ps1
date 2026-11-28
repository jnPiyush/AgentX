# Frontier CLI module 'agent-hooks': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# HOOK: Agent lifecycle hooks (start/finish)
# ---------------------------------------------------------------------------

function Invoke-AgentHookCmd {
    $phase = Get-Flag @('-p', '--phase', '-Phase')
    if (-not $phase -and $Script:SubArgs.Count -gt 0) { $phase = $Script:SubArgs[0] }
    $agent = Get-Flag @('-a', '--agent', '-Agent')
    if (-not $agent -and $Script:SubArgs.Count -gt 1) { $agent = $Script:SubArgs[1] }
    $issue = [int](Get-Flag @('-i', '--issue', '-Issue') '')
    if (-not $issue -and $Script:SubArgs.Count -gt 2) { $issue = [int]$Script:SubArgs[2] }

    if (-not $phase -or -not $agent) { Write-CliOutput 'Usage: frontier hook <start|finish> <agent> [issue]'; return }

    $data = Read-JsonFile $Script:STATE_FILE
    if (-not $data) { $data = [PSCustomObject]@{} }

    if ($phase -eq 'start') {
        $status = if ($agent -eq 'reviewer') { 'reviewing' } else { 'working' }
        $entry = [PSCustomObject]@{ status = $status; issue = $(if ($issue) { $issue } else { $null }); lastActivity = Get-Timestamp }
        try {
            [void](Invoke-LoopGit @('rev-parse', '--git-dir'))
            $entry | Add-Member -NotePropertyName coveredBaseline -NotePropertyValue @(Get-LoopCoveredSnapshot)
        } catch {
            Write-CliOutput "WARN: cannot establish mutation scope; handoff will require engineering evidence: $_"
        }
        $data | Add-Member -NotePropertyName $agent -NotePropertyValue $entry -Force
        Write-JsonFile $Script:STATE_FILE $data
        $issueRef = if ($issue) { " (issue #$issue)" } else { '' }
        Write-CliOutput "$($C.g)  [PASS] $agent -> $status$issueRef$($C.n)"
    } elseif ($phase -eq 'finish') {
        # -----------------------------------------------------------------
        # QUALITY GATE: block finish unless quality loop is status=complete.
        # active=true AND cancelled both block.
        # Applies to: engineer, reviewer, auto-fix-reviewer, and all other
        # roles that run the iterative quality loop.
        # -----------------------------------------------------------------
        $reviewOnly = $false
        if ($data.PSObject.Properties.Name -contains $agent) {
            $reviewStart = $data.$agent
            if ($reviewStart.status -in @('reviewing', 'working') -and $reviewStart.issue -eq $(if ($issue) { $issue } else { $null }) -and
                $reviewStart.PSObject.Properties.Name -contains 'coveredBaseline') {
                try {
                    [void](Invoke-LoopGit @('rev-parse', '--git-dir'))
                    $reviewOnly = (ConvertTo-LoopScopeJson $reviewStart.coveredBaseline) -ceq (ConvertTo-LoopScopeJson @(Get-LoopCoveredSnapshot))
                } catch {
                    Write-CliOutput "BLOCK: cannot verify review-only scope: $_"
                    exit 1
                }
            }
        }
        if (-not $reviewOnly) {
            $loopState = Read-JsonFile $Script:LOOP_STATE_FILE
            if ($loopState -and $loopState.active -eq $true) {
                Write-CliOutput "$($C.r)  [FAIL] QUALITY LOOP STILL ACTIVE -- cannot finish yet.$($C.n)"
                Write-CliOutput "$($C.y)  Loop iteration $($loopState.iteration)/$($loopState.maxIterations) is in progress.$($C.n)"
                Write-CliOutput "$($C.d)  Run: frontier loop iterate -s <summary>  (to record progress)$($C.n)"
                Write-CliOutput "$($C.d)  Run: frontier loop complete -s <summary>  (when criteria met)$($C.n)`n"
                exit 1
            }
            $staleReason = Get-LoopStateStaleReason $loopState $issue
            if ($staleReason) {
                Write-CliOutput "$($C.r)  [FAIL] Quality loop is stale ($staleReason).$($C.n)"
                Write-CliOutput "$($C.y)  Start a new loop for the current task before handoff.$($C.n)`n"
                exit 1
            }
            if (-not $loopState -or $loopState.status -ne 'complete') {
                $reason = if (-not $loopState) { 'no loop was started' } else { "loop status is '$($loopState.status)'" }
                Write-CliOutput "$($C.r)  [FAIL] Quality loop not completed ($reason).$($C.n)"
                Write-CliOutput "$($C.y)  A completed loop ('frontier loop complete') is required before handoff.$($C.n)"
                Write-CliOutput "$($C.d)  Cancelling a loop does not satisfy the quality gate.$($C.n)`n"
                exit 1
            }
            try { Assert-LoopReviewCurrent $loopState }
            catch { Write-CliOutput "$($C.r)  [FAIL] $($_.Exception.Message)$($C.n)"; exit 1 }
            try {
                $approvedEntry = Get-LoopLatestReviewEntry $loopState
                if ($loopState.loopConsumed -or -not $approvedEntry -or
                    $approvedEntry.PSObject.Properties.Name -notcontains 'coveredScope' -or
                    (ConvertTo-LoopScopeJson $approvedEntry.coveredScope) -cne (ConvertTo-LoopScopeJson @(Get-LoopCoveredScope $loopState))) {
                    throw 'Covered mutations require matching unconsumed covered approval.'
                }
            } catch {
                Write-CliOutput "BLOCK: cannot finish covered mutations: $_"
                exit 1
            }
            Invoke-LoopGateCheck -ReturnOnSuccess
        }

        $entry = [PSCustomObject]@{ status = 'done'; issue = $(if ($issue) { $issue } else { $null }); lastActivity = Get-Timestamp }
        $data | Add-Member -NotePropertyName $agent -NotePropertyValue $entry -Force
        Write-JsonFile $Script:STATE_FILE $data
        Write-CliOutput "$($C.g)  [PASS] $agent -> done$($C.n)"
    }
}
