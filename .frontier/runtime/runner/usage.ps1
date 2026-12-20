# Usage ledger and compaction summaries: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Usage ledger: provider-reported tokens for every model call in a run
# ---------------------------------------------------------------------------
# Totals count only what providers report. A call without usage stays unknown, so a
# summary with unreported calls is a lower bound, never an estimate shown as measured.
# Records use the call shape accepted by scripts/budget.ps1 for cost estimates.

function ConvertTo-UsageTokenCount($Value) {
    if ($null -eq $Value -or $Value -is [bool] -or $Value -is [string]) { return $null }
    $parsed = [long]0
    if (-not [long]::TryParse([string]$Value, [ref]$parsed) -or $parsed -lt 0) { return $null }
    return $parsed
}

function ConvertFrom-AnthropicUsage($Usage) {
    # Anthropic input_tokens excludes cache reads and writes; prompt_tokens covers all input.
    # A missing cache counter means no cache activity was billed; a malformed one is unknown.
    $inputCount = ConvertTo-UsageTokenCount (Get-MessageFieldValue $Usage 'input_tokens')
    $outputCount = ConvertTo-UsageTokenCount (Get-MessageFieldValue $Usage 'output_tokens')
    if ($null -eq $inputCount -or $null -eq $outputCount) { return $null }
    $rawCacheRead = Get-MessageFieldValue $Usage 'cache_read_input_tokens'
    $rawCacheWrite = Get-MessageFieldValue $Usage 'cache_creation_input_tokens'
    $cacheRead = if ($null -eq $rawCacheRead) { [long]0 } else { ConvertTo-UsageTokenCount $rawCacheRead }
    $cacheWrite = if ($null -eq $rawCacheWrite) { [long]0 } else { ConvertTo-UsageTokenCount $rawCacheWrite }
    if ($null -eq $cacheRead -or $null -eq $cacheWrite) { return $null }
    $prompt = $inputCount + $cacheRead + $cacheWrite
    return [PSCustomObject]@{
        prompt_tokens = $prompt
        completion_tokens = $outputCount
        total_tokens = $prompt + $outputCount
        prompt_tokens_details = [PSCustomObject]@{ cached_tokens = $cacheRead }
        cache_write_tokens = $cacheWrite
    }
}

function Start-UsageLedger($TokenBudget = $null, [string]$JournalPath = '') {
    $parent = $Script:CurrentUsageLedger
    $Script:CurrentUsageLedger = [PSCustomObject]@{
        parent = $parent
        # Delegated runs draw on the outermost run's budget instead of a fresh one.
        tokenBudget = if ($null -ne $parent) { $parent.tokenBudget } else { $TokenBudget }
        # Delegated runs append to the outermost run's journal, matching the merged ledger export.
        journalPath = if ($null -ne $parent) { Get-MessageFieldValue $parent 'journalPath' } else { $JournalPath }
        calls = [System.Collections.Generic.List[object]]::new()
    }
    return $Script:CurrentUsageLedger
}

function Get-TokenBudgetStatus {
    # Spend covers the whole active ledger chain: a delegated run's calls merge into its
    # parent only when it stops, so each ledger in the chain holds distinct calls.
    $ledger = $Script:CurrentUsageLedger
    if ($null -eq $ledger -or $null -eq $ledger.tokenBudget) {
        return [PSCustomObject]@{ budget = $null; spent = $null; unreported = 0; reached = $false }
    }
    $spent = [long]0
    $unreported = 0
    for ($node = $ledger; $null -ne $node; $node = $node.parent) {
        $summary = Get-UsageLedgerSummary $node
        $spent += $summary.totalTokens
        $unreported += $summary.calls - $summary.reportedCalls
    }
    return [PSCustomObject]@{ budget = [long]$ledger.tokenBudget; spent = $spent; unreported = $unreported; reached = $spent -ge $ledger.tokenBudget }
}

function Invoke-TokenBudgetCheck([string]$Stage = '') {
    # Reports and returns the stop message once reported spend reaches the budget.
    $status = Get-TokenBudgetStatus
    if (-not $status.reached) { return $null }
    $where = if ($Stage) { " $Stage" } else { '' }
    $message = "Token budget reached$($where): $($status.spent) of $($status.budget) provider-reported tokens used."
    Write-RunnerConsole "`e[33m  [TOKEN BUDGET] $message`e[0m"
    Add-ExecutionSummaryEvent -Type 'TOKEN BUDGET' -Message $message -ReplaceExisting
    return $message
}

function Register-LlmUsage($Response, [string]$ModelId, [string]$Purpose, $DurationMs = $null) {
    $ledger = $Script:CurrentUsageLedger
    if ($null -eq $ledger) { return }
    $usage = Get-MessageFieldValue $Response 'usage'
    $inputTokens = ConvertTo-UsageTokenCount (Get-MessageFieldValue $usage 'prompt_tokens')
    $outputTokens = ConvertTo-UsageTokenCount (Get-MessageFieldValue $usage 'completion_tokens')
    $cacheRead = ConvertTo-UsageTokenCount (Get-MessageFieldValue (Get-MessageFieldValue $usage 'prompt_tokens_details') 'cached_tokens')
    # OpenAI-compatible usage has no cache-write category; Anthropic conversions report one.
    $rawCacheWrite = Get-MessageFieldValue $usage 'cache_write_tokens'
    $cacheWrite = if ($null -eq $rawCacheWrite) { [long]0 } else { ConvertTo-UsageTokenCount $rawCacheWrite }
    $Script:UsageCallSequence++
    $record = [ordered]@{ id = "$Purpose-$($Script:UsageCallSequence)"; model = $ModelId }
    if ($null -ne $inputTokens) {
        $record.inputTokens = $inputTokens
        # Cache subsets are kept only when both are known and fit inside the input total.
        if ($null -ne $cacheRead -and $null -ne $cacheWrite -and ($cacheRead + $cacheWrite) -le $inputTokens) {
            $record.cacheReadTokens = $cacheRead
            $record.cacheWriteTokens = $cacheWrite
        }
    }
    if ($null -ne $outputTokens) { $record.outputTokens = $outputTokens }
    $reported = ($null -ne $inputTokens -and $null -ne $outputTokens)
    $ledger.calls.Add([PSCustomObject]@{
        purpose = $Purpose
        reported = $reported
        record = [PSCustomObject]$record
    })
    Add-UsageJournalEntry (Get-MessageFieldValue $ledger 'journalPath') $Purpose $reported $record $DurationMs
}

function Add-UsageJournalEntry([string]$Path, [string]$Purpose, [bool]$Reported, $Record, $DurationMs) {
    # One JSON line per model call, written as it happens so a crashed run keeps its usage.
    # Token counts and timing only; prompt and response content are never written.
    if (-not $Path -or $Script:UsageJournalFailed) { return }
    $entry = [ordered]@{ at = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss.fffZ'); purpose = $Purpose; reported = $Reported }
    foreach ($key in $Record.Keys) { $entry[$key] = $Record[$key] }
    if ($null -ne $DurationMs) { $entry.durationMs = [Math]::Round([double]$DurationMs, 1) }
    try {
        [void][IO.Directory]::CreateDirectory((Split-Path $Path -Parent))
        [IO.File]::AppendAllText($Path, (([PSCustomObject]$entry | ConvertTo-Json -Compress -Depth 4) + "`n"), [Text.UTF8Encoding]::new($false))
    } catch {
        $Script:UsageJournalFailed = $true
        Write-RunnerConsole "`e[33m  [WARN] Usage journal write failed; continuing without it: $($_.Exception.Message)`e[0m"
    }
}

function Get-UsageLedgerSummary($Ledger) {
    $calls = @($Ledger.calls)
    $reported = @($calls | Where-Object { $_.reported })
    $sumField = {
        param($Items, [string]$Field)
        $total = [long]0
        foreach ($item in $Items) {
            $value = Get-MessageFieldValue $item.record $Field
            if ($null -ne $value) { $total += [long]$value }
        }
        $total
    }
    $byPurpose = [ordered]@{}
    foreach ($group in @($calls | Group-Object purpose)) {
        $groupReported = @($group.Group | Where-Object { $_.reported })
        $byPurpose[$group.Name] = [PSCustomObject]@{
            calls = $group.Count
            reportedCalls = $groupReported.Count
            totalTokens = (& $sumField $groupReported 'inputTokens') + (& $sumField $groupReported 'outputTokens')
        }
    }
    $inputTokens = & $sumField $reported 'inputTokens'
    $outputTokens = & $sumField $reported 'outputTokens'
    return [PSCustomObject]@{
        calls = $calls.Count
        reportedCalls = $reported.Count
        complete = ($calls.Count -eq $reported.Count)
        inputTokens = $inputTokens
        cacheReadTokens = & $sumField $reported 'cacheReadTokens'
        outputTokens = $outputTokens
        totalTokens = $inputTokens + $outputTokens
        byPurpose = [PSCustomObject]$byPurpose
        records = @($calls | ForEach-Object { $_.record })
    }
}

function Stop-UsageLedger($Ledger) {
    # Delegated runs (clarification responders) are paid for by the parent run.
    $Script:CurrentUsageLedger = $Ledger.parent
    if ($null -ne $Ledger.parent) {
        foreach ($call in $Ledger.calls) { $Ledger.parent.calls.Add($call) }
    }
    return Get-UsageLedgerSummary $Ledger
}

function Format-UsageSummary($Summary) {
    if ($Summary.calls -eq 0) { return 'no model calls' }
    if ($Summary.reportedCalls -eq 0) { return "provider reported no usage for $($Summary.calls) call(s)" }
    $cachedKnown = @($Summary.records | Where-Object { $null -ne (Get-MessageFieldValue $_ 'cacheReadTokens') }).Count -gt 0
    $cached = if ($cachedKnown) { " (cached $($Summary.cacheReadTokens))" } else { '' }
    $text = "in=$($Summary.inputTokens)$cached out=$($Summary.outputTokens) total=$($Summary.totalTokens) over $($Summary.calls) call(s)"
    if (-not $Summary.complete) {
        $text += "; $($Summary.calls - $Summary.reportedCalls) call(s) unreported, so totals are a lower bound"
    }
    return $text
}

function Get-RunnerTokenBudget($Config) {
    $raw = Get-RunnerNestedConfigValue $Config 'harness' 'tokenBudget'
    if ($null -eq $raw) { return $null }
    $parsed = [long]0
    if ($raw -isnot [bool] -and [long]::TryParse([string]$raw, [ref]$parsed) -and $parsed -gt 0) { return $parsed }
    Write-RunnerConsole "`e[33m  [WARN] Ignoring harness.tokenBudget '$raw'; expected a positive integer.`e[0m"
    return $null
}

function Save-UsageLedger([string]$SessionId, $Summary, [string]$Root) {
    # Budget-compatible export: frontier budget -File <this file> after adding rates.
    if ($Summary.calls -eq 0) { return $null }
    $file = Get-RunnerSessionPath $SessionId $Root '.usage.json'
    [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
    [PSCustomObject]@{ version = 1; calls = @($Summary.records) } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $file -Encoding utf8
    return $file
}

function Test-IsCompactionSummaryMessage([object]$Message) {
    if ($null -eq $Message) { return $false }
    $content = Get-MessageFieldValue -Message $Message -Name 'content'
    if (-not ($content -is [string])) { return $false }
    return $content.StartsWith('[Context Compaction Summary]')
}

function Convert-CompactionMessageToTranscriptLine {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][object]$Message,
        [int]$MaxChars = 500
    )

    $role = Get-MessageFieldValue -Message $Message -Name 'role'
    if (-not $role) { $role = 'unknown' }

    $parts = New-Object System.Collections.Generic.List[string]
    $content = Get-MessageFieldValue -Message $Message -Name 'content'
    if ($content -is [string]) {
        $normalized = (($content -replace "\r", '') -replace "\n+", ' ').Trim()
        if ($normalized) { $parts.Add($normalized) }
    } elseif ($null -ne $content) {
        try {
            $json = $content | ConvertTo-Json -Depth 10 -Compress
            if ($json) { $parts.Add($json) }
        } catch {
            $parts.Add(([string]$content).Trim())
        }
    }

    $toolCalls = Get-MessageFieldValue -Message $Message -Name 'tool_calls'
    if ($null -ne $toolCalls) {
        try {
            $toolJson = $toolCalls | ConvertTo-Json -Depth 10 -Compress
            if ($toolJson) { $parts.Add("tool_calls=$toolJson") }
        } catch {
            $parts.Add('tool_calls=[unavailable]') }
    }

    $name = Get-MessageFieldValue -Message $Message -Name 'name'
    if ($name) { $parts.Add("name=$name") }

    $toolCallId = Get-MessageFieldValue -Message $Message -Name 'tool_call_id'
    if ($toolCallId) { $parts.Add("tool_call_id=$toolCallId") }

    $text = (($parts -join ' | ') -replace '\s+', ' ').Trim()
    if (-not $text) { $text = '(no content)' }
    if ($text.Length -gt $MaxChars) {
        $text = $text.Substring(0, $MaxChars).TrimEnd() + '...'
    }

    return "[$role] $text"
}

function Get-CompactionTranscript {
    [CmdletBinding()]
    param(
        [string]$ExistingSummary = '',
        [Parameter(Mandatory)][array]$Messages,
        [int]$MaxChars = $Script:COMPACTION_SUMMARY_MAX_SOURCE_CHARS
    )

    $lines = New-Object System.Collections.Generic.List[string]
    if ($ExistingSummary) {
        $lines.Add('[Previous Compaction Summary]')
        $lines.Add($ExistingSummary.Trim())
        $lines.Add('')
    }

    $lines.Add('[Pruned Conversation Transcript]')
    foreach ($message in $Messages) {
        $lines.Add((Convert-CompactionMessageToTranscriptLine -Message $message))
    }

    $text = ($lines -join "`n").Trim()
    if ($text.Length -le $MaxChars) {
        return $text
    }

    $headChars = [int][Math]::Floor(($MaxChars - 64) / 2)
    $tailChars = [int][Math]::Max(0, $MaxChars - $headChars - 64)
    $head = $text.Substring(0, [Math]::Min($headChars, $text.Length)).TrimEnd()
    $tailStart = [Math]::Max(0, $text.Length - $tailChars)
    $tail = $text.Substring($tailStart).TrimStart()
    return ($head + "`n...[compaction transcript truncated]...`n" + $tail).Trim()
}

function Invoke-CompactionSummary {
    [CmdletBinding()]
    param(
        [string]$Token,
        [string]$ModelId,
        [string]$ExistingSummary = '',
        [Parameter(Mandatory)][array]$Messages,
        [int]$MaxSummaryChars = $Script:COMPACTION_SUMMARY_MAX_CHARS
    )

    if (-not $ModelId) {
        return Get-DeterministicCompactionSummary -ExistingSummary $ExistingSummary -Messages $Messages -MaxChars $MaxSummaryChars
    }

    if (-not $Messages -or $Messages.Count -eq 0) {
        return $ExistingSummary
    }

    # A spent token budget allows no further model calls, summaries included.
    if (-not $Token -or (Get-TokenBudgetStatus).reached) {
        return Get-DeterministicCompactionSummary -ExistingSummary $ExistingSummary -Messages $Messages -MaxChars $MaxSummaryChars
    }

    $transcript = Get-CompactionTranscript -ExistingSummary $ExistingSummary -Messages $Messages
    if (-not $transcript) {
        return $ExistingSummary
    }

    $summaryMessages = @(
        @{
            role = 'system'
            content = @"
You are compacting prior Frontier conversation history.
Return ASCII only.
Summarize the supplied transcript into these exact sections:
- Decisions
- Preferences
- Constraints
- Open Questions
- Current State
- Important References
Rules:
- Preserve concrete facts only.
- Keep file paths, issue numbers, agent names, and model names when present.
- Do not invent missing details.
- Use '- None' when a section has no meaningful content.
- Keep the total response under $MaxSummaryChars characters.
"@
        },
        @{
            role = 'user'
            content = "Summarize this compacted conversation context for future continuation:`n`n$transcript"
        }
    )

    try {
        $response = Invoke-LlmChat -token $Token -modelId $ModelId -messages $summaryMessages -tools @() -maxTokens 700
        Register-LlmUsage -Response $response -ModelId $ModelId -Purpose 'compaction'
        $summaryText = [string]($response.choices[0].message.content)
        if (-not $summaryText) { return '' }
        $summaryText = (($summaryText -replace "\r", '') -replace "\n{3,}", "`n`n").Trim()
        if ($summaryText.Length -gt $MaxSummaryChars) {
            $summaryText = $summaryText.Substring(0, $MaxSummaryChars).TrimEnd() + '...'
        }
        return $summaryText
    } catch {
        Write-RunnerConsole "`e[90m  [COMPACTION WARN] Summary generation failed; using deterministic fallback summary. $_`e[0m"
        Add-ExecutionSummaryEvent -Type 'WARN' -Message 'Compaction summary generation failed; used deterministic fallback summary.' -ReplaceExisting
        return Get-DeterministicCompactionSummary -ExistingSummary $ExistingSummary -Messages $Messages -MaxChars $MaxSummaryChars
    }
}
