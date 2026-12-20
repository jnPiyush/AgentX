# Clarification loop: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Clarification Loop (iterative inter-agent Q&A with human fallback)
# ---------------------------------------------------------------------------

<#
.SYNOPSIS
  Run an iterative clarification loop between two agents. The requesting
  agent's question is sent to the target agent; the answer is evaluated.
  If not resolved, follow-up questions are asked. After max iterations,
  escalates to human.

.PARAMETER FromAgent
  Name of the agent requesting clarification.

.PARAMETER TargetAgent
  Name of the agent being asked.

.PARAMETER Topic
  Topic/context for the clarification.

.PARAMETER Question
  The initial question.

.PARAMETER Token
  GitHub auth token.

.PARAMETER ModelId
  Model ID for the responder sub-agent.

.PARAMETER WorkspaceRoot
  Workspace root path.

.PARAMETER MaxIterations
  Max clarification rounds (default: 6).

.OUTPUTS
  Hashtable with: resolved (bool), answer (string), iterations (int), escalatedToHuman (bool);
  budgetExhausted (bool) when the token budget stopped the responder.
#>
function Invoke-ClarificationLoop {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$FromAgent,
        [Parameter(Mandatory)][string]$TargetAgent,
        [Parameter(Mandatory)][string]$Topic,
        [Parameter(Mandatory)][string]$Question,
        [Parameter(Mandatory)][string]$ModelId,
        [Parameter(Mandatory)][string]$WorkspaceRoot,
        [int]$IssueNumber = 0,
        [int]$MaxIterations = $Script:CLARIFICATION_MAX_ITERATIONS,
        [switch]$NonInteractiveHumanEscalation
    )

    $currentQuestion = $Question
    $exchanges = @()

    for ($i = 1; $i -le $MaxIterations; $i++) {
        Write-RunnerConsole "`e[33m  [CLARIFY $i/$MaxIterations] Asking $TargetAgent about: $Topic`e[0m"
        if ($i -eq 1) {
            Add-ExecutionSummaryEvent -Type 'CLARIFY' -Message "Asked $TargetAgent about $Topic."
        }

        $discussionHistory = Format-ClarificationHistory -Exchanges $exchanges -MaxItems 3
        $clarificationPrompt = @(
            "You are being asked a clarification question by the $FromAgent agent.",
            "Topic: $Topic",
            "Current question: $currentQuestion",
            '',
            'Discussion so far:',
            $discussionHistory,
            '',
            "Respond as the $TargetAgent agent. Use workspace tools to research if needed.",
            'Read the relevant repo artifacts first when they are needed to answer reliably.',
            'Return ASCII only and use this exact structure:',
            'Status: resolved|partial|unknown|needs-human',
            '## Direct Answer',
            '## Evidence And Constraints',
            '## Remaining Uncertainty'
        ) -join "`n"

        # Run a sub-agent loop as the target agent
        $subResult = Invoke-AgenticLoop `
            -Agent $TargetAgent `
            -Prompt $clarificationPrompt `
            -MaxIterations $Script:CLARIFICATION_RESPONDER_MAX_ITERATIONS `
            -WorkspaceRoot $WorkspaceRoot `
            -Model $ModelId `
            -SkipLoopStateSync `
            -SuppressUserSummary `
            -DelegatedRun

        # A spent budget ends the clarification instead of treating the stop as an answer.
        if ((Get-MessageFieldValue $subResult 'exitReason') -eq 'token_budget') {
            return @{ resolved = $false; budgetExhausted = $true; answer = $subResult.finalText; iterations = $i; escalatedToHuman = $false; exchanges = $exchanges }
        }

        $answer = if ($subResult.finalText) { $subResult.finalText } else { '(No response from sub-agent)' }
        $answerContract = Read-ClarificationResponseContract -Text $answer

        $exchanges += @{
            question = $currentQuestion
            response = $answer
            iteration = $i
            respondedBy = 'sub-agent'
            status = $answerContract.status
        }

        Write-RunnerConsole "`e[32m  [CLARIFY RESPONSE] $TargetAgent answered ($($answer.Length) chars)`e[0m"
        Add-ExecutionSummaryEvent -Type 'CLARIFY RESPONSE' -Message "$TargetAgent answered on iteration $i."
        $answerPreview = ($answer -replace '\s+', ' ').Trim()
        if ($answerPreview.Length -gt 220) {
            $answerPreview = $answerPreview.Substring(0, 220) + '...'
        }
        if ($answerPreview) {
            Write-RunnerConsole "`e[90m  [CLARIFY DETAIL] $answerPreview`e[0m"
            Add-ExecutionSummaryEvent -Type 'CLARIFY DETAIL' -Message $answerPreview
        }

        if ($answerContract.resolved) {
            # Answer seems substantive -- resolved
            [void](Save-ClarificationRecord -WorkspaceRoot $WorkspaceRoot -IssueNumber $IssueNumber -FromAgent $FromAgent -TargetAgent $TargetAgent -Topic $Topic -Exchanges $exchanges -Resolved $true -EscalatedToHuman $false -RecordType 'clarification')
            return @{
                resolved = $true
                answer = $answer
                iterations = $i
                escalatedToHuman = $false
                exchanges = $exchanges
                summary = (Build-ClarificationSummary -FromAgent $FromAgent -TargetAgent $TargetAgent -Topic $Topic -Exchanges $exchanges -FinalAnswer $answer -Resolved $true -EscalatedToHuman $false)
            }
        }

        # Generate follow-up question
        $missingText = if ($answerContract.missingSections.Count -gt 0) {
            "Missing sections: $($answerContract.missingSections -join ', ')."
        } else {
            "Reported status: $($answerContract.status)."
        }
        $currentQuestion = "Your previous answer did not satisfy the clarification contract. Original question: $Question`n$missingText`nAnswer preview: $(Get-PlainTextPreview -Text $answer -MaxChars 200)`nPlease respond again using the required structure and give the most specific repo-grounded answer you can."
    }

    # Exhausted iterations -- escalate to human
    Write-RunnerConsole "`e[35m  [HUMAN ESCALATION] Clarification not resolved after $MaxIterations iterations.`e[0m"
    Add-ExecutionSummaryEvent -Type 'HUMAN ESCALATION' -Message "Clarification on $Topic was not resolved after $MaxIterations attempts." -ReplaceExisting
    $escalationContext = "[Clarification Pending]`n"
    $escalationContext += "From: $FromAgent`n"
    $escalationContext += "To: $TargetAgent`n"
    $escalationContext += "Topic: $Topic`n"
    $escalationContext += "Status: needs-human`n"
    $escalationContext += "Original question: $Question`n"
    foreach ($ex in $exchanges) {
        $escalationContext += "  Iteration $($ex.iteration): Q: $($ex.question.Substring(0, [Math]::Min(100, $ex.question.Length)))... A: $($ex.response.Substring(0, [Math]::Min(100, $ex.response.Length)))...`n"
    }

    Write-RunnerConsole "`e[35m  [HUMAN REQUIRED]`n$escalationContext`e[0m"
    Add-ExecutionSummaryEvent -Type 'HUMAN REQUIRED' -Message "Awaiting human guidance for $Topic." -ReplaceExisting

    $humanAnswer = ''
    $awaitingHuman = $false
    if ($NonInteractiveHumanEscalation) {
        $humanAnswer = '(Human escalation -- awaiting response)'
        $awaitingHuman = $true
    } else {
        try {
            Write-RunnerConsole "`e[35m  Please provide guidance (or press Enter to skip):`e[0m"
            $humanAnswer = Read-Host '  > '
        } catch {
            $humanAnswer = '(Human escalation -- no response in non-interactive mode)'
        }
    }

    if (-not $humanAnswer) {
        $humanAnswer = '(Human escalation -- awaiting response)'
    }

    $exchanges += @{
        question = $Question
        response = $humanAnswer
        iteration = $MaxIterations + 1
        respondedBy = 'human'
    }

    $humanPreview = ($humanAnswer -replace '\s+', ' ').Trim()
    if ($humanPreview.Length -gt 220) {
        $humanPreview = $humanPreview.Substring(0, 220) + '...'
    }
    if ($humanPreview) {
        Write-RunnerConsole "`e[90m  [HUMAN RESPONSE] $humanPreview`e[0m"
        Add-ExecutionSummaryEvent -Type 'HUMAN RESPONSE' -Message $humanPreview -ReplaceExisting
    }

    $humanResolved = ($humanAnswer -and $humanAnswer -ne '(Human escalation -- awaiting response)')
    [void](Save-ClarificationRecord -WorkspaceRoot $WorkspaceRoot -IssueNumber $IssueNumber -FromAgent $FromAgent -TargetAgent $TargetAgent -Topic $Topic -Exchanges $exchanges -Resolved $humanResolved -EscalatedToHuman $true -RecordType 'clarification')

    return @{
        resolved = $humanResolved
        answer = $humanAnswer
        iterations = $MaxIterations + 1
        escalatedToHuman = $true
        awaitingHuman = $awaitingHuman
        humanPrompt = $escalationContext
        pendingClarification = @{
            fromAgent = $FromAgent
            targetAgent = $TargetAgent
            topic = $Topic
            status = 'needs-human'
            question = $Question
            exchanges = $exchanges
        }
        exchanges = $exchanges
        summary = (Build-ClarificationSummary -FromAgent $FromAgent -TargetAgent $TargetAgent -Topic $Topic -Exchanges $exchanges -FinalAnswer $humanAnswer -Resolved $humanResolved -EscalatedToHuman $true)
    }
}
