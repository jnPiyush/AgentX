# Frontier CLI module 'sprint': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# SPRINT: One-shot full pipeline execution
# ---------------------------------------------------------------------------

function Invoke-SprintCmd {
    $issueNumber = Get-Flag @('-i', '--issue')
    $dryRun = Test-Flag @('--dry-run', '-d')
    $skipHygiene = Test-Flag @('--skip-hygiene')
    $normalizedArgs = @($Script:SubArgs | ForEach-Object { [string]$_ })
    $descriptionParts = @()
    $skipNextArg = $false
    foreach ($arg in $normalizedArgs) {
        if ($skipNextArg) {
            $skipNextArg = $false
            continue
        }

        if ($arg -in @('-i', '--issue')) {
            $skipNextArg = $true
            continue
        }

        if ($arg.StartsWith('-')) {
            continue
        }

        $descriptionParts += $arg
    }
    $description = $descriptionParts -join ' '
    $sprintScope = if ($issueNumber -and -not [string]::IsNullOrWhiteSpace($description)) {
        "issue #${issueNumber}: $description"
    } elseif ($issueNumber) {
        "issue #${issueNumber}"
    } else {
        $description
    }

    if ([string]::IsNullOrWhiteSpace($description) -and [string]::IsNullOrWhiteSpace($issueNumber)) {
        Write-CliOutput "`n$($C.c)  Sprint -- Full Pipeline Execution$($C.n)"
        Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
        Write-CliOutput "$($C.w)  Usage:$($C.n)"
        Write-CliOutput "    frontier sprint `"Add user authentication`""
        Write-CliOutput "    frontier sprint -i 42"
        Write-CliOutput "    frontier sprint `"Fix login bug`" --skip-hygiene"
        Write-CliOutput "    frontier sprint `"Redesign dashboard`" --dry-run"
        Write-CliOutput ""
        Write-CliOutput "$($C.w)  Pipeline Stages:$($C.n)"
        Write-CliOutput "    1. Plan     -- Create execution plan and validate scope"
        Write-CliOutput "    2. Build    -- Implement changes with iterative quality loop"
        Write-CliOutput "    3. Review   -- Self-review with structured findings"
        Write-CliOutput "    4. Hygiene  -- Code hygiene sweep (skip with --skip-hygiene)"
        Write-CliOutput "    5. Discover -- Extract patterns from this session"
        Write-CliOutput ""
        Write-CliOutput "$($C.w)  Flags:$($C.n)"
        Write-CliOutput "    -i, --issue <number>   Work on existing issue"
        Write-CliOutput "    --dry-run              Show pipeline plan without executing"
        Write-CliOutput "    --skip-hygiene         Skip code hygiene pass"
        Write-CliOutput ""
        return
    }

    Write-CliOutput "`n$($C.c)  Sprint -- Full Pipeline$($C.n)"
    Write-CliOutput "$($C.d)  =============================================$($C.n)"

    $stages = @(
        @{ name = 'Plan';     description = 'Create execution plan and validate scope' }
        @{ name = 'Build';    description = 'Implement changes with iterative quality loop' }
        @{ name = 'Review';   description = 'Self-review with structured findings' }
    )
    if (-not $skipHygiene) {
        $stages += @{ name = 'Hygiene';  description = 'Code hygiene sweep on changed files' }
    }
    $stages += @{ name = 'Discover'; description = 'Extract patterns from this session' }

    $stageNum = 1
    foreach ($stage in $stages) {
        Write-CliOutput "`n$($C.y)  [$stageNum/$($stages.Count)] $($stage.name)$($C.n) -- $($stage.description)"

        if ($dryRun) {
            Write-CliOutput "$($C.d)    (dry-run: would execute $($stage.name) stage)$($C.n)"
            $stageNum++
            continue
        }

        switch ($stage.name) {
            'Plan' {
                # Stage 1: Create or load plan
                if ($issueNumber) {
                    Write-CliOutput "    Loading issue #$issueNumber..."
                    try {
                        & "$Script:INSTALL_RUNTIME_DIR/frontier.ps1" issue get -n $issueNumber 2>$null | Out-Null
                        Write-CliOutput "    $($C.g)[PASS]$($C.n) Issue #$issueNumber loaded"
                    } catch {
                        Write-CliOutput "    $($C.r)[FAIL]$($C.n) Could not load issue #$issueNumber"
                        return
                    }
                }
                $prompt = if ($issueNumber) { "Plan work for $sprintScope" } else { "Plan: $description" }
                Write-CliOutput "    $($C.g)[PASS]$($C.n) Plan scope: $prompt"
            }
            'Build' {
                # Stage 2: Run agentic loop
                Write-CliOutput "    Starting iterative build..."
                try {
                    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'agentic-runner.ps1')
                    $buildPrompt = if ($issueNumber) {
                        "Implement $sprintScope"
                    } else {
                        "Implement: $description"
                    }
                    $params = @{
                        Agent = 'engineer'
                        Prompt = $buildPrompt
                        MaxIterations = 10
                        WorkspaceRoot = $Script:ROOT
                    }
                    if (Test-Flag @('--autonomous')) { $params.InteractionMode = 'autonomous' }
                    if ($issueNumber) { $params.IssueNumber = [int]$issueNumber }
                    $result = Invoke-AgenticLoop @params
                    if (Test-AgenticLoopResultSucceeded -Result $result) {
                        Write-CliOutput "    $($C.g)[PASS]$($C.n) Build completed ($($result.exitReason))"
                    } elseif ($result -and $result.exitReason -eq 'candidate_ready') {
                        Write-CliOutput "    [PENDING] Candidate $($result.sessionId) requires review and explicit acceptance; ship is paused."
                        $global:LASTEXITCODE = 3
                        return
                    } elseif ($result -and $result.exitReason -eq 'human_required') {
                        Write-CliOutput "    [PENDING] Session $($result.sessionId) awaits user input; sprint is paused."
                        $global:LASTEXITCODE = 2
                        return
                    } else {
                        $exitReason = if ($result) { [string]$result.exitReason } else { 'no-result' }
                        Write-CliOutput "    $($C.r)[FAIL]$($C.n) Build did not complete ($exitReason)"
                        $global:LASTEXITCODE = 1
                        return
                    }
                } catch {
                    Write-CliOutput "    $($C.r)[FAIL]$($C.n) Build encountered error: $($_.Exception.Message)"
                    $global:LASTEXITCODE = 1
                    return
                }
            }
            'Review' {
                # Stage 3: Self-review
                Write-CliOutput "    Running self-review..."
                try {
                    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'agentic-runner.ps1')
                    $reviewParams = @{
                        Agent = 'reviewer'
                        Prompt = if ($issueNumber) { "Review changes for $sprintScope" } else { "Review changes for: $description" }
                        MaxIterations = 5
                        WorkspaceRoot = $Script:ROOT
                        InteractionMode = 'autonomous'
                    }
                    if ($issueNumber) { $reviewParams.IssueNumber = [int]$issueNumber }
                    $reviewResult = Invoke-AgenticLoop @reviewParams
                    if (Test-AgenticLoopResultSucceeded -Result $reviewResult) {
                        Write-CliOutput "    $($C.g)[PASS]$($C.n) Review completed ($($reviewResult.exitReason))"
                    } elseif ($reviewResult -and $reviewResult.exitReason -eq 'candidate_ready') {
                        Write-CliOutput "    [PENDING] Review result $($reviewResult.sessionId) requires independent acceptance."
                        $global:LASTEXITCODE = 3
                        return
                    } else {
                        $exitReason = if ($reviewResult) { [string]$reviewResult.exitReason } else { 'no-result' }
                        Write-CliOutput "    $($C.r)[FAIL]$($C.n) Review did not complete ($exitReason)"
                        $global:LASTEXITCODE = 1
                        return
                    }
                } catch {
                    Write-CliOutput "    $($C.r)[FAIL]$($C.n) Review encountered error: $($_.Exception.Message)"
                    $global:LASTEXITCODE = 1
                    return
                }
            }
            'Hygiene' {
                # Stage 4: Code hygiene sweep -- advisory. Identifies scope and points to the code-hygiene skill.
                # Actual analysis is performed by an agent reading .github/skills/development/code-hygiene/SKILL.md.
                Write-CliOutput "    Identifying code hygiene sweep scope..."
                try {
                    $changedFiles = @(& git diff --name-only HEAD 2>$null | Where-Object { $_.Trim() } | Select-Object -Unique)
                    $fileCount = ($changedFiles | Measure-Object).Count
                    if ($fileCount -gt 0) {
                        Write-CliOutput "    $($C.c)[INFO]$($C.n) Hygiene scope: $fileCount file(s) changed -- run 'code-hygiene' skill for analysis"
                    } else {
                        Write-CliOutput "    $($C.c)[INFO]$($C.n) No uncommitted changes detected; hygiene sweep skipped"
                    }
                } catch {
                    Write-CliOutput "    $($C.y)[WARN]$($C.n) Could not determine changed files"
                }
            }
            'Discover' {
                # Stage 5: Pattern discovery
                Write-CliOutput "    Extracting patterns from this session..."
                try {
                    Invoke-DiscoverRun
                    Write-CliOutput "    $($C.g)[PASS]$($C.n) Pattern discovery complete"
                } catch {
                    Write-CliOutput "    $($C.y)[WARN]$($C.n) Pattern discovery encountered error: $($_.Exception.Message)"
                }
            }
        }

        $stageNum++
    }

    Write-CliOutput "`n$($C.g)  Sprint complete!$($C.n)"
    if ($issueNumber) {
        Write-CliOutput "$($C.d)  Issue: #${issueNumber}$($C.n)"
    }
    Write-CliOutput "$($C.d)  Stages: $($stages.Count) executed$($C.n)`n"
    # Advisory discovery may run Git probes that fail in a new or non-Git workspace.
    # Reaching this point, rather than the last auxiliary native exit, defines success.
    $global:LASTEXITCODE = 0
}
