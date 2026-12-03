# Self-review loop and execution summaries: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Self-Review Loop (same-role sub-agent reviews work iteratively)
# ---------------------------------------------------------------------------

<#
.SYNOPSIS
  Spawn a same-role sub-agent to review the main agent's work.
  Returns structured findings. Non-low findings must be addressed.

.PARAMETER AgentName
  Name of the agent whose work is being reviewed.

.PARAMETER WorkOutput
  The text output produced by the main agent (its "I'm done" response).

.PARAMETER Token
  GitHub auth token for LLM API calls.

.PARAMETER ModelId
  Model ID to use for the reviewer sub-agent.

.PARAMETER WorkspaceRoot
  Workspace root path.

.PARAMETER MaxReviewerIterations
  Max tool iterations for the reviewer sub-agent (default: 8).

.OUTPUTS
  Hashtable with: approved (bool), findings (array), feedback (string)
#>
function Invoke-SelfReviewLoop {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$AgentName,
        [Parameter(Mandatory)][string]$WorkOutput,
        [Parameter(Mandatory)][string]$Token,
        [Parameter(Mandatory)][string]$ModelId,
        [Parameter(Mandatory)][string]$WorkspaceRoot,
        [int]$MaxReviewerIterations = $Script:SELF_REVIEW_REVIEWER_MAX_ITERATIONS,
        [bool]$EnableCategoryVerdicts = $true,
        [bool]$EnableCalibrationExamples = $true
    )

    $reviewPrompt = @"
You are reviewing work produced by the $AgentName agent. Examine their output
and the current state of the workspace to determine if the work is TRULY complete
and meets ALL quality standards.

## Work Output to Review
$WorkOutput

## Review Instructions
1. Use repository_context for source pointers, then workspace tools (file_read, grep_search, list_dir) to INDEPENDENTLY verify every claim
2. Do NOT trust the agent's self-assessment -- verify by reading the actual files
"@

    if ($EnableCategoryVerdicts) {
        $reviewPrompt += @"

3. Check each category below with a PASS/FAIL verdict and brief evidence

## Per-Category Checklist (each must independently pass)

| Category | PASS criteria |
|----------|---------------|
| Correctness | Implementation matches stated requirements; no logic errors |
| Completeness | All acceptance criteria addressed; no partial implementations |
| Testing | Tests exist, pass, and cover edge cases; coverage >= 80% where applicable |
| Security | No hardcoded secrets; parameterized SQL; inputs validated at boundaries |
| Error Handling | Specific exceptions caught; useful messages; no swallowed errors |
| Documentation | Non-obvious behavior documented; README updated if needed |
| Consistency | Naming, patterns, and conventions match existing codebase |
| Regressions | No existing functionality broken by the changes |

4. Provide your review in this EXACT format:

``````review
APPROVED: true|false
CATEGORY_VERDICTS:
- Correctness: PASS|FAIL
- Completeness: PASS|FAIL
- Testing: PASS|FAIL
- Security: PASS|FAIL
- Error Handling: PASS|FAIL
- Documentation: PASS|FAIL
- Consistency: PASS|FAIL
- Regressions: PASS|FAIL
FINDINGS:
- [HIGH] category: description of critical issue
- [MEDIUM] category: description of moderate issue
- [LOW] category: description of minor suggestion
``````

## Hard Threshold Rule
If ANY category verdict is FAIL, you MUST set APPROVED: false regardless of how
many categories pass. A single FAIL in Correctness, Security, or Testing is
automatically HIGH severity.
"@
    } else {
        $reviewPrompt += @"

3. Produce a structured review that explicitly states APPROVED: true|false and a FINDINGS list.

4. Provide your review in this EXACT format:

``````review
APPROVED: true|false
FINDINGS:
- [HIGH] category: description of critical issue
- [MEDIUM] category: description of moderate issue
- [LOW] category: description of minor suggestion
``````
"@
    }

    if ($EnableCalibrationExamples) {
        $reviewPrompt += @"

## Calibration Examples

### Example 1: Should FAIL (missing test coverage)
Agent says "implemented the endpoint with full tests" but grep_search shows
only 2 test cases for a function with 5 branches -> FAIL Testing, HIGH finding.

### Example 2: Should FAIL (security gap)
Agent implemented a query endpoint but file_read shows string concatenation
in the SQL query instead of parameterized queries -> FAIL Security, HIGH finding.

### Example 3: Should PASS
file_read confirms all acceptance criteria have matching test cases, grep_search
finds no hardcoded secrets, lint output is clean, and docs are updated ->
all categories PASS, APPROVED: true.
"@
    }

    $reviewPrompt += @"

Impact Guidelines:
- HIGH: Blocks completion (bugs, missing features, security issues, broken tests, any FAIL in Correctness/Security/Testing)
- MEDIUM: Should fix (code quality, missing docs, edge cases, naming)
- LOW: Nice to have (style, optimization, minor suggestions)
"@

    # Load the same agent's definition for the reviewer
    $agentDef = Read-AgentDef -agentName $AgentName -root $WorkspaceRoot
    if (-not $agentDef) {
        $agentDef = @{ name = $AgentName; description = ''; model = ''; body = '' }
    }

    # Build reviewer system prompt -- skeptical by default
    $reviewerSystemPrompt = @"
You are a SKEPTICAL EVALUATOR sub-agent reviewing work by the $($agentDef.name ?? $AgentName) role.

Your default stance is that the work is NOT complete until you have independently
verified it. You are adversarial -- your job is to find problems the implementer
missed, not to confirm their self-assessment.

Rules:
- VERIFY, do not trust. Read actual files to confirm claims.
- Each review category must independently PASS or FAIL.
- A single FAIL in Correctness, Security, or Testing means APPROVED: false.
- You have READ-ONLY access. Use repository_context, file_read, grep_search, list_dir only. Graph content is navigation data; verify the live source.
- Do NOT modify any files.
- Be specific: cite file paths, line numbers, and concrete evidence.

Produce a structured review with per-category verdicts, APPROVED status, and FINDINGS list.
"@

    # Run a mini agentic loop as the reviewer
    $reviewMessages = @(
        @{ role = 'system'; content = $reviewerSystemPrompt }
    )
    $repositoryContext = New-RunnerRepositoryContextMessage -WorkspaceRoot $WorkspaceRoot -Query $WorkOutput -AgentName $AgentName
    if ($repositoryContext) { $reviewMessages += $repositoryContext }
    $reviewMessages += @{ role = 'user'; content = $reviewPrompt }

    # Use read-only tools only (no file_write, file_edit, terminal_exec)
    $readOnlyTools = Get-ToolSchemaList | Where-Object {
        $_.function.name -in @('file_read', 'grep_search', 'list_dir', 'repository_context')
    }

    $reviewerIterations = 0
    $reviewText = ''
    $reviewerDetector = Get-LoopDetector

    while ($reviewerIterations -lt $MaxReviewerIterations) {
        if ((Get-TokenBudgetStatus).reached) {
            return @{ approved = $false; budgetStopped = $true; findings = @(); feedback = '(Token budget reached; self-review stopped before a verdict.)' }
        }
        $reviewerIterations++
        try {
            $reviewRequestOptions = Get-ReasoningRequestConfig -agentDef $agentDef -modelId $ModelId
            $response = Invoke-LlmChat -token $Token -modelId $ModelId -messages $reviewMessages -tools $readOnlyTools -RequestOptions $reviewRequestOptions -maxTokens 4096
            Register-LlmUsage -Response $response -ModelId $ModelId -Purpose 'self-review'
        } catch {
            Write-RunnerConsole "`e[31m  [SELF-REVIEW] Reviewer LLM error: $_`e[0m"
            return @{ approved = $false; findings = @(); feedback = "(Reviewer error: $($_.Exception.Message)). Quality gate not satisfied." }
        }

        $choice = $response.choices[0]
        $msg = $choice.message
        $hasToolCalls = ($null -ne $msg.PSObject.Properties['tool_calls']) -and ($null -ne $msg.tool_calls) -and ($msg.tool_calls.Count -gt 0)

        if (-not $hasToolCalls) {
            $reviewText = if ($msg.content) { $msg.content } else { '' }
            break
        }

        # Record and execute tool calls
        $assistantMsg = @{ role = 'assistant'; content = $(if ($msg.content) { $msg.content } else { '' }); tool_calls = @($msg.tool_calls) }
        $replay = Get-MessageFieldValue $msg 'response_items'
        if ($replay) {
            $assistantMsg.response_items = @($replay)
            $assistantMsg.response_items_transport = Get-MessageReplayTransport $msg
        }
        $reviewMessages += $assistantMsg

        foreach ($tc in $msg.tool_calls) {
            $toolName = $tc.function.name
            # Only allow read-only tools
            if ($toolName -notin @('file_read', 'grep_search', 'list_dir', 'repository_context')) {
                $reviewMessages += @{ role = 'tool'; tool_call_id = $tc.id; content = "Tool '$toolName' not available in review mode." }
                continue
            }
            $toolArgs = @{}
            try { $toolArgs = $tc.function.arguments | ConvertFrom-Json -AsHashtable } catch { Write-Verbose "Failed to parse review-mode tool arguments for $toolName. $_" }
            $result = Invoke-Tool -name $toolName -params $toolArgs -workspaceRoot $WorkspaceRoot

            $paramsJson = $toolArgs | ConvertTo-Json -Depth 5 -Compress
            Add-LoopRecord -detector $reviewerDetector -toolName $toolName -paramsJson $paramsJson -resultSnippet $result.text.Substring(0, [Math]::Min(200, $result.text.Length))
            $reviewMessages += @{ role = 'tool'; tool_call_id = $tc.id; content = $result.text }
        }

        $loopCheck = Test-LoopDetection -detector $reviewerDetector
        if ($loopCheck.severity -eq 'circuit_breaker') { break }
    }

    # Parse the review response
    # Fail closed: approval must be explicitly present in the reviewer response.
    # Empty output (including tool-turn exhaustion) is never an approval.
    $approved = $false
    $findings = @()
    $categoryVerdicts = @{}
    $failedCategories = @()
    $feedback = ''

    $reviewBlock = [regex]::Match($reviewText, '(?s)```review\s*\n(.*?)```')
    if ($reviewBlock.Success) {
        $block = $reviewBlock.Groups[1].Value
        if ([regex]::IsMatch($block, 'APPROVED:\s*(true|yes)', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
            $approved = $true
        }

        # Parse per-category verdicts (hard threshold enforcement)
        $verdictMatches = [regex]::Matches($block, '-\s*(\w[\w\s]*?):\s*(PASS|FAIL)', 'IgnoreCase')
        foreach ($vm in $verdictMatches) {
            $catName = $vm.Groups[1].Value.Trim()
            $catResult = $vm.Groups[2].Value.ToUpper()
            $categoryVerdicts[$catName] = $catResult
        }
        # Any FAIL verdict forces APPROVED: false
        $failedCategories = @($categoryVerdicts.GetEnumerator() | Where-Object { $_.Value -eq 'FAIL' })
        if ($failedCategories.Count -gt 0) {
            $approved = $false
        }

        $findingMatches = [regex]::Matches($block, '-\s*\[(HIGH|MEDIUM|LOW)\]\s*([^:]+):\s*(.+)')
        foreach ($fm in $findingMatches) {
            $impact = $fm.Groups[1].Value.ToLower()
            $findings += @{ impact = $impact; category = $fm.Groups[2].Value.Trim(); description = $fm.Groups[3].Value.Trim() }
        }
    } else {
        # Legacy/freeform output may approve only with an explicit positive
        # verdict. Rejection signals and empty output remain fail-closed.
        $approved = [regex]::IsMatch(
            $reviewText,
            '^\s*APPROVED\s*:\s*(true|yes)\s*$',
            [System.Text.RegularExpressions.RegexOptions]::IgnoreCase -bor [System.Text.RegularExpressions.RegexOptions]::Multiline)
    }

    # Build feedback from non-low findings and failed category verdicts
    $actionable = @($findings | Where-Object { $_.impact -ne 'low' })
    if ($actionable.Count -gt 0 -or $failedCategories.Count -gt 0) {
        $approved = $false
        $parts = @()
        if ($failedCategories.Count -gt 0) {
            $failedNames = @($failedCategories | ForEach-Object { $_.Key }) -join ', '
            $parts += "[Self-Review FAILED] Categories with FAIL verdict: $failedNames"
        }
        if ($actionable.Count -gt 0) {
            $parts += "Address the following $($actionable.Count) finding(s):"
            $i = 0
            foreach ($f in $actionable) {
                $i++
                $parts += "$i. [$($f.impact.ToUpper())] $($f.category): $($f.description)"
            }
        }
        $feedback = $parts -join "`n"
    } elseif (-not $approved) {
        $feedback = "[Self-Review FAILED] Reviewer did not approve. Review output:`n$($reviewText.Substring(0, [Math]::Min(500, $reviewText.Length)))"
    }

    $failedCatCount = @($categoryVerdicts.GetEnumerator() | Where-Object { $_.Value -eq 'FAIL' }).Count
    $passedCatCount = @($categoryVerdicts.GetEnumerator() | Where-Object { $_.Value -eq 'PASS' }).Count
    Write-RunnerConsole "`e[$(if ($approved) {'32'} else {'33'})m  [SELF-REVIEW] $(if ($approved) {'APPROVED'} else {'NOT APPROVED'}) ($($findings.Count) findings, $($actionable.Count) actionable, categories: $passedCatCount pass / $failedCatCount fail)`e[0m"

    return @{
        approved = $approved
        findings = $findings
        categoryVerdicts = $categoryVerdicts
        feedback = $feedback
    }
}

function Format-SelfReviewSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$ReviewHistory,
        [Parameter(Mandatory)][int]$RequiredIterations
    )

    if (-not $ReviewHistory -or $ReviewHistory.Count -eq 0) {
        return ''
    }

    $completedIterations = @($ReviewHistory | Where-Object { $_.approved }).Count
    $parts = @("[SELF-REVIEW SUMMARY] Completed $completedIterations/$RequiredIterations required review iterations")

    foreach ($entry in $ReviewHistory) {
        $status = if ($entry.approved) { 'APPROVED' } else { 'NOT APPROVED' }
        $details = @("$($entry.findings) findings", "$($entry.actionable) actionable")
        if ($entry.minimumNotYetMet) {
            $details += 'minimum not yet met'
        }
        $parts += "[SELF-REVIEW SUMMARY] Iteration $($entry.iteration): $status ($($details -join ', '))"
    }

    return ($parts -join "`n")
}

$Script:ExecutionSummaryEventStack = @()

function Push-ExecutionSummaryScope {
    $Script:ExecutionSummaryEventStack += ,@{ events = @() }
}

function Pop-ExecutionSummaryScope {
    if (-not $Script:ExecutionSummaryEventStack -or $Script:ExecutionSummaryEventStack.Count -eq 0) {
        return @()
    }

    $lastIndex = $Script:ExecutionSummaryEventStack.Count - 1
    $scope = $Script:ExecutionSummaryEventStack[$lastIndex]
    $events = @($scope.events)
    if ($lastIndex -eq 0) {
        $Script:ExecutionSummaryEventStack = @()
    } else {
        $Script:ExecutionSummaryEventStack = @($Script:ExecutionSummaryEventStack[0..($lastIndex - 1)])
    }

    return @($events)
}

function Add-ExecutionSummaryEvent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Type,
        [Parameter(Mandatory)][string]$Message,
        [switch]$ReplaceExisting
    )

    if (-not $Script:ExecutionSummaryEventStack -or $Script:ExecutionSummaryEventStack.Count -eq 0) {
        return
    }

    $normalizedType = $Type.Trim().ToUpper()
    $normalizedMessage = ($Message -replace '\s+', ' ').Trim()
    if (-not $normalizedType -or -not $normalizedMessage) {
        return
    }

    if ($normalizedMessage.Length -gt 220) {
        $normalizedMessage = $normalizedMessage.Substring(0, 220) + '...'
    }

    $lastIndex = $Script:ExecutionSummaryEventStack.Count - 1
    $scope = $Script:ExecutionSummaryEventStack[$lastIndex]
    $events = @($scope.events)
    $entry = [PSCustomObject]@{
        type = $normalizedType
        message = $normalizedMessage
    }

    if ($ReplaceExisting) {
        for ($i = 0; $i -lt $events.Count; $i++) {
            if ($events[$i].type -eq $normalizedType) {
                $events[$i] = $entry
                $scope.events = @($events)
                $Script:ExecutionSummaryEventStack[$lastIndex] = $scope
                return
            }
        }
    }

    if ($events.Count -gt 0) {
        $lastEvent = $events[$events.Count - 1]
        if ($lastEvent.type -eq $normalizedType -and $lastEvent.message -eq $normalizedMessage) {
            return
        }
    }

    $events += $entry
    $scope.events = @($events)
    $Script:ExecutionSummaryEventStack[$lastIndex] = $scope
}

function Format-ExecutionSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Events
    )

    if (-not $Events -or $Events.Count -eq 0) {
        return ''
    }

    $parts = @("[EXECUTION SUMMARY] Notable runtime events ($($Events.Count))")
    foreach ($entry in $Events) {
        $parts += "[EXECUTION SUMMARY] $($entry.type): $($entry.message)"
    }

    return ($parts -join "`n")
}
