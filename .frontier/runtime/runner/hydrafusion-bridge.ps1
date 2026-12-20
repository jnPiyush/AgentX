# HydraFusion task: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Main agentic loop
# ---------------------------------------------------------------------------

function Invoke-RunnerHydraFusionTask {
    param(
        [string]$Agent, [string]$Prompt, [int]$IssueNumber, [string]$Model, [string]$WorkspaceRoot,
        [string]$ResumeSessionId, $Config, [string]$EngineSource, [string[]]$AllowTools = @(), [switch]$SuppressUserSummary,
        [int]$MaxIterations = 30, [string]$FeedbackPath = ''
    )
    $fail = {
        param([string]$Reason, [string]$Message)
        Write-RunnerConsole "`e[31m  [FAIL] $Message`e[0m"
        return @{ engine = 'hydrafusion'; sessionId = ''; iterations = 0; toolCalls = 0; finalText = $Message; exitReason = $Reason }
    }
    if ($ResumeSessionId) { return & $fail 'error' 'HydraFusion runs cannot resume a native Frontier session. Resume with --engine native or start a new HydraFusion task.' }
    if ($Model) { return & $fail 'error' "HydraFusion selects its own models; remove --model '$Model' or use --engine native." }
    if ([string]::IsNullOrWhiteSpace($Prompt)) { return & $fail 'error' 'HydraFusion requires a task prompt.' }
    $agentPath = Resolve-AgentDefPath -agentName $Agent -root $WorkspaceRoot
    if (-not $agentPath) { return & $fail 'error' "Agent '$Agent' was not found; HydraFusion runs require a Frontier agent definition." }
    $agentDef = Read-AgentDef -agentName $Agent -root $WorkspaceRoot
    try {
        $settings = Get-HydraFusionSettings -Config $Config -MaxModelCalls $MaxIterations
        Assert-HydraFusionToolPermission $AllowTools
        if (Get-RunnerNestedConfigValue $Config 'harness' 'tokenBudget') {
            throw 'A native harness.tokenBudget cannot be enforced by this CLI adapter; use --engine native for this task.'
        }
        $null = Get-HydraFusionLoopBinding $WorkspaceRoot
    } catch { return & $fail 'error' $_.Exception.Message }

    $rules = Read-BoundaryRuleSet -AgentDef $agentDef
    $readOnly = -not ($rules.canModifySpecified -and @($rules.canModify).Count -gt 0 -and
        (Test-AgentToolAllowed -ToolName 'file_write' -AgentDef $agentDef))

    $taskPrompt = if ($IssueNumber -gt 0) { "[Frontier issue #$IssueNumber]`n$Prompt" } else { $Prompt }
    $goal = $taskPrompt
    $repositoryContext = New-RunnerRepositoryContextMessage -WorkspaceRoot $WorkspaceRoot -Query $Prompt -AgentName $Agent
    if ($repositoryContext) { $taskPrompt = "$($repositoryContext.content)`n`n[Task]`n$taskPrompt" }
    Write-RunnerConsole "`e[36m  Agent: $($agentDef.name) | Engine: HydraFusion isolated candidate ($EngineSource)`e[0m"
    $progress = { param([string]$Message) Write-RunnerConsole "`e[90m  [HYDRAFUSION] $Message`e[0m" }
    try {
        $token = if ($env:COPILOT_GITHUB_TOKEN) { $env:COPILOT_GITHUB_TOKEN } else { Get-GitHubToken }
        $result = Invoke-HydraFusionTask -WorkspaceRoot $WorkspaceRoot -Agent $Agent -AgentPath $agentPath -Prompt $taskPrompt `
            -Rules $rules -Settings $settings -AuthToken $token -ReadOnly:$readOnly -FeedbackPath $FeedbackPath -Goal $goal -OnProgress $progress
    } catch {
        return & $fail 'error' "HydraFusion run failed: $($_.Exception.Message)"
    }

    $hf = $result.hydraFusion
    if ($result.exitReason -eq 'candidate_ready') {
        Write-RunnerConsole "  [PENDING] Candidate $($result.sessionId) is validated, not accepted. The source checkout was not changed."
        Write-RunnerConsole "  Review the retained candidate, record its independent approval through frontier loop iterate, then use frontier engine accept."
    } else { Write-RunnerConsole "  [FAIL] HydraFusion $($result.exitReason): $($result.finalText)" }
    if ($hf) {
        $credits = if ($hf.usageKnown) { [Math]::Round($hf.nanoCredits / 1000000000.0, 3) } else { 'unknown' }
        Write-RunnerConsole "  Candidate workspace: $($hf.scratch); model calls: $($hf.modelCalls); AI credits: $credits."
    }
    if (-not $SuppressUserSummary -and $result.finalText) { Write-RunnerConsole "`n$($result.finalText)" }
    return $result
}
