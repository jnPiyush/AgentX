# Frontier CLI module 'validate': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# VALIDATE: Pre-handoff validation
# ---------------------------------------------------------------------------

function Get-StageGateEvaluatorPath {
    # Handoff gates run the installed evaluator and catalog so a workspace copy cannot
    # shadow them (same trust rule as the code-quality gate).
    $candidateRoots = if ($Script:ROOT -ne $Script:INSTALL_ROOT) { @($Script:INSTALL_ROOT) } else { @($Script:ROOT) }
    foreach ($basePath in $candidateRoots) {
        $candidate = Join-Path $basePath 'scripts/score-stage-gate.ps1'
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    return $null
}

function Get-StageGateMode {
    $value = Get-ConfigValue (Get-FrontierConfig) 'stageGates' 'advisory'
    if ($value -is [bool]) { return $(if ($value) { 'required' } else { 'off' }) }
    $normalized = ([string]$value).Trim().ToLowerInvariant()
    if ($normalized -in @('off', 'advisory', 'required')) { return $normalized }
    # Fail closed: a typo must not silently weaken the gate.
    Write-CliOutput "  $($C.y)[WARN]$($C.n) Unknown stageGates value '$value'; enforcing required (valid: advisory, required, off)."
    return 'required'
}

function Invoke-StageGateEvaluator([string]$Mode, [string]$Stage, [string[]]$Paths, [string]$ReportPath = '') {
    $scriptPath = Get-StageGateEvaluatorPath
    if (-not $scriptPath) {
        return [PSCustomObject]@{ available = $false; exitCode = 2; result = $null; output = 'scripts/score-stage-gate.ps1 is missing from the Frontier runtime.' }
    }
    $arguments = @('-NoProfile', '-NonInteractive', '-File', $scriptPath, $Mode, '-Stage', $Stage,
        '-Path', ($Paths -join ','), '-WorkspaceRoot', $Script:ROOT, '-Json')
    if ($ReportPath) { $arguments += @('-ReportPath', $ReportPath) }
    $startInfo = [Diagnostics.ProcessStartInfo]::new('pwsh')
    $startInfo.WorkingDirectory = $Script:ROOT
    foreach ($argument in $arguments) { $startInfo.ArgumentList.Add([string]$argument) }
    $execution = Invoke-LoopCheckProcess -StartInfo $startInfo -TimeoutMilliseconds 60000
    $result = $null
    foreach ($line in @($execution.output -split "`r?`n")) {
        if (-not ([string]$line).TrimStart().StartsWith('{')) { continue }
        try {
            $candidate = ([string]$line) | ConvertFrom-Json -Depth 20 -ErrorAction Stop
            if ($candidate.PSObject.Properties.Name -contains 'status') { $result = $candidate }
        } catch { continue }
    }
    $exitCode = if ($execution.exitCode -eq 0 -and -not $result) { 1 } else { $execution.exitCode }
    return [PSCustomObject]@{ available = $true; exitCode = $exitCode; result = $result; output = $execution.output }
}

function Invoke-StageGateCmd {
    $scriptPath = Get-StageGateEvaluatorPath
    if (-not $scriptPath) {
        Write-CliOutput "$($C.r)  Error: scripts/score-stage-gate.ps1 not found in the Frontier runtime.$($C.n)"
        exit 2
    }
    $arguments = @($Script:SubArgs | ForEach-Object { if ($_ -in @('--json', '-j')) { '-Json' } else { $_ } })
    if ($arguments -notcontains '-WorkspaceRoot') { $arguments += @('-WorkspaceRoot', $Script:ROOT) }
    & pwsh -NoProfile -File $scriptPath @arguments
    exit $LASTEXITCODE
}

function Invoke-ValidateCmd {
    $rawNum = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { '0' }
    $num = [int]$rawNum
    $role = if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1] } else { '' }
    if (-not $num -or -not $role) { Write-CliOutput 'Usage: frontier validate <issue-number> <role>'; exit 1 }

    Write-CliOutput "`n$($C.c)  Handoff Validation: #$num [$role]$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    $script:validationPass = $true
    function Test-Check([bool]$ok, [string]$msg) {
        $mark = if ($ok) { "$($C.g)[PASS]" } else { "$($C.r)[FAIL]" }
        Write-CliOutput "  $mark $msg$($C.n)"
        if (-not $ok) { $script:validationPass = $false }
    }

    # Stage gate: deterministic checks warn (advisory) or block (required); an existing
    # reviewer report must always pass. See evaluation/rubrics/stage-gates.md.
    function Test-StageGate([string]$Stage, [string[]]$Paths) {
        $mode = Get-StageGateMode
        if ($mode -eq 'off') { return }
        if (@($Paths | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Script:ROOT $_) -PathType Leaf) }).Count -gt 0) { return }
        $plan = Invoke-StageGateEvaluator 'Plan' $Stage $Paths
        if (-not $plan.available -or -not $plan.result -or $plan.exitCode -gt 1) {
            $detail = if ($plan.result) { $plan.result.message } else { ([string]$plan.output).Trim() }
            if ($mode -eq 'required') { Test-Check $false "Stage gate '$Stage' evaluator ran ($detail)" }
            else { Write-CliOutput "  $($C.y)[WARN]$($C.n) Stage gate '$Stage' unavailable: $detail" }
            return
        }
        $failedChecks = @($plan.result.checks | Where-Object { -not $_.passed })
        foreach ($check in $failedChecks) {
            if ($mode -eq 'required') { Test-Check $false "Stage gate: $($check.file): $($check.message)" }
            else { Write-CliOutput "  $($C.y)[WARN]$($C.n) Stage gate: $($check.file): $($check.message)" }
        }
        if ($failedChecks.Count -eq 0) { Test-Check $true "Stage gate '$Stage' deterministic checks" }

        $reportPath = "docs/artifacts/reviews/gates/GATE-$Stage-$num.json"
        if (Test-Path -LiteralPath (Join-Path $Script:ROOT $reportPath) -PathType Leaf) {
            $validation = Invoke-StageGateEvaluator 'Validate' $Stage $Paths $reportPath
            $passed = $validation.exitCode -eq 0 -and $validation.result -and $validation.result.status -eq 'passed'
            $score = if ($validation.result -and $validation.result.PSObject.Properties['score']) { " $($validation.result.score)/100" } else { '' }
            Test-Check $passed "Stage gate '$Stage' review report$score ($reportPath)"
            if (-not $passed -and $validation.result -and $validation.result.PSObject.Properties['failures']) {
                foreach ($failure in @($validation.result.failures | Select-Object -First 8)) { Write-CliOutput "      - $failure" }
            }
        } elseif ($mode -eq 'required') {
            Test-Check $false "Stage gate '$Stage' review report exists ($reportPath)"
        } else {
            Write-CliOutput "  $($C.d)[INFO] No stage-gate review at $reportPath; run 'frontier stage-gate plan -Stage $Stage -Path $($Paths -join ',')'.$($C.n)"
        }
    }

    switch ($role) {
        'pm' {
            Test-Check (Test-Path (Join-Path $Script:ROOT "docs/artifacts/prd/PRD-$num.md")) "PRD-$num.md exists"
            Test-StageGate 'requirements' @("docs/artifacts/prd/PRD-$num.md")
        }
        'ux' {
            Test-Check (Test-Path (Join-Path $Script:ROOT "docs/ux/UX-$num.md")) "UX-$num.md exists"
            Test-StageGate 'ux' @("docs/ux/UX-$num.md")
        }
        'architect' {
            Test-Check (Test-Path (Join-Path $Script:ROOT "docs/artifacts/adr/ADR-$num.md")) "ADR-$num.md exists"
            Test-Check (Test-Path (Join-Path $Script:ROOT "docs/artifacts/specs/SPEC-$num.md")) "SPEC-$num.md exists"
            Test-StageGate 'architecture' @("docs/artifacts/adr/ADR-$num.md", "docs/artifacts/specs/SPEC-$num.md")
        }
        'engineer' {
            $gitLog = & git log --oneline --grep="#$num" -1 2>$null
            Test-Check ([bool]$gitLog) "Commits reference #$num"

            # Quality loop check: loop must be status=complete (cancelled does NOT satisfy this).
            $loopState = Read-JsonFile $Script:LOOP_STATE_FILE
            $loopActive = $loopState -and $loopState.active -eq $true
            $loopComplete = $loopState -and $loopState.status -eq 'complete'
            $loopStaleReason = Get-LoopStateStaleReason $loopState $num
            Test-Check (-not $loopActive) "Quality loop not still running (finish it first)"
            Test-Check $loopComplete "Quality loop is complete (cancelled does not satisfy this gate)"
            Test-Check (-not $loopStaleReason) "Quality loop is current for issue #$num"
            if ($loopComplete -and -not $loopStaleReason) {
                try { Assert-LoopReviewCurrent $loopState; Test-Check $true 'Approved review matches current files' }
                catch { Test-Check $false $_.Exception.Message }
            }
        }
        'reviewer' {
            Test-Check (Test-Path (Join-Path $Script:ROOT "docs/artifacts/reviews/REVIEW-$num.md")) "REVIEW-$num.md exists"
            Test-StageGate 'review' @("docs/artifacts/reviews/REVIEW-$num.md")
        }
        'devops' {
            Test-Check (Test-Path (Join-Path $Script:ROOT '.github/workflows')) 'Workflows directory exists'
        }
        'data-scientist' {
            Test-Check (Test-Path (Join-Path $Script:ROOT 'docs/data-science')) 'Data science docs directory exists'
        }
        'fabric-engineer' {
            Test-Check (Test-Path (Join-Path $Script:ROOT 'fabric')) 'Fabric artifacts directory exists'
            Test-Check (Test-Path (Join-Path $Script:ROOT 'docs/fabric')) 'Fabric documentation directory exists'
        }
        'power-platform-builder' {
            Test-Check (Test-Path (Join-Path $Script:ROOT 'solutions')) 'Power Platform solutions directory exists'
        }
        'tester' {
            Test-Check (Test-Path (Join-Path $Script:ROOT 'tests')) 'Tests directory exists'
            # The Tester agent writes CERT-<issue>.md; TEST-<issue>.md is the legacy name.
            $certification = @("docs/testing/CERT-$num.md", "docs/testing/TEST-$num.md") |
                Where-Object { Test-Path -LiteralPath (Join-Path $Script:ROOT $_) -PathType Leaf } | Select-Object -First 1
            Test-Check ([bool]$certification) "Certification report exists (docs/testing/CERT-$num.md)"
            if ($certification) { Test-StageGate 'certification' @($certification) }
        }
        'consulting-research' {
            Test-Check (Test-Path (Join-Path $Script:ROOT 'docs/coaching')) 'Coaching docs directory exists'
        }
        default {
            Write-CliOutput "  Unknown role: $role"
            $script:validationPass = $false
        }
    }

    if ($script:validationPass) {
        Write-CliOutput "`n$($C.g)  VALIDATION PASSED$($C.n)`n"
    } else {
        Write-CliOutput "`n$($C.r)  VALIDATION FAILED$($C.n)`n"
        exit 1
    }
}
