# Main agentic loop: part of agentic-runner.ps1, dot-sourced in order by it.

<#
.SYNOPSIS
  Run a full LLM-powered agentic loop from the CLI.

.PARAMETER Agent
  Agent name (e.g., 'engineer', 'architect'). Used to load .agent.md.

.PARAMETER Prompt
  The user's task/prompt.

.PARAMETER MaxIterations
  Maximum LLM<->Tool cycles (default 30).

.PARAMETER IssueNumber
  Optional issue number for session tracking.

.PARAMETER Model
  Override model ID (e.g., 'openai/gpt-4.1'). Auto-detected from agent def.

.PARAMETER WorkspaceRoot
  Workspace root path (default: auto-detect from script location).

.PARAMETER Engine
  'native' or 'hydrafusion'. Empty uses the workspace executionEngine config (default native).
  HydraFusion delegates the task to Copilot CLI and fails closed when it cannot be verified.

.OUTPUTS
  PSCustomObject with: sessionId, iterations, toolCalls, finalText, exitReason
#>
function Invoke-AgenticLoop {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Agent,
        [string]$Prompt,
        [ValidateRange(1, 1000)][int]$MaxIterations = $Script:MAX_ITERATIONS,
        [int]$IssueNumber = 0,
        [string]$Model = '',
        [string]$WorkspaceRoot = '',
        [string]$ResumeSessionId = '',
        [string]$HumanClarificationResponse = '',
        [ValidateSet('', 'guided', 'autonomous')][string]$InteractionMode = '',
        [ValidateSet('', 'answer', 'approve', 'revise', 'cancel', 'continue')][string]$InputDecision = '',
        [string]$InputId = '',
        [int]$PlanVersion = 0,
        [string]$PlanDigest = '',
        [switch]$SkipLoopStateSync,
        [switch]$SuppressUserSummary,
        # Internal: a clarification responder that shares its parent's usage ledger and budget.
        [switch]$DelegatedRun,
        # Execution engine: 'native' (Frontier's model loop) or 'hydrafusion' (Copilot CLI
        # multi-model orchestration). Empty uses the workspace executionEngine setting.
        [string]$Engine = '',
        # Retained to reject old callers explicitly; additional grants are unsupported.
        [string[]]$AllowTools = @(),
        [string]$FeedbackPath = ''
    )

    $sessionLock = $null
    $stateLease = $null
    try {
    $startTime = Get-Date

    # Resolve workspace root
    if (-not $WorkspaceRoot) {
        $WorkspaceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path
    }

    $stateLease = Enter-FrontierStateLease $WorkspaceRoot
    $runtimeConfig = Get-RunnerConfig -WorkspaceRoot $WorkspaceRoot
    try {
        if (@($AllowTools | Where-Object { $_ }).Count) { throw 'Additional tool grants are unsupported by Frontier execution; use the role tool contract.' }
        $engineChoice = if (Get-Command Resolve-FrontierExecutionEngine -ErrorAction SilentlyContinue) {
            Resolve-FrontierExecutionEngine -Requested $Engine -Config $runtimeConfig
        } else {
            # A missing engine module must not break native runs, nor silently replace a requested
            # or configured HydraFusion run.
            $configured = [string](Get-RunnerConfigValue $runtimeConfig 'executionEngine' '')
            $wanted = if ($Engine) { $Engine } else { $configured }
            if ($wanted -and $wanted.Trim().ToLowerInvariant() -ne 'native') {
                throw "Execution engine '$wanted' is unavailable: .frontier/runtime/hydrafusion/engine.ps1 is missing. Reinstall or update Frontier."
            }
            [pscustomobject]@{ engine = 'native'; source = 'default' }
        }
    } catch {
        Write-RunnerConsole "`e[31m  [FAIL] $($_.Exception.Message)`e[0m"
        return @{ sessionId = ''; iterations = 0; toolCalls = 0; finalText = $_.Exception.Message; exitReason = 'error' }
    }
    # Delegated clarification responders share the parent's native ledger, so they stay native.
    if ($engineChoice.engine -eq 'hydrafusion' -and -not $DelegatedRun) {
        if ($InteractionMode -ne 'autonomous') {
            return @{ sessionId = ''; iterations = 0; toolCalls = 0; exitReason = 'error'
                finalText = 'HydraFusion requires explicit --interaction autonomous for a preauthorized bounded candidate. Guided plan transfer is not supported; no provider fallback was attempted.' }
        }
        return Invoke-RunnerHydraFusionTask -Agent $Agent -Prompt $Prompt -IssueNumber $IssueNumber -Model $Model `
            -WorkspaceRoot $WorkspaceRoot -ResumeSessionId $ResumeSessionId -Config $runtimeConfig `
            -EngineSource $engineChoice.source -AllowTools $AllowTools -SuppressUserSummary:$SuppressUserSummary `
            -MaxIterations $MaxIterations -FeedbackPath $FeedbackPath
    }
    if ($FeedbackPath) { throw '--feedback applies only to an isolated HydraFusion refinement.' }
    $Script:RunnerConfig = $runtimeConfig
    $Script:ApiMode = $null
    $Script:ActiveProvider = $null
    $Script:ProviderRegistry = @{}
    $researchFirstMode = Get-ResearchFirstMode -Config $runtimeConfig
    $sessionSummaryMaxChars = Get-SessionSummaryCharacterLimit -Config $runtimeConfig

    $isResume = -not [string]::IsNullOrWhiteSpace($ResumeSessionId)
    $resumedSession = $null
    $sessionAgent = ([regex]::Replace($Agent, '[^a-zA-Z0-9_-]', '-')).Trim('-')
    if (-not $sessionAgent) { throw 'A valid agent name is required.' }
    $sessionAgent = $sessionAgent.Substring(0, [Math]::Min(64, $sessionAgent.Length))
    $sessionId = if ($isResume) { $ResumeSessionId } else { "$sessionAgent-$(Get-Date -Format 'yyyyMMddHHmmss')-$([guid]::NewGuid().ToString('N').Substring(0,8))" }
    $sessionLock = Enter-RunnerSession $sessionId $WorkspaceRoot
    $mode = if ($DelegatedRun) { 'delegated' } elseif ($InteractionMode) { $InteractionMode.ToLowerInvariant() } else { 'guided' }
    $interaction = $null

    if ($isResume) {
        $resumedSession = Read-Session -sessionId $ResumeSessionId -root $WorkspaceRoot
        if (-not $resumedSession) {
            Write-RunnerConsole "`e[31m  [FAIL] Session '$ResumeSessionId' not found.`e[0m"
            return @{ sessionId = $ResumeSessionId; iterations = 0; toolCalls = 0; finalText = 'Session not found'; exitReason = 'error' }
        }
        if ([string]$resumedSession.meta.agentName -cne $Agent) { throw 'Resume cannot change the owning agent.' }
        if ($Model -and $Model -cne [string]$resumedSession.meta.modelId) { throw 'Resume cannot change the model; start a separately authorized task.' }
        if (-not $IssueNumber) { $IssueNumber = [int]$resumedSession.meta.issueNumber }
        $storedInteraction = Get-MessageFieldValue $resumedSession.meta 'interaction'
        if ($storedInteraction) {
            $interaction = ConvertFrom-RunnerInteraction $storedInteraction $sessionId $WorkspaceRoot $Agent
            if ($DelegatedRun -or ($InteractionMode -and $InteractionMode.ToLowerInvariant() -cne $interaction.mode)) { throw 'Resume cannot change the interaction mode.' }
            $mode = $interaction.mode
            $Prompt = $interaction.task
            if ($PSBoundParameters.ContainsKey('MaxIterations') -and $MaxIterations -gt $interaction.maxIterations) {
                throw 'Resume cannot increase the authorized per-run iteration limit.'
            }
            $MaxIterations = if ($PSBoundParameters.ContainsKey('MaxIterations')) { $MaxIterations } else { [int]$interaction.maxIterations }
            if ((Get-MessageFieldValue $resumedSession.meta 'skipLoopStateSync') -eq $true) { $SkipLoopStateSync = $true }
            Resume-RunnerInteraction $interaction $InputId $InputDecision $PlanVersion $PlanDigest $HumanClarificationResponse
            if ($interaction.phase -eq 'cancelled') {
                $cancelMeta = $resumedSession.meta | ConvertTo-Json -Depth 25 | ConvertFrom-Json -AsHashtable -Depth 25
                $cancelMeta.interaction = $interaction
                $cancelMeta.pendingHumanClarification = $null
                $cancelMeta.exitReason = 'cancelled'
                Save-Session $sessionId @($resumedSession.messages) $cancelMeta $WorkspaceRoot
                return @{ sessionId = $sessionId; iterations = 0; toolCalls = 0; finalText = 'Task cancelled; session history was preserved.'; exitReason = 'cancelled' }
            }
        }
    }
    if (-not $interaction) {
        if ($isResume -and [string]::IsNullOrWhiteSpace($Prompt)) {
            # Sessions saved before guided interaction keep their task only in the first user message.
            $firstUser = @($resumedSession.messages | Where-Object { (Get-MessageFieldValue $_ 'role') -eq 'user' } | Select-Object -First 1)
            if ($firstUser.Count) {
                $legacyTask = [string](Get-MessageFieldValue $firstUser[0] 'content')
                $Prompt = $legacyTask.Substring(0, [Math]::Min(12000, $legacyTask.Length))
            }
        }
        $interaction = New-RunnerInteraction $sessionId $WorkspaceRoot $Agent $Prompt $mode $MaxIterations (Get-RunnerTokenBudget $runtimeConfig)
    }

    # Detect API mode (Copilot vs GitHub Models)
    $readinessWatch = [System.Diagnostics.Stopwatch]::StartNew()
    $githubToken = Get-GitHubToken
    Initialize-ApiMode -ghToken $githubToken
    $readinessWatch.Stop()
    $token = Get-ProviderExecutionToken -ProviderId (Get-ActiveProviderId) -GitHubToken $githubToken
    if ((Get-ActiveProviderId) -eq 'claude-code' -and $mode -eq 'guided') {
        throw 'The Claude Code bridge is text-only and cannot call guided interaction tools. Use a supported native provider, or explicit autonomous mode for preauthorized text-only work.'
    }

    # Load agent definition
    $agentDef = Read-AgentDef -agentName $Agent -root $WorkspaceRoot
    if (-not $agentDef) {
        Write-RunnerConsole "`e[33m  [WARN] Agent '$Agent' not found. Using defaults.`e[0m"
        $agentDef = @{ name = $Agent; description = ''; model = ''; body = '' }
    }
    $rolePolicy = Get-InteractionPlanDigest ([ordered]@{
        tools = @(Get-MessageFieldValue $agentDef 'tools')
        canModify = @(Get-MessageFieldValue $agentDef 'canModify')
        canModifySpecified = Get-MessageFieldValue $agentDef 'canModifySpecified'
        cannotModify = @(Get-MessageFieldValue $agentDef 'cannotModify')
    })

    # Resolve model candidates (primary -> frontmatter fallbacks -> default)
    $preferredModel = if ($Model) {
        $Model
    } elseif ($isResume -and $resumedSession -and $resumedSession.meta.modelId) {
        [string]$resumedSession.meta.modelId
    } else {
        $agentDef.model
    }
    try {
        $modelCandidates = @(Get-ModelCandidateList -preferredModel $preferredModel -modelFallback $agentDef.modelFallback)
    } catch {
        Write-RunnerConsole "[FAIL] $($_.Exception.Message)"
        return @{ sessionId=''; iterations=0; toolCalls=0; finalText=$_.Exception.Message; exitReason='error' }
    }
    $modelId = $modelCandidates[0]
    $providerId = Get-ActiveProviderId
    Assert-RunnerInteractionBinding $interaction $modelId $rolePolicy
    $interaction.provider = $providerId
    $interaction.model = $modelId
    $interaction.rolePolicy = $rolePolicy
    Write-RunnerConsole "`e[36m  Agent: $($agentDef.name ?? $Agent) | Model: $modelId`e[0m"
    Write-RunnerProviderDiagnostic -Provider $Script:ActiveProvider -ModelCandidates $modelCandidates
    if (-not (Test-RunnerModelSupportedByProvider -ProviderId (Get-ActiveProviderId) -ModelId $modelId)) {
        Write-RunnerConsole "`e[31m  [FAIL] Model '$modelId' is not supported by provider '$((Get-ActiveProviderId))'.`e[0m"
        return @{ sessionId = ''; iterations = 0; toolCalls = 0; finalText = 'Unsupported model for provider'; exitReason = 'error' }
    }
    $reasoningPreview = Get-ReasoningRequestConfig -agentDef $agentDef -modelId $modelId
    if ($reasoningPreview.Count -gt 0) {
        $reasoningJson = $reasoningPreview | ConvertTo-Json -Depth 10 -Compress
        Write-RunnerConsole "`e[90m  Reasoning request options: $reasoningJson`e[0m"
    }

    # Build system prompt
    $systemPrompt = Build-SystemPrompt -agentDef $agentDef -agentName $Agent
    $promptPath = @(
        Get-AgentDefDirectorySet -root $WorkspaceRoot | ForEach-Object {
            Join-Path (Split-Path $_ -Parent) 'prompts' 'guided-interaction.prompt.md'
        }
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (-not $promptPath) { throw 'Guided interaction prompt is missing; update the Frontier runtime. Execution has not been authorized.' }
    $interactionPrompt = Get-Content -LiteralPath $promptPath -Raw -Encoding utf8
    $interactionPromptHash = (Get-FileHash -LiteralPath $promptPath -Algorithm SHA256).Hash.ToLowerInvariant()
    $interactionContract = @{ role = 'system'; contextKind = 'interaction_contract'; content = $interactionPrompt }
    if ($researchFirstMode -ne 'off') {
        $systemPrompt += "`n`n[Research-First Mode] Start by using read-only workspace tools to inspect the relevant files and gather context before making edits."
    }

    # Auto-inject relevant curated learnings (learning loop). Best-effort only:
    # any failure here must never block the agentic loop.
    try {
        $relevantLearnings = @(Get-RunnerRelevantLearnings -WorkspaceRoot $WorkspaceRoot -Query $Prompt -Limit 5)
        if ($relevantLearnings.Count -gt 0) {
            $learningLines = foreach ($rl in $relevantLearnings) {
                $prefix = if ($rl.category) { "[$($rl.category)] " } else { '' }
                "- $prefix$($rl.text)"
            }
            $systemPrompt += "`n`n## Relevant Prior Learnings`n" +
                "These curated learnings from past sessions may apply to this task. Treat them as guidance, not absolute rules:`n" +
                ($learningLines -join "`n")
            Write-RunnerConsole "`e[90m  Injected $($relevantLearnings.Count) relevant prior learning(s) into the system prompt.`e[0m"
        }
    } catch {
        Write-RunnerConsole "`e[90m  [WARN] Curated-learning injection skipped: $($_.Exception.Message)`e[0m"
    }

    # Plugin engine: apply the packed logic of the enabled plugin that matches this request.
    # Best-effort like learnings; a plugin failure falls back to core behavior.
    try {
        $pluginContract = Get-RunnerPluginContract -WorkspaceRoot $WorkspaceRoot -Prompt $Prompt -Delegated:([bool]$DelegatedRun)
        if ($pluginContract) {
            $systemPrompt += "`n`n" + $pluginContract.contract
            $pluginLabel = if (@($pluginContract.selected).Count -gt 0) { @($pluginContract.selected) -join ', ' } else { $pluginContract.status }
            Write-RunnerConsole "`e[36m  Plugin engine: $pluginLabel ($($pluginContract.status))`e[0m"
        }
    } catch {
        Write-RunnerConsole "`e[90m  [WARN] Plugin activation skipped: $($_.Exception.Message)`e[0m"
    }

    # Parse can_clarify targets from frontmatter collaborators first, then fall back to body hints.
    $canClarify = @(Resolve-ClarificationTargetList -agentDef $agentDef)

    $tools = @(Get-AgentProviderToolSchema -AgentName $Agent -Tools (Get-ToolSchemaList) -AgentDef $agentDef)
    if ($DelegatedRun) {
        $tools = @($tools | Where-Object { $_.function.name -in @('repository_context', 'file_read', 'grep_search', 'list_dir') })
    } else { $tools += @(Get-InteractionToolSchemas) }
    $loopDetector = Get-LoopDetector
    Push-ExecutionSummaryScope
    if ($researchFirstMode -ne 'off') {
        Add-ExecutionSummaryEvent -Type 'RESEARCH MODE' -Message "Research-first mode '$researchFirstMode' is active." -ReplaceExisting
    }
    Add-ExecutionSummaryEvent -Type 'SESSION SUMMARY' -Message 'Bounded session summary tracking is active.' -ReplaceExisting

    # Parse boundary rules from agent definition (canModify / cannotModify)
    $boundaryRules = Read-BoundaryRuleSet -AgentDef $agentDef
    if ($boundaryRules.canModify.Count -gt 0 -or $boundaryRules.cannotModify.Count -gt 0) {
        Write-RunnerConsole "`e[90m  Boundaries: canModify=[$($boundaryRules.canModify -join ', ')] cannotModify=[$($boundaryRules.cannotModify -join ', ')]`e[0m"
    }

    # Conversation messages
    $messages = @()
    $pendingHumanClarification = $null
    $researchExplorationCount = 0
    if ($isResume) {
        $messages = @($resumedSession.messages | Where-Object {
            (Get-MessageFieldValue $_ 'contextKind') -notin @('repository', 'interaction', 'interaction_contract')
        })
        $messages = @(Repair-InterruptedToolResults $messages)
        $pendingHumanClarification = Get-MessageFieldValue $resumedSession.meta 'pendingHumanClarification'
        if ($null -ne $resumedSession.meta.researchExplorationCount) {
            $researchExplorationCount = [int]$resumedSession.meta.researchExplorationCount
        }
        if (-not $pendingHumanClarification -and -not $storedInteraction) {
            Write-RunnerConsole "`e[31m  [FAIL] Session '$ResumeSessionId' has no pending human clarification.`e[0m"
            return @{ sessionId = $sessionId; iterations = 0; toolCalls = 0; finalText = 'No pending clarification'; exitReason = 'error' }
        }
        if (-not $HumanClarificationResponse -and -not $storedInteraction) {
            Write-RunnerConsole "`e[31m  [FAIL] Human clarification response required to resume session '$ResumeSessionId'.`e[0m"
            return @{ sessionId = $sessionId; iterations = 0; toolCalls = 0; finalText = 'Clarification response required'; exitReason = 'error' }
        }

        $resumeSummary = if ($pendingHumanClarification) { Build-ClarificationSummary `
            -FromAgent ([string]$pendingHumanClarification.fromAgent) `
            -TargetAgent ([string]$pendingHumanClarification.targetAgent) `
            -Topic ([string]$pendingHumanClarification.topic) `
            -Exchanges @($pendingHumanClarification.exchanges) `
            -FinalAnswer $HumanClarificationResponse `
            -Resolved $true `
            -EscalatedToHuman $true
        } else { "Decision: $InputDecision`nPlan version: $PlanVersion`nUser feedback: $HumanClarificationResponse" }

        $repositoryContext = New-RunnerRepositoryContextMessage -WorkspaceRoot $WorkspaceRoot -Query "$Prompt $HumanClarificationResponse" -AgentName $Agent
        if ($repositoryContext) { $messages += $repositoryContext }
        $messages += @{ role = 'user'; content = "[Clarification from human]`n$resumeSummary" }
    Write-RunnerConsole "`e[35m  [HUMAN RESPONSE] Resuming session $sessionId with provided guidance.`e[0m"
        Add-ExecutionSummaryEvent -Type 'HUMAN RESPONSE' -Message 'Resumed the session with human guidance.' -ReplaceExisting
        $pendingHumanClarification = $null
    } else {
        $messages = @(
            @{ role = 'system'; content = $systemPrompt }
        )
        $repositoryContext = New-RunnerRepositoryContextMessage -WorkspaceRoot $WorkspaceRoot -Query $Prompt -AgentName $Agent
        if ($repositoryContext) { $messages += $repositoryContext }
        $messages += @{ role = 'user'; content = $Prompt }
    }
    $messages = @($interactionContract) + $messages
    $repositoryEpoch = [guid]::NewGuid().ToString('N')
    $repositoryRetrievals = [Collections.Generic.List[object]]::new()

    $iterations = 0
    $totalToolCalls = 0
    $finalText = ''
    $exitReason = 'text_response'
    $stageTimings = [ordered]@{
        compactionMs = 0
        modelMs = 0
        selfReviewMs = 0
        providerReadinessMs = $readinessWatch.Elapsed.TotalMilliseconds
        toolMs = 0
        retrievalMs = 0
    }

    # Self-review state (tracks review iterations across the main loop)
    $selfReviewIteration = 0
    $coveredMutation = $false
    # Last self-review outcome, recorded onto loop state as evidence only. It does
    # NOT satisfy the structured-review gate: that still requires an independent
    # reviewer verdict recorded through 'frontier loop iterate --verdict'.
    $lastSelfReview = $null
    $convertSelfReviewBoolean = {
        param($Value, [bool]$Default)

        if ($null -eq $Value) { return $Default }
        if ($Value -is [bool]) { return [bool]$Value }

        switch (([string]$Value).Trim().ToLowerInvariant()) {
            'true' { return $true }
            '1' { return $true }
            'on' { return $true }
            'enabled' { return $true }
            'yes' { return $true }
            'false' { return $false }
            '0' { return $false }
            'off' { return $false }
            'disabled' { return $false }
            'no' { return $false }
            default { return $Default }
        }
    }
    $selfReviewRecord = Get-RunnerNestedConfigValue $runtimeConfig 'harness' 'selfReview'
    $selfReviewMaxRaw = if ($null -ne $selfReviewRecord) {
        Get-RunnerConfigValue $selfReviewRecord 'maxIterations' $Script:SELF_REVIEW_MAX_ITERATIONS
    } else {
        Get-RunnerConfigValue $runtimeConfig 'selfReviewMaxIterations' $Script:SELF_REVIEW_MAX_ITERATIONS
    }
    $selfReviewMinRaw = if ($null -ne $selfReviewRecord) {
        Get-RunnerConfigValue $selfReviewRecord 'minIterations' $null
    } else {
        Get-RunnerConfigValue $runtimeConfig 'selfReviewMinIterations' $null
    }
    $selfReviewStallRaw = if ($null -ne $selfReviewRecord) {
        Get-RunnerConfigValue $selfReviewRecord 'stallThreshold' 3
    } else {
        Get-RunnerConfigValue $runtimeConfig 'selfReviewStallThreshold' 3
    }
    $selfReviewMaxParsed = 0
    if (-not [int]::TryParse([string]$selfReviewMaxRaw, [ref]$selfReviewMaxParsed)) {
        $selfReviewMaxParsed = $Script:SELF_REVIEW_MAX_ITERATIONS
    }
    $selfReviewMaxParsed = [Math]::Min([Math]::Max($selfReviewMaxParsed, $Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS), 50)
    $selfReviewMinParsed = 0
    $selfReviewMinValue = $null
    if ($null -ne $selfReviewMinRaw -and [int]::TryParse([string]$selfReviewMinRaw, [ref]$selfReviewMinParsed) -and $selfReviewMinParsed -gt 0) {
        $selfReviewMinValue = [Math]::Min([Math]::Max($selfReviewMinParsed, $Script:DEFAULT_SELF_REVIEW_MIN_ITERATIONS), $selfReviewMaxParsed)
    }
    $selfReviewStallParsed = 0
    if (-not [int]::TryParse([string]$selfReviewStallRaw, [ref]$selfReviewStallParsed)) {
        $selfReviewStallParsed = 3
    }
    $selfReviewStallParsed = [Math]::Min([Math]::Max($selfReviewStallParsed, 1), $selfReviewMaxParsed)
    $selfReviewConfig = [PSCustomObject]@{
        minIterations = $selfReviewMinValue
        maxIterations = $selfReviewMaxParsed
        stallThreshold = $selfReviewStallParsed
        enableCategoryVerdicts = if ($null -ne $selfReviewRecord) { & $convertSelfReviewBoolean (Get-RunnerConfigValue $selfReviewRecord 'enableCategoryVerdicts' $true) $true } else { & $convertSelfReviewBoolean (Get-RunnerConfigValue $runtimeConfig 'enableCategoryVerdicts' $true) $true }
        enableCalibrationExamples = if ($null -ne $selfReviewRecord) { & $convertSelfReviewBoolean (Get-RunnerConfigValue $selfReviewRecord 'enableCalibrationExamples' $true) $true } else { & $convertSelfReviewBoolean (Get-RunnerConfigValue $runtimeConfig 'enableCalibrationExamples' $true) $true }
        enableStallDetection = if ($null -ne $selfReviewRecord) { & $convertSelfReviewBoolean (Get-RunnerConfigValue $selfReviewRecord 'enableStallDetection' $true) $true } else { & $convertSelfReviewBoolean (Get-RunnerConfigValue $runtimeConfig 'enableStallDetection' $true) $true }
    }
    $selfReviewMax = $selfReviewConfig.maxIterations
    $activeLoopState = Read-LoopState -WorkspaceRoot $WorkspaceRoot
    $selfReviewMin = Get-RunnerSelfReviewMinIteration -AgentName $Agent -Prompt $Prompt -LoopState $activeLoopState -MaxReviewerIterations $selfReviewMax -ConfiguredMinimum $selfReviewConfig.minIterations
    if ($selfReviewMax -lt $selfReviewMin) {
        $selfReviewMax = $selfReviewMin
    }
    $selfReviewHistory = @()
    $finalSelfReviewSummary = ''

    $initialSessionSummary = if ($isResume -and $resumedSession -and $resumedSession.meta.sessionSummary) {
        Get-BoundedPreview -Text ([string]$resumedSession.meta.sessionSummary) -MaxChars $sessionSummaryMaxChars
    } else {
        Build-BoundedSessionSummary -Messages $messages -MaxChars $sessionSummaryMaxChars
    }

    $initialMeta = @{
        sessionId = $sessionId
        agentName = $Agent
        issueNumber = $IssueNumber
        modelId = $modelId
        iterations = 0
        toolCalls = 0
        exitReason = 'active'
        durationMs = 0
        createdAt = $startTime.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        pendingHumanClarification = $pendingHumanClarification
        interaction = $interaction
        interactionPromptHash = $interactionPromptHash
        skipLoopStateSync = [bool]$SkipLoopStateSync
        resumedFromSession = $isResume
        researchFirstMode = $researchFirstMode
        researchExplorationCount = $researchExplorationCount
        sessionSummary = $initialSessionSummary
        sessionSummaryMaxChars = $sessionSummaryMaxChars
        sessionSummaryUpdatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        stageTimings = $stageTimings
    }
    Save-Session -sessionId $sessionId -messages $messages -meta $initialMeta -root $WorkspaceRoot

    Write-RunnerConsole "`e[90m  -----------------------------------------------`e[0m"

    # A delegated run inherits its parent's ledger and budget. Any other run starts a fresh
    # ledger, even if an earlier run in this process threw before closing its own.
    if (-not $DelegatedRun) { $Script:CurrentUsageLedger = $null; $Script:UsageJournalFailed = $false }
    $usageLedger = Start-UsageLedger -TokenBudget $(if (-not $DelegatedRun) { $interaction.tokenBudget }) -JournalPath $(if (-not $DelegatedRun) { Get-RunnerSessionPath $sessionId $WorkspaceRoot '.usage.jsonl' })
    $tokenBudgetWarned = $false

    # --- Main loop ---
    while ($iterations -lt $MaxIterations) {
        $budgetStop = Invoke-TokenBudgetCheck
        if ($budgetStop) { $finalText = $budgetStop; $exitReason = 'token_budget'; break }
        if ((Get-TokenBudgetStatus).unreported -gt 0 -and -not $tokenBudgetWarned) {
            $tokenBudgetWarned = $true
            Add-ExecutionSummaryEvent -Type 'TOKEN BUDGET' -Message 'The provider did not report usage for every call; the token budget counts reported usage only.' -ReplaceExisting
        }
        $iterations++
        Write-RunnerConsole "`e[90m  Iteration $iterations/$MaxIterations...`e[0m"

        $messages = @($messages | Where-Object { (Get-MessageFieldValue $_ 'contextKind') -ne 'interaction' })
        $stableInstructions = @($messages | Where-Object { $_.role -eq 'system' })
        $conversation = @($messages | Where-Object { $_.role -ne 'system' })
        $messages = $stableInstructions + @((Get-InteractionSnapshot $interaction)) + $conversation
        # Context compaction: compact before each LLM call based on token budget
        $compactionWatch = [System.Diagnostics.Stopwatch]::StartNew()
        $messages = @(Invoke-ContextCompaction -Messages $messages -Token $token -ModelId $modelId -KeepRecent 40 -MinRecent 10 -ThresholdPercent $Script:COMPACTION_THRESHOLD_PERCENT)
        $compactionWatch.Stop()
        $stageTimings.compactionMs += $compactionWatch.Elapsed.TotalMilliseconds

        # A compaction summary call can spend the rest of the budget.
        $budgetStop = Invoke-TokenBudgetCheck
        if ($budgetStop) { $finalText = $budgetStop; $exitReason = 'token_budget'; break }

        # Call LLM
        $modelWatch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Assert-RunnerInteractionBinding $interaction $modelId $rolePolicy
            $requestOptions = Get-ReasoningRequestConfig -agentDef $agentDef -modelId $modelId
            $availableTools = if (Test-InteractionAuthorized $interaction) {
                $tools
            } else {
                @($tools | Where-Object { -not (Get-InteractionToolBlock $interaction ([string]$_.function.name)) })
            }
            $response = Invoke-LlmChat -token $token -modelId $modelId -messages $messages -tools $availableTools -RequestOptions $requestOptions
            Assert-RunnerInteractionBinding $interaction $modelId $rolePolicy
            $modelWatch.Stop()
            $stageTimings.modelMs += $modelWatch.Elapsed.TotalMilliseconds
            Register-LlmUsage -Response $response -ModelId $modelId -Purpose 'agent' -DurationMs $modelWatch.Elapsed.TotalMilliseconds
        } catch {
            $modelWatch.Stop()
            $stageTimings.modelMs += $modelWatch.Elapsed.TotalMilliseconds
            $errorText = "$_"
            $currentModelIndex = [array]::IndexOf($modelCandidates, $modelId)
            $hasNextModel = $currentModelIndex -ge 0 -and $currentModelIndex -lt ($modelCandidates.Count - 1)

            if ($interaction.plan -and $hasNextModel -and (Test-IsModelAvailabilityError -errorText $errorText)) {
                $errorText = "The recorded plan's model is unavailable. Its authorization cannot be transferred to another model; cancel and start a newly scoped task. $errorText"
            } elseif ($hasNextModel -and (Test-IsModelAvailabilityError -errorText $errorText)) {
                $nextModelId = $modelCandidates[$currentModelIndex + 1]
                Write-RunnerConsole "`e[33m  [MODEL FALLBACK] $modelId unavailable. Retrying with $nextModelId`e[0m"
                Add-ExecutionSummaryEvent -Type 'MODEL FALLBACK' -Message "$modelId unavailable. Retried with $nextModelId." -ReplaceExisting
                $modelId = $nextModelId
                $interaction.model = $nextModelId
                $initialMeta.modelId = $nextModelId
                continue
            }

            $finalText = "LLM error: $errorText"
            $exitReason = 'error'
            Write-RunnerConsole "`e[31m  [FAIL] $finalText`e[0m"
            Add-ExecutionSummaryEvent -Type 'FAIL' -Message $finalText -ReplaceExisting
            break
        }

        $choice = $response.choices[0]
        $msg = $choice.message
        $hasToolCalls = ($null -ne $msg.PSObject.Properties['tool_calls']) -and ($null -ne $msg.tool_calls) -and ($msg.tool_calls.Count -gt 0)
        $hasContent = ($null -ne $msg.PSObject.Properties['content']) -and ($null -ne $msg.content) -and ($msg.content.Length -gt 0)

        # No content and no tool calls -> empty response
        if (-not $hasContent -and -not $hasToolCalls) {
            $exitReason = 'empty_response'
            break
        }

        # Text-only response -> self-review -> clarification -> done
        if (-not $hasToolCalls) {
            $finalText = if ($hasContent) { $msg.content } else { '' }

            # Add to conversation
            $assistantMessage = @{ role = 'assistant'; content = $finalText }
            $replay = Get-MessageFieldValue $msg 'response_items'
            if ($replay) {
                $assistantMessage.response_items = @($replay)
                $assistantMessage.response_items_transport = Get-MessageReplayTransport $msg
            }
            $messages += $assistantMessage

            # A spent budget returns the unreviewed response instead of making review or
            # clarification calls; exitReason token_budget marks it as not self-reviewed.
            $reviewBudgetStop = Invoke-TokenBudgetCheck 'before review or clarification'
            if ($reviewBudgetStop) {
                $finalText = "$reviewBudgetStop`nThe draft has not satisfied execution and review gates; no completion was accepted."
                $exitReason = 'token_budget'
                break
            }

            # --- Step 1: Check for clarification request ---
            $clarifyReq = if (-not $DelegatedRun) { Find-ClarificationRequest -text $finalText -canClarify $canClarify }
            if ($clarifyReq) {
                Write-RunnerConsole "`e[33m  [CLARIFY] Asking $($clarifyReq.targetAgent) about: $($clarifyReq.topic)`e[0m"
                Add-ExecutionSummaryEvent -Type 'CLARIFY' -Message "Asked $($clarifyReq.targetAgent) about $($clarifyReq.topic)."

                # Use the new iterative clarification loop
                $clarifyResult = Invoke-ClarificationLoop `
                    -FromAgent $Agent `
                    -TargetAgent $clarifyReq.targetAgent `
                    -Topic $clarifyReq.topic `
                    -Question $clarifyReq.question `
                    -ModelId $modelId `
                    -WorkspaceRoot $WorkspaceRoot `
                    -IssueNumber $IssueNumber `
                    -NonInteractiveHumanEscalation:((Get-FrontierEnvironmentValue 'NONINTERACTIVE_HUMAN') -eq '1')

                if (Get-MessageFieldValue $clarifyResult 'budgetExhausted') {
                    [void](Invoke-TokenBudgetCheck 'during clarification')
                    $exitReason = 'token_budget'
                    break
                }

                # Only the escalation result carries awaitingHuman; strict mode rejects a missing key.
                if (Get-MessageFieldValue $clarifyResult 'awaitingHuman') {
                    $pendingHumanClarification = $clarifyResult.pendingClarification
                    Set-InteractionQuestion $interaction @{
                        question = Get-InteractionQuestionPreview ([string]$clarifyResult.humanPrompt)
                        impact = 'contract'; choices = @()
                    }
                    $finalText = $clarifyResult.humanPrompt
                    $exitReason = 'human_required'
                    Add-ExecutionSummaryEvent -Type 'HUMAN REQUIRED' -Message "Waiting for human guidance before session $sessionId can continue." -ReplaceExisting
                    break
                }

                $answer = if ($clarifyResult.answer) { $clarifyResult.answer } else { '(No resolution)' }
                $clarifySummary = if ($clarifyResult.summary) { $clarifyResult.summary } else { $answer }
                $source = if ($clarifyResult.escalatedToHuman) { 'human' } else { $clarifyReq.targetAgent }

                # Feed answer back and continue
                $messages += @{ role = 'user'; content = "[Clarification from $source]`n$clarifySummary" }
                $finalText = ''
                continue
            }

            if (-not (Test-InteractionComplete $interaction)) {
                $messages += @{ role = 'system'; content = 'Guided execution is incomplete: submit the plan for approval or report the remaining authorized milestones before final delivery.' }
                $finalText = ''
                continue
            }

            # --- Step 2: Self-review gate ---
            if ($coveredMutation -and $selfReviewIteration -lt $selfReviewMax) {
                $selfReviewIteration++
                Write-RunnerConsole "`e[36m  [SELF-REVIEW] Iteration $selfReviewIteration/$selfReviewMax...`e[0m"

                $reviewWatch = [System.Diagnostics.Stopwatch]::StartNew()
                $reviewResult = Invoke-SelfReviewLoop `
                    -AgentName $Agent `
                    -WorkOutput $finalText `
                    -Token $token `
                    -ModelId $modelId `
                    -WorkspaceRoot $WorkspaceRoot `
                    -EnableCategoryVerdicts $selfReviewConfig.enableCategoryVerdicts `
                    -EnableCalibrationExamples $selfReviewConfig.enableCalibrationExamples
                $reviewWatch.Stop()
                $stageTimings.selfReviewMs += $reviewWatch.Elapsed.TotalMilliseconds

                # A reviewer stopped by the budget returned no verdict; keep the work unreviewed.
                if (Get-MessageFieldValue $reviewResult 'budgetStopped') {
                    [void](Invoke-TokenBudgetCheck 'during self-review')
                    $exitReason = 'token_budget'
                    break
                }

                $reviewFindings = if ($reviewResult.findings) { @($reviewResult.findings) } else { @() }
                $reviewActionable = @($reviewFindings | Where-Object { $_.impact -ne 'low' })
                $historyEntry = [PSCustomObject]@{
                    iteration = $selfReviewIteration
                    approved = [bool]$reviewResult.approved
                    findings = @($reviewFindings).Count
                    actionable = @($reviewActionable).Count
                    minimumNotYetMet = $false
                }
                $selfReviewHistory += $historyEntry
                $lastSelfReview = [PSCustomObject]@{
                    approved = [bool]$reviewResult.approved
                    # Severities are bucketed rather than matched literally: a model
                    # emitting 'critical' or 'blocker' must not record as zero HIGH.
                    high     = @($reviewFindings | Where-Object { [string]$_.impact -in @('high', 'critical', 'blocker') }).Count
                    medium   = @($reviewFindings | Where-Object { [string]$_.impact -in @('medium', 'moderate') }).Count
                    low      = @($reviewFindings | Where-Object { [string]$_.impact -in @('low', 'minor', 'nit', 'info') }).Count
                }

                if (-not $reviewResult.approved) {
                    # --- Stall detection: pivot-vs-refine decision ---
                    $stallThreshold = $selfReviewConfig.stallThreshold
                    $recentFailures = @($selfReviewHistory | Select-Object -Last $stallThreshold)
                    $isStalled = $selfReviewConfig.enableStallDetection -and ($recentFailures.Count -ge $stallThreshold) -and ($recentFailures | Where-Object { $_.approved } | Measure-Object).Count -eq 0
                    $stallGuidance = ''

                    if ($isStalled) {
                        $repeatedFindings = @($reviewFindings | Where-Object { $_.impact -ne 'low' } | ForEach-Object { $_.category })

                        Write-RunnerConsole "`e[33m  [STALL DETECTED] $stallThreshold consecutive failures. Injecting pivot-vs-refine guidance.`e[0m"
                        Add-ExecutionSummaryEvent -Type 'STALL' -Message "Stall detected after $stallThreshold consecutive self-review failures. Pivot-vs-refine guidance injected."

                        $stallGuidance = @"

## STALL DETECTED -- Pivot-vs-Refine Decision Required

You have failed self-review $stallThreshold times in a row. Before attempting
another fix, STOP and evaluate your approach:

### Option A: REFINE (keep current approach)
Choose this if: the failures are narrowing (fewer findings each time), the
approach is fundamentally sound, and only edge cases remain.

### Option B: PIVOT (change approach)
Choose this if: the same categories keep failing, fixes introduce new problems,
or the approach has a structural flaw.

### Decision Checklist
1. Are the failing categories the same as last iteration? -> Likely need PIVOT
2. Is the finding count decreasing? -> Likely can REFINE
3. Did your last fix introduce a new finding? -> Likely need PIVOT
4. Do you understand the root cause? -> If no, PIVOT

Repeatedly failing categories: $($repeatedFindings -join ', ')
State your PIVOT or REFINE decision and rationale before making changes.
"@
                    }

                    # Inject feedback and continue the main loop
                    $messages += @{
                        role = 'user'
                        content = "[Self-Review FAILED - Iteration $selfReviewIteration/$selfReviewMax]`n$($reviewResult.feedback)$stallGuidance`n`nPlease address the findings above and try again."
                    }
                    $finalText = ''
                    continue
                }

                Write-RunnerConsole "`e[32m  [SELF-REVIEW] Approved on iteration $selfReviewIteration`e[0m"
                if ($selfReviewIteration -lt $selfReviewMin) {
                    $historyEntry.minimumNotYetMet = $true
                    $messages += @{
                        role = 'user'
                        content = "[Self-Review MINIMUM NOT YET MET - Iteration $selfReviewIteration/$selfReviewMin]`nThe work passed review, but every role must complete at least $selfReviewMin self-review passes before finishing. Re-check the work, confirm there are no regressions, and only finish after the minimum review count is met."
                    }
                    $finalText = ''
                    continue
                }

                $selfReviewSummary = Format-SelfReviewSummary -ReviewHistory $selfReviewHistory -RequiredIterations $selfReviewMin
                if ($selfReviewSummary -and -not $SuppressUserSummary) {
                    $finalSelfReviewSummary = $selfReviewSummary
                }
            }

            if ($selfReviewIteration -ge $selfReviewMax -and $lastSelfReview -and -not [bool]$lastSelfReview.approved) {
                # The final candidate response after self-review exhaustion has
                # not been approved. Falling through to text_response would mark
                # rejected work complete and durable state as pass.
                $finalText = "Self-review exhausted $selfReviewMax attempts without approval. Resolve the remaining findings before completion."
                $exitReason = 'self_review_failed'
                Add-ExecutionSummaryEvent -Type 'SELF-REVIEW FAILED' -Message $finalText -ReplaceExisting
                break
            }

            $exitReason = 'text_response'
            break
        }

        # Record assistant message with tool calls
        $assistantMsg = @{ role = 'assistant' }
        $assistantMsg['content'] = if ($hasContent) { $msg.content } else { '' }
        $assistantMsg['tool_calls'] = @($msg.tool_calls)
        $replay = Get-MessageFieldValue $msg 'response_items'
        if ($replay) {
            $assistantMsg.response_items = @($replay)
            $assistantMsg.response_items_transport = Get-MessageReplayTransport $msg
        }
        $messages += $assistantMsg

        # Execute each tool call
        $progressEvents = [System.Collections.Generic.List[string]]::new()
        $mutationCheckpointSaved = $false
        foreach ($tc in $msg.tool_calls) {
            $toolName = $tc.function.name
            $toolArgs = @{}
            $argumentError = ''
            try {
                $toolArgs = $tc.function.arguments | ConvertFrom-Json -AsHashtable -ErrorAction Stop
                if ($toolArgs -isnot [System.Collections.IDictionary]) { throw 'Tool arguments must be an object.' }
            } catch { $argumentError = "Invalid tool arguments: $($_.Exception.Message)"; $toolArgs = @{} }

            Write-RunnerConsole "`e[34m  Tool: $toolName($($toolArgs.Keys -join ', '))...`e[0m"

            if ($interaction.pending) {
                $messages += @{ role = 'tool'; tool_call_id = $tc.id; content = 'Declined: the run is awaiting user input; this batch-tail call was not executed.' }
                continue
            }
            $interactionBlock = try {
                Assert-RunnerInteractionBinding $interaction $modelId $rolePolicy
                Get-InteractionToolBlock $interaction $toolName
            } catch { $_.Exception.Message }
            if ($argumentError -or $interactionBlock -or $toolName -in @('request_user_input', 'propose_plan', 'report_progress')) {
                try {
                    if ($argumentError) { throw $argumentError }
                    if ($interactionBlock) { throw $interactionBlock }
                    $progressText = $null
                    switch ($toolName) {
                        'request_user_input' { Set-InteractionQuestion $interaction $toolArgs }
                        'propose_plan' { Set-InteractionPlan $interaction $toolArgs }
                        'report_progress' { $progressText = Set-InteractionProgress $interaction $toolArgs }
                    }
                    if ($progressText) { $progressEvents.Add($progressText) }
                    $mutationCheckpointSaved = $false
                    $result = @{ error = $false; text = (@{
                        status = $interaction.phase; planVersion = $interaction.planVersion
                        digest = $interaction.digest; stepIds = @($interaction.progress | ForEach-Object { $_.stepId })
                    } | ConvertTo-Json -Compress) }
                } catch {
                    $result = @{ error = $true; text = "[INTERACTION BLOCKED] $($_.Exception.Message)" }
                    Write-RunnerConsole $result.text
                }
                $messages += @{ role = 'tool'; tool_call_id = $tc.id; content = $result.text }
                $totalToolCalls++
                continue
            }

            # --- Boundary enforcement: block unauthorized file modifications ---
            $boundaryBlocked = $false
            $researchBlocked = $false
            $researchCheck = Test-ResearchFirstToolUse -Mode $researchFirstMode -ExplorationCount $researchExplorationCount -ToolName $toolName
            if ($researchCheck.blocked) {
                $researchBlocked = $true
                $result = @{ error = $true; text = "[RESEARCH FIRST] $($researchCheck.reason)" }
                Write-RunnerConsole "`e[33m  [RESEARCH FIRST] $($researchCheck.reason)`e[0m"
                Add-ExecutionSummaryEvent -Type 'RESEARCH FIRST' -Message $researchCheck.reason -ReplaceExisting
            }
            if ($toolName -in @('file_write', 'file_edit') -and $toolArgs.ContainsKey('filePath')) {
                $allowed = Test-BoundaryAllowed -FilePath $toolArgs.filePath -Rules $boundaryRules -WorkspaceRoot $WorkspaceRoot
                if (-not $allowed) {
                    $boundaryBlocked = $true
                    $result = @{ error = $true; text = "[BOUNDARY BLOCKED] Agent '$Agent' is not allowed to modify '$($toolArgs.filePath)'. Check canModify/cannotModify rules." }
                    Write-RunnerConsole "`e[31m  [BOUNDARY BLOCKED] $toolName -> $($toolArgs.filePath)`e[0m"
                    Add-ExecutionSummaryEvent -Type 'BOUNDARY BLOCKED' -Message "$toolName was blocked for $($toolArgs.filePath)."
                }
            }

            if (-not $boundaryBlocked -and -not $researchBlocked) {
                if ($toolName -in @('file_write', 'file_edit') -and -not $mutationCheckpointSaved) {
                    $initialMeta.interaction = $interaction
                    Save-Session $sessionId $messages $initialMeta $WorkspaceRoot
                    $mutationCheckpointSaved = $true
                }
                $receipts = @()
                if ($toolName -eq 'repository_context') {
                    $receipts = @(Get-RetainedRepositoryItems $messages $repositoryEpoch $iterations)
                }
                $toolWatch = [System.Diagnostics.Stopwatch]::StartNew()
                $result = Invoke-Tool -name $toolName -params $toolArgs -workspaceRoot $WorkspaceRoot -agentName $Agent `
                    -agentDef $agentDef -RepositoryReceipts $receipts -ContextModel $modelId
                $toolWatch.Stop()
                $stageTimings.toolMs += $toolWatch.Elapsed.TotalMilliseconds
                if ($toolName -in @('file_read', 'grep_search', 'list_dir', 'repository_context')) { $stageTimings.retrievalMs += $toolWatch.Elapsed.TotalMilliseconds }
                if (-not $result.error -and $toolName -in @('file_write', 'file_edit') -and
                    (Test-RunnerLoopCoveredPath ([IO.Path]::GetRelativePath($WorkspaceRoot, (Test-SandboxPath -Path ([string]$toolArgs.filePath) -WorkspaceRoot $WorkspaceRoot).actualPath)) $WorkspaceRoot)) { $coveredMutation = $true }
                if (-not $result.error -and $researchCheck.explorationDelta -gt 0) {
                    $researchExplorationCount += $researchCheck.explorationDelta
                    Add-ExecutionSummaryEvent -Type 'RESEARCH' -Message "Completed $researchExplorationCount read-only exploration step(s)." -ReplaceExisting
                }
            }
            $totalToolCalls++

            if ($result.error) {
                Write-RunnerConsole "`e[31m  [TOOL ERROR] $toolName`: $($result.text.Substring(0, [Math]::Min(100, $result.text.Length)))`e[0m"
                Add-ExecutionSummaryEvent -Type 'TOOL ERROR' -Message "$toolName failed: $($result.text.Substring(0, [Math]::Min(160, $result.text.Length)))"
            }

            # Record for loop detection
            $paramsJson = $toolArgs | ConvertTo-Json -Depth 5 -Compress
            Add-LoopRecord -detector $loopDetector -toolName $toolName -paramsJson $paramsJson -resultSnippet $result.text.Substring(0, [Math]::Min(200, $result.text.Length))

            # Add tool result to conversation
            $toolMessage = @{
                role = 'tool'
                tool_call_id = $tc.id
                content = $result.text
            }
            if ($toolName -eq 'repository_context' -and -not $result.error -and $result.ContainsKey('repositoryItems')) {
                $toolMessage.repositoryEpoch = $repositoryEpoch
                $toolMessage.repositoryIteration = $iterations
                $toolMessage.repositoryItems = @($result.repositoryItems)
                if ($result.repositoryBudget) { $repositoryRetrievals.Add($result.repositoryBudget) }
            }
            $messages += $toolMessage
        }

        $initialMeta.interaction = $interaction
        $initialMeta.iterations = $iterations
        $initialMeta.toolCalls = $totalToolCalls
        Save-Session $sessionId $messages $initialMeta $WorkspaceRoot
        foreach ($progressEvent in $progressEvents) { Write-RunnerConsole $progressEvent }
        if ($interaction.pending) {
            $exitReason = 'human_required'
            $finalText = (Get-InteractionPendingView $interaction) | ConvertTo-Json -Depth 15
            break
        }

        # Loop detection
        $loopResult = Test-LoopDetection -detector $loopDetector
        if ($loopResult.severity -eq 'circuit_breaker') {
            Write-RunnerConsole "`e[31m  [CIRCUIT BREAKER] $($loopResult.message)`e[0m"
            Add-ExecutionSummaryEvent -Type 'CIRCUIT BREAKER' -Message $loopResult.message -ReplaceExisting
            $finalText = "Loop detection: $($loopResult.message)"
            $exitReason = 'circuit_breaker'
            break
        }
        if ($loopResult.severity -eq 'warning') {
            Write-RunnerConsole "`e[33m  [LOOP WARNING] $($loopResult.message)`e[0m"
            Add-ExecutionSummaryEvent -Type 'LOOP WARNING' -Message $loopResult.message -ReplaceExisting
        }
    }

    if ($iterations -ge $MaxIterations -and -not $finalText) {
        $exitReason = 'max_iterations'
    }
    $usageSummary = Stop-UsageLedger $usageLedger

    $executionSummaryEvents = @(Pop-ExecutionSummaryScope)
    if (-not $SuppressUserSummary) {
        $summarySections = @()
        $executionSummary = Format-ExecutionSummary -Events $executionSummaryEvents
        if ($executionSummary) {
            $summarySections += $executionSummary
        }
        if ($finalSelfReviewSummary) {
            $summarySections += $finalSelfReviewSummary
        }
        if ($summarySections.Count -gt 0) {
            $summaryText = $summarySections -join "`n`n"
            $finalText = if ($finalText) {
                "$summaryText`n`n$finalText"
            } else {
                $summaryText
            }
        }
    }

    # Save session
    $duration = ((Get-Date) - $startTime).TotalMilliseconds
    $sessionSummary = Build-BoundedSessionSummary -Messages $messages -FinalText $finalText -ExecutionSummaryEvents $executionSummaryEvents -PendingHumanClarification $pendingHumanClarification -MaxChars $sessionSummaryMaxChars
    if ($exitReason -eq 'text_response') {
        $interaction.phase = 'completed'
        Add-InteractionHistory $interaction 'execution_finished' @{ independentReview = 'not_implied'; tests = 'not_implied' }
    }
    if ($exitReason -ne 'human_required') {
        Sync-AgenticLoopState -WorkspaceRoot $WorkspaceRoot -IssueNumber $IssueNumber -Iterations 1 -ExitReason $exitReason -FinalText $finalText -SelfReview $lastSelfReview -SkipLoopStateSync:($SkipLoopStateSync -or -not $coveredMutation)
    }
    $meta = @{
        sessionId = $sessionId
        agentName = $Agent
        issueNumber = $IssueNumber
        modelId = $modelId
        iterations = $iterations
        toolCalls = $totalToolCalls
        exitReason = $exitReason
        durationMs = [int]$duration
        createdAt = $startTime.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        pendingHumanClarification = $pendingHumanClarification
        interaction = $interaction
        interactionPromptHash = $interactionPromptHash
        skipLoopStateSync = [bool]$SkipLoopStateSync
        resumedFromSession = $isResume
        researchFirstMode = $researchFirstMode
        researchExplorationCount = $researchExplorationCount
        sessionSummary = $sessionSummary
        sessionSummaryMaxChars = $sessionSummaryMaxChars
        sessionSummaryUpdatedAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ')
        stageTimings = $stageTimings
        usage = $usageSummary
        repositoryRetrievals = @($repositoryRetrievals)
    }
    Save-Session -sessionId $sessionId -messages $messages -meta $meta -root $WorkspaceRoot
    # A delegated run's calls merge into the requesting run's ledger and export; a
    # second file would count them twice.
    $usageFile = if (-not $DelegatedRun) { Save-UsageLedger -SessionId $sessionId -Summary $usageSummary -Root $WorkspaceRoot }

    Write-RunnerConsole "`e[90m  -----------------------------------------------`e[0m"
    Write-RunnerConsole "`e[36m  Loop: $iterations iterations, $totalToolCalls tool calls, exit: $exitReason ($([int]$duration)ms)`e[0m"
    Write-RunnerConsole ("`e[90m  Timing: model={0:N1}ms self-review={1:N1}ms compaction={2:N1}ms readiness={3:N1}ms tools={4:N1}ms retrieval={5:N1}ms`e[0m" -f $stageTimings.modelMs, $stageTimings.selfReviewMs, $stageTimings.compactionMs, $stageTimings.providerReadinessMs, $stageTimings.toolMs, $stageTimings.retrievalMs)
    Write-RunnerConsole "`e[90m  Tokens: $(Format-UsageSummary $usageSummary)$(if ($usageFile) { " -> $usageFile" })`e[0m"

    if ($finalText) {
        Write-RunnerConsole "`n$finalText`n"
    }
    $pendingView = Get-InteractionPendingView $interaction
    if ($pendingView) {
        Write-RunnerConsole "[HUMAN REQUIRED SESSION] $sessionId"
        Write-RunnerConsole "[FRONTIER INPUT] $($pendingView | ConvertTo-Json -Depth 15 -Compress)"
    }

    return [PSCustomObject]@{
        sessionId  = $sessionId
        iterations = $iterations
        toolCalls  = $totalToolCalls
        finalText  = $finalText
        exitReason = $exitReason
        durationMs = [int]$duration
        stageTimings = [PSCustomObject]$stageTimings
        usage = $usageSummary
        pendingHumanClarification = ($null -ne $pendingHumanClarification)
        pendingInteraction = $pendingView
    }
    } finally {
        if ($sessionLock) { $sessionLock.Dispose() }
        if ($stateLease) { $stateLease.Dispose() }
    }
}
