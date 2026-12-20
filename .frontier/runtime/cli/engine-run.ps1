# Frontier CLI module 'engine-run': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# ENGINE: execution engine selection and HydraFusion readiness
# ---------------------------------------------------------------------------

function Invoke-EngineCmd {
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'hydrafusion/engine.ps1')
    $global:LASTEXITCODE = 0
    $action = if ($Script:SubArgs.Count -gt 0 -and $Script:SubArgs[0] -notmatch '^-') { $Script:SubArgs[0] } else { 'status' }
    if ($action -in @('inspect', 'accept', 'discard', 'recover')) {
        try {
            if ($Script:SubArgs.Count -lt 2) { throw "engine $action requires a candidate ID." }
            $id = $Script:SubArgs[1]
            if ($action -eq 'accept') {
                $review = Get-Flag @('--review') ''
                if (-not $review) { throw 'engine accept requires --review <independently-recorded-report.json>.' }
                $run = Complete-HydraFusionCandidate -WorkspaceRoot $Script:ROOT -RunId $id -ReviewPath $review
                $global:LASTEXITCODE = 3
            } elseif ($action -eq 'discard') {
                $run = Remove-HydraFusionCandidate $Script:ROOT $id
            } elseif ($action -eq 'recover') {
                $run = Repair-HydraFusionInterruptedRun $Script:ROOT $id
            } else { $run = Get-HydraFusionRun $Script:ROOT $id }
            if ($Script:JsonOutput) { [Console]::Out.WriteLine((ConvertTo-Json -InputObject $run -Depth 30 -Compress)) }
            else {
                Write-CliOutput "  Candidate ${id}: $($run['status'])"
                Write-CliOutput "  Artifacts: $($run['scratch'])"
                Write-CliOutput '  Candidate acceptance does not complete the owner quality loop.'
            }
        } catch {
            $global:LASTEXITCODE = 1
            if ($Script:JsonOutput) { [Console]::Out.WriteLine((@{ status = 'error'; message = $_.Exception.Message } | ConvertTo-Json -Compress)) }
            else { Write-CliOutput "  [FAIL] $($_.Exception.Message)" }
        }
        return
    }
    if ($action -ne 'status') { throw 'engine supports status, inspect, accept, discard and recover.' }
    $cfg = Get-FrontierConfig
    $choice = $null
    $problem = ''
    try { $choice = Resolve-FrontierExecutionEngine -Requested '' -Config $cfg } catch { $problem = $_.Exception.Message }
    $readiness = [ordered]@{ ready = $false; cliPath = ''; cliVersion = ''; minimumVersion = [string]$Script:HydraFusionMinimumCliVersion; reason = '' }
    try {
        $cli = Resolve-HydraFusionCli -WorkspaceRoot $Script:ROOT
        $readiness.ready = $true
        $readiness.cliPath = $cli.path
        $readiness.cliVersion = [string]$cli.version
    } catch { $readiness.reason = $_.Exception.Message }
    $report = [ordered]@{
        engine = $(if ($choice) { $choice.engine } else { '' }); source = $(if ($choice) { $choice.source } else { '' })
        configError = $problem; hydraFusion = $readiness
    }
    if ($Script:JsonOutput) {
        [Console]::Out.WriteLine(($report | ConvertTo-Json -Depth 5 -Compress))
    } else {
        Write-CliOutput "$($C.c)  Frontier Execution Engine$($C.n)"
        if ($problem) { Write-CliOutput "$($C.r)  [FAIL] $problem$($C.n)" }
        else { Write-CliOutput "  engine = $($report.engine) ($($report.source))" }
        if ($readiness.ready) {
            Write-CliOutput "$($C.g)  [PASS] Required CLI capabilities found: $($readiness.cliVersion) at $($readiness.cliPath)$($C.n)"
        } else {
            Write-CliOutput "$($C.y)  [WARN] HydraFusion unavailable: $($readiness.reason)$($C.n)"
        }
        Write-CliOutput "$($C.d)  Select a preauthorized candidate with 'frontier run <agent> <prompt> --engine hydrafusion --interaction autonomous'. Setting executionEngine alone does not authorize automation.$($C.n)"
        Write-CliOutput "$($C.d)  This does not verify account entitlement; execution also requires an active owner loop and an explicit credit budget.$($C.n)"
    }
    if ($problem) { $global:LASTEXITCODE = 1 }
}

# ---------------------------------------------------------------------------
# RUN: Agentic loop execution (LLM + tools via GitHub Models API)
# ---------------------------------------------------------------------------

function Invoke-RunCmd {
    $global:LASTEXITCODE = 0
    # Dot-source the agentic runner module
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'agentic-runner.ps1')

    $agent = Get-Flag @('-a', '--agent')
    $prompt = Get-Flag @('-p', '--prompt')
    $model = Get-Flag @('-m', '--model')
    $max = [int](Get-Flag @('--max', '-n') '30')
    $issue = [int](Get-Flag @('-i', '--issue') '0')
    $resumeSession = Get-Flag @('--resume-session')
    $clarificationResponse = Get-Flag @('--clarification-response')
    $inputDecision = Get-Flag @('--input-decision') ''
    $inputId = Get-Flag @('--input-id') ''
    $planVersion = [int](Get-Flag @('--plan-version') '0')
    $planDigest = Get-Flag @('--plan-digest') ''
    $interactionMode = Get-Flag @('--interaction') ''
    $sessionInfo = Get-Flag @('--session-info') ''
    if ($sessionInfo) {
        $infoSession = Read-Session $sessionInfo $Script:ROOT
        if (-not $infoSession) { throw "Session '$sessionInfo' not found." }
        $storedInteraction = Get-MessageFieldValue $infoSession.meta 'interaction'
        if ($storedInteraction) {
            $state = ConvertFrom-RunnerInteraction $storedInteraction $sessionInfo $Script:ROOT ([string]$infoSession.meta.agentName)
            $info = @{
                sessionId = $sessionInfo; agent = $state.agent; mode = $state.mode; phase = $state.phase
                planVersion = $state.planVersion; digest = $state.digest
                progress = @($state.progress)
                pendingInteraction = Get-InteractionPendingView $state
            }
        } else {
            $info = @{ sessionId = $sessionInfo; agent = $infoSession.meta.agentName; phase = 'legacy_clarification'; pendingInteraction = $null }
        }
        [Console]::Out.WriteLine(($info | ConvertTo-Json -Depth 20 -Compress))
        return
    }

    if (-not $agent -and $Script:SubArgs.Count -gt 0 -and $Script:SubArgs[0] -notmatch '^-') {
        $agent = $Script:SubArgs[0]
    }
    if (-not $prompt -and $Script:SubArgs.Count -gt 1 -and $Script:SubArgs[1] -notmatch '^-') {
        # Collect remaining non-flag args as the prompt
        $promptParts = @()
        for ($i = 1; $i -lt $Script:SubArgs.Count; $i++) {
            if ($Script:SubArgs[$i] -match '^-') { break }
            $promptParts += $Script:SubArgs[$i]
        }
        if ($promptParts.Count -gt 0) { $prompt = $promptParts -join ' ' }
    }

    if (-not $agent -and -not $resumeSession) {
        Write-CliOutput "`n$($C.c)  Frontier Run - Agentic Loop (LLM + Tools)$($C.n)"
        Write-CliOutput "$($C.d)  Auto-detects GitHub-hosted providers by default; explicit llmProvider config can also target Claude Code readiness.$($C.n)"
        Write-CliOutput "$($C.d)  For Claude/Gemini/o-series via GitHub, run: gh auth refresh -s copilot$($C.n)"
        Write-CliOutput "$($C.d)  For Claude Code readiness, install Claude Code and run: claude auth login$($C.n)`n"
        Write-CliOutput "$($C.w)  Usage:$($C.n)"
        Write-CliOutput '  frontier run <agent> <prompt>'
        Write-CliOutput '  frontier run -a engineer -p "Fix the failing tests"'
        Write-CliOutput '  frontier run architect "Design the auth system" -i 42'
        Write-CliOutput '  frontier run engineer "Implement login" --max 20 -m gpt-4.1'
        Write-CliOutput '  frontier run engineer "Preauthorized bounded task" --interaction autonomous'
        Write-CliOutput '  frontier run --session-info <session-id> --json'
        Write-CliOutput '  frontier run --resume-session <id> --input-id <input-id> --input-decision approve --plan-version 1 --plan-digest <sha256>'
        Write-CliOutput '  frontier run --resume-session <id> --input-id <input-id> --input-decision revise --plan-version 1 --plan-digest <sha256> --clarification-response "Requested changes"'
        Write-CliOutput '  frontier run --resume-session <id> --input-id <input-id> --input-decision answer --clarification-response "Your answer"'
        Write-CliOutput '  frontier run --resume-session <id> --input-decision continue --plan-version <version> --plan-digest <sha256>'
        Write-CliOutput '  frontier run engineer "Smoke prompt" --no-loop-sync   (do not record into the active quality loop)'
        Write-CliOutput '  frontier run engineer "Bounded candidate" --engine hydrafusion --interaction autonomous'
        Write-CliOutput '  frontier run --resume-session <session-id> --clarification-response "Use the existing auth flow"'
        Write-CliOutput '  Exit codes: 0 execution finished, 1 error/incomplete, 2 awaiting input, 3 candidate pending review, 4 cancelled.'
        Write-CliOutput "`n$($C.w)  Available agents:$($C.n)"
        foreach ($agentFilePath in (Get-AgentDefinitionFiles)) {
            $f = Get-Item $agentFilePath
                $name = $f.BaseName -replace '\.agent$', ''
                Write-CliOutput "  $($C.c)$name$($C.n)"
        }
        Write-CliOutput ''
        return
    }

    if ($resumeSession) {
        $session = Read-Session -sessionId $resumeSession -root $Script:ROOT
        if (-not $session) {
            Write-CliOutput "$($C.r)  [FAIL] Session '$resumeSession' not found.$($C.n)"
            $global:LASTEXITCODE = 1
            return
        }

        if (-not $agent) {
            $agent = [string]$session.meta.agentName
        }

        if (-not $clarificationResponse -and -not $inputDecision) {
            Write-CliOutput "$($C.r)  [FAIL] Clarification response required. Use: frontier run --resume-session $resumeSession --clarification-response \"your guidance\"$($C.n)"
            $global:LASTEXITCODE = 1
            return
        }
    } elseif (-not $prompt) {
        Write-CliOutput "$($C.r)  [FAIL] Prompt required. Use: frontier run $agent \"your prompt\"$($C.n)"
        $global:LASTEXITCODE = 1
        return
    }

    if ($resumeSession) {
        Write-CliOutput "`n$($C.c)  Resuming agentic loop...$($C.n)`n"
    } else {
        Write-CliOutput "`n$($C.c)  Starting agentic loop...$($C.n)`n"
    }

    $params = @{
        Agent = $agent
        WorkspaceRoot = $Script:ROOT
    }
    if (-not $resumeSession -or (Test-Flag @('--max', '-n'))) { $params['MaxIterations'] = $max }
    if ($resumeSession) {
        $params['ResumeSessionId'] = $resumeSession
        $params['HumanClarificationResponse'] = $clarificationResponse
        $params['InputDecision'] = $inputDecision
        $params['InputId'] = $inputId
        $params['PlanVersion'] = $planVersion
        $params['PlanDigest'] = $planDigest
    } else {
        if ($inputDecision -or $inputId -or $planVersion -or $planDigest) { throw 'Input decisions require --resume-session.' }
        $params['Prompt'] = $prompt
    }
    if ($interactionMode) { $params['InteractionMode'] = $interactionMode }
    if ($issue) { $params['IssueNumber'] = $issue }
    if ($model) { $params['Model'] = $model }
    $engine = Get-Flag @('--engine')
    if ($resumeSession -and -not $engine) { $engine = 'native' }
    if ($engine) { $params['Engine'] = $engine }
    if (Test-Flag @('--allow-tool')) {
        Write-CliOutput '  [FAIL] --allow-tool is not supported by Frontier run; use the role tool contract, not additional grants.'
        $global:LASTEXITCODE = 1
        return
    }
    $feedback = Get-Flag @('--feedback')
    if ($feedback) { $params['FeedbackPath'] = $feedback }
    # Smoke and diagnostic runs must not record iterations into the developer's active quality loop.
    if (Test-Flag @('--no-loop-sync')) { $params['SkipLoopStateSync'] = $true }

    $result = Invoke-AgenticLoop @params

    if (Test-AgenticLoopResultSucceeded -Result $result) {
        $global:LASTEXITCODE = 0
    } elseif ($result -and ([string]$result.exitReason -ceq 'candidate_ready')) {
        $global:LASTEXITCODE = 3
    } elseif ($result -and ([string]$result.exitReason -ceq 'human_required')) {
        $global:LASTEXITCODE = 2
    } elseif ($result -and ([string]$result.exitReason -ceq 'cancelled')) {
        $global:LASTEXITCODE = 4
    } else {
        $global:LASTEXITCODE = 1
    }

    if ($Script:JsonOutput -and $result) {
        [Console]::Out.WriteLine(($result | ConvertTo-Json -Depth 25 -Compress))
    }
}
