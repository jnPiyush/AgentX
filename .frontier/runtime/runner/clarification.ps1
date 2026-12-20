# Clarification ledger: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Clarification detection
# ---------------------------------------------------------------------------

function Find-ClarificationRequest([string]$text, [string[]]$canClarify) {
    if (-not $canClarify -or $canClarify.Count -eq 0) { return $null }
    $match = [regex]::Match($text, 'I need clarification from \[?([\w-]+)\]? about \[?([^\]\n]+)\]?', 'IgnoreCase')
    if (-not $match.Success) { return $null }
    $target = $match.Groups[1].Value.ToLower()
    $topic = $match.Groups[2].Value.Trim()
    if ($target -notin $canClarify) { return $null }
    return @{ targetAgent = $target; topic = $topic; question = $text }
}

# ---------------------------------------------------------------------------
# Clarification Ledger Persistence
# ---------------------------------------------------------------------------
# Writes clarification records to .frontier/state/clarifications/issue-{n}.json
# conforming to .github/schemas/clarification-ledger.schema.json.
# ---------------------------------------------------------------------------

function Save-ClarificationRecord {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$WorkspaceRoot,
        [Parameter(Mandatory)][int]$IssueNumber,
        [Parameter(Mandatory)][string]$FromAgent,
        [Parameter(Mandatory)][string]$TargetAgent,
        [Parameter(Mandatory)][string]$Topic,
        [Parameter(Mandatory)][array]$Exchanges,
        [Parameter(Mandatory)][bool]$Resolved,
        [Parameter(Mandatory)][bool]$EscalatedToHuman,
        [string]$RecordType = 'clarification'
    )

    if ($IssueNumber -le 0) {
        # No issue context -- use a general ledger file
        $IssueNumber = 0
    }

    $dir = Join-Path (Get-FrontierStateDirectory $WorkspaceRoot) 'state' 'clarifications'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $file = Join-Path $dir "issue-$IssueNumber.json"

    # Read existing ledger or create new one
    $ledger = $null
    if (Test-Path $file) {
        try {
            $ledger = Get-Content $file -Raw -Encoding utf8 | ConvertFrom-Json -Depth 20
        } catch {
            $ledger = $null
        }
    }
    if (-not $ledger) {
        $ledger = @{ issueNumber = $IssueNumber; clarifications = @() }
    }

    # Ensure clarifications is a proper array
    $existing = @($ledger.clarifications)

    # Generate sequential ID: CLR-{issue}-{seq:03d}
    $seq = $existing.Count + 1
    $id = "CLR-$($IssueNumber)-$($seq.ToString('000'))"

    $now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
    $staleAfter = (Get-Date).AddDays(7).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')

    # Determine status
    $status = if ($Resolved) { 'resolved' } elseif ($EscalatedToHuman) { 'escalated' } else { 'pending' }

    # Build thread entries from exchanges
    $thread = @()
    foreach ($exchange in $Exchanges) {
        $round = [int]$exchange.iteration
        $fromName = $FromAgent.ToLower() -replace '[^a-z0-9-]', ''
        $toName = $TargetAgent.ToLower() -replace '[^a-z0-9-]', ''

        # Question entry
        $questionBody = [string]$exchange.question
        if ($questionBody.Length -gt 2000) { $questionBody = $questionBody.Substring(0, 2000) + '...' }
        $thread += @{
            round = $round
            from = $fromName
            type = 'question'
            body = $questionBody
            timestamp = $now
        }

        # Answer entry
        $answerBody = [string]$exchange.response
        if ($answerBody.Length -gt 2000) { $answerBody = $answerBody.Substring(0, 2000) + '...' }
        $responder = if ($exchange.respondedBy -eq 'human') { 'human' } else { $toName }
        $entryType = if ($exchange.respondedBy -eq 'human') { 'escalation' } else { 'answer' }
        $thread += @{
            round = $round
            from = $responder
            type = $entryType
            body = $answerBody
            timestamp = $now
        }
    }

    # Add resolution entry if resolved
    if ($Resolved) {
        $lastRound = if ($Exchanges.Count -gt 0) { [int]$Exchanges[-1].iteration } else { 1 }
        $thread += @{
            round = $lastRound
            from = $TargetAgent.ToLower() -replace '[^a-z0-9-]', ''
            type = 'resolution'
            body = "Clarification resolved after $($Exchanges.Count) exchange(s)."
            timestamp = $now
        }
    }

    $record = @{
        id = $id
        from = $FromAgent.ToLower() -replace '[^a-z0-9-]', ''
        to = $TargetAgent.ToLower() -replace '[^a-z0-9-]', ''
        topic = $Topic
        blocking = $true
        status = $status
        round = $Exchanges.Count
        maxRounds = 6
        created = $now
        staleAfter = $staleAfter
        resolvedAt = if ($Resolved) { $now } else { $null }
        thread = @($thread)
        recordType = $RecordType
    }

    $existing += $record
    $ledger.clarifications = @($existing)
    $ledger | ConvertTo-Json -Depth 15 | Set-Content $file -Encoding utf8
    Write-RunnerConsole "`e[90m  [LEDGER] Saved $RecordType record $id to $file`e[0m"

    return $id
}

function Format-ClarificationHistory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][array]$Exchanges,
        [int]$MaxItems = 3
    )

    if ($Exchanges.Count -eq 0) {
        return 'No prior discussion.'
    }

    $start = [Math]::Max(0, $Exchanges.Count - $MaxItems)
    $recent = @($Exchanges[$start..($Exchanges.Count - 1)])
    $lines = @()
    foreach ($exchange in $recent) {
        $question = [string]$exchange.question
        $response = [string]$exchange.response
        if ($question.Length -gt 140) { $question = $question.Substring(0, 140) + '...' }
        if ($response.Length -gt 220) { $response = $response.Substring(0, 220) + '...' }
        $lines += "- Iteration $($exchange.iteration) [$($exchange.respondedBy)]: Q: $question | A: $response"
    }

    return ($lines -join "`n")
}

function Build-ClarificationSummary {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$FromAgent,
        [Parameter(Mandatory)][string]$TargetAgent,
        [Parameter(Mandatory)][string]$Topic,
        [Parameter(Mandatory)][array]$Exchanges,
        [Parameter(Mandatory)][string]$FinalAnswer,
        [Parameter(Mandatory)][bool]$Resolved,
        [Parameter(Mandatory)][bool]$EscalatedToHuman
    )

    $status = if ($Resolved) { 'resolved' } elseif ($EscalatedToHuman) { 'needs human follow-up' } else { 'unresolved' }
    $answerText = if ($FinalAnswer) { $FinalAnswer.Trim() } else { '(No answer recorded)' }

    $parts = @(
        '[Clarification Handoff]',
        "From: $FromAgent",
        "To: $TargetAgent",
        "Topic: $Topic",
        "Status: $status",
        'Recent discussion:',
        (Format-ClarificationHistory -Exchanges $Exchanges -MaxItems 3),
        'Final guidance:',
        $answerText
    )

    return ($parts -join "`n")
}

function Get-ClarificationSection([string]$Text, [string]$Heading) {
    if (-not $Text) { return '' }

    $match = [regex]::Match($Text, "(?ms)^##\s+$([regex]::Escape($Heading))\s*$\n(.*?)(?=^##\s|\z)")
    if ($match.Success) {
        return $match.Groups[1].Value.Trim()
    }

    return ''
}

function Read-ClarificationResponseContract([string]$Text) {
    $status = 'unknown'
    $statusMatch = [regex]::Match($Text, '(?im)^status\s*:\s*(resolved|partial|unknown|needs-human)\s*$')
    if ($statusMatch.Success) {
        $status = $statusMatch.Groups[1].Value.ToLowerInvariant()
    }

    $directAnswer = Get-ClarificationSection -Text $Text -Heading 'Direct Answer'
    $evidence = Get-ClarificationSection -Text $Text -Heading 'Evidence And Constraints'
    $uncertainty = Get-ClarificationSection -Text $Text -Heading 'Remaining Uncertainty'

    if (-not $directAnswer) {
        $fallback = (($Text -replace '(?im)^status\s*:\s*(resolved|partial|unknown|needs-human)\s*$', '') -replace '\r', '').Trim()
        if ($fallback) {
            $directAnswer = (($fallback -split "`n`n")[0]).Trim()
        }
    }

    $normalizedAnswer = ($directAnswer -replace '\s+', ' ').Trim()
    $isNonAnswer = $normalizedAnswer -match "I don't know|I'm not sure|I cannot|unable to|no information|cannot determine|needs human"
    $missingSections = New-Object System.Collections.Generic.List[string]
    if (-not $directAnswer) { $missingSections.Add('Direct Answer') }
    if (-not $evidence) { $missingSections.Add('Evidence And Constraints') }
    if (-not $uncertainty) { $missingSections.Add('Remaining Uncertainty') }

    $isSubstantive = (-not $isNonAnswer) -and $normalizedAnswer.Length -ge 25
    $resolved = $status -eq 'resolved' -and $isSubstantive -and $missingSections.Count -eq 0

    return [PSCustomObject]@{
        status = $status
        directAnswer = $directAnswer
        evidence = $evidence
        uncertainty = $uncertainty
        missingSections = @($missingSections)
        isNonAnswer = $isNonAnswer
        isSubstantive = $isSubstantive
        resolved = $resolved
    }
}
