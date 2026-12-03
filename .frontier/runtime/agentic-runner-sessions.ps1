# Loop detection, sessions and compaction: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Loop detection (simplified hash-based)
# ---------------------------------------------------------------------------

function Get-LoopDetector {
    return @{
        history = [System.Collections.ArrayList]::new()
        windowSize = 30
        warningThreshold = 10
        circuitBreakerThreshold = 20
    }
}

function Add-LoopRecord([hashtable]$detector, [string]$toolName, [string]$paramsJson, [string]$resultSnippet) {
    $recordInput = "$toolName::$paramsJson"
    $hash = [System.Security.Cryptography.SHA256]::Create()
    $callHash = [System.BitConverter]::ToString($hash.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($recordInput))).Replace('-','').Substring(0,16)
    $resHash  = [System.BitConverter]::ToString($hash.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($resultSnippet))).Replace('-','').Substring(0,16)

    $detector.history.Add(@{ callHash = $callHash; resultHash = $resHash; tool = $toolName }) | Out-Null
    if ($detector.history.Count -gt $detector.windowSize) {
        $detector.history.RemoveAt(0)
    }
}

function Test-LoopDetection([hashtable]$detector) {
    $h = $detector.history
    if ($h.Count -eq 0) { return @{ severity = 'none'; message = '' } }

    $last = $h[$h.Count - 1]
    $streak = 0
    for ($i = $h.Count - 1; $i -ge 0; $i--) {
        if ($h[$i].callHash -eq $last.callHash -and $h[$i].resultHash -eq $last.resultHash) { $streak++ }
        else { break }
    }

    if ($streak -ge $detector.circuitBreakerThreshold) {
        return @{ severity = 'circuit_breaker'; message = "Tool '$($last.tool)' repeated $streak times with same result -- circuit breaker." }
    }
    if ($streak -ge $detector.warningThreshold) {
        return @{ severity = 'warning'; message = "Tool '$($last.tool)' repeated $streak times -- possible loop." }
    }
    return @{ severity = 'none'; message = '' }
}

# ---------------------------------------------------------------------------
# Session persistence
# ---------------------------------------------------------------------------

function Save-Session([string]$sessionId, [array]$messages, [hashtable]$meta, [string]$root) {
    $file = Get-RunnerSessionPath $sessionId $root
    [void][IO.Directory]::CreateDirectory((Split-Path $file -Parent))
    $data = @{ meta = $meta; messages = $messages }
    $json = $data | ConvertTo-Json -Depth 30 -Compress
    if ([Text.Encoding]::UTF8.GetByteCount($json) -gt 32MB) {
        throw 'Session exceeds the 32 MB persistence limit; the previous checkpoint was preserved.'
    }
    $temporary = Get-RunnerSessionPath $sessionId $root ".$([guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllText($temporary, $json, [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($temporary, $file, $true)
    } finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}

function Read-Session([string]$sessionId, [string]$root) {
    $file = Get-RunnerSessionPath $sessionId $root
    if (-not (Test-Path -LiteralPath $file)) { return $null }
    if ((Get-Item -LiteralPath $file).Length -gt 32MB) { throw 'Session exceeds the 32 MB read limit.' }
    $session = Get-Content -LiteralPath $file -Raw -Encoding utf8 | ConvertFrom-Json -Depth 30 -ErrorAction Stop
    if (-not (Get-MessageFieldValue $session 'meta') -or
        $session.messages -isnot [array] -or
        (Get-MessageFieldValue $session.meta 'sessionId') -cne $sessionId) {
        throw "Session '$sessionId' has invalid metadata or messages; existing data was preserved."
    }
    return $session
}

# ---------------------------------------------------------------------------
# Context Compaction (prevents unbounded message growth)
# ---------------------------------------------------------------------------
# Token-threshold driven behavior:
#   - Triggers when approximate prompt tokens exceed the configured threshold
#   - System messages (role='system') are NEVER pruned
#   - Prefers to keep the most recent $KeepRecent messages intact
#   - Falls back to $MinRecent when required to get back under budget
#   - Returns the compacted messages array
# ---------------------------------------------------------------------------

function Invoke-ContextCompaction {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][array]$Messages,
        [string]$Token = '',
        [string]$ModelId = '',
        [int]$KeepRecent = 40,
        [int]$MinRecent = 10,
        [double]$ThresholdPercent = $Script:COMPACTION_THRESHOLD_PERCENT
    )

    $usage = Get-ConversationTokenUsage -Messages $Messages -ModelId $ModelId -ThresholdPercent $ThresholdPercent
    if ($usage.totalTokens -le $usage.thresholdTokens) {
        return $Messages
    }

    # Separate system messages (always kept) and prior compaction summaries
    $systemMsgs = @($Messages | Where-Object { $_.role -eq 'system' })
    $summaryMsgs = @($Messages | Where-Object { Test-IsCompactionSummaryMessage -Message $_ })
    $existingSummary = ''
    if ($summaryMsgs.Count -gt 0) {
        $existingSummary = [string](Get-MessageFieldValue -Message $summaryMsgs[-1] -Name 'content')
        $existingSummary = $existingSummary -replace '^\[Context Compaction Summary\]\s*', ''
        $existingSummary = $existingSummary.Trim()
    }
    $nonSystemMsgs = @($Messages | Where-Object { $_.role -ne 'system' -and -not (Test-IsCompactionSummaryMessage -Message $_) })

    if ($nonSystemMsgs.Count -le 1) {
        return $Messages
    }

    $initialKeepCount = [Math]::Min([Math]::Max(1, $KeepRecent), $nonSystemMsgs.Count)
    $kept = @($nonSystemMsgs[($nonSystemMsgs.Count - $initialKeepCount)..($nonSystemMsgs.Count - 1)])
    $pruned = $nonSystemMsgs.Count - $initialKeepCount

    $minRecentCount = [Math]::Min([Math]::Max(1, $MinRecent), $nonSystemMsgs.Count)
    $baseSystemUsage = (Get-ConversationTokenUsage -Messages $systemMsgs -ModelId $ModelId -ThresholdPercent $ThresholdPercent).totalTokens

    $buildResult = {
        param([array]$CurrentKept, [int]$CurrentPruned, [string]$SummaryText)

        $compactionMsg = @{
            role = 'user'
            content = if ($SummaryText) {
                "[Context Compaction Summary]`n$SummaryText"
            } else {
                $currentUsage = Get-ConversationTokenUsage -Messages (@($systemMsgs) + @($CurrentKept)) -ModelId $ModelId -ThresholdPercent $ThresholdPercent
                "[Context Compaction] $CurrentPruned older messages were pruned. Approx prompt tokens: $($currentUsage.totalTokens)/$($currentUsage.contextWindow) with threshold $($currentUsage.thresholdTokens). Focus on the remaining conversation context and recorded summaries."
            }
        }

        return @($systemMsgs) + @($compactionMsg) + @($CurrentKept)
    }

    $estimatedBudget = $baseSystemUsage + $Script:COMPACTION_SUMMARY_RESERVED_TOKENS
    foreach ($message in $kept) {
        $estimatedBudget += Get-ApproxMessageTokenCount -Message $message
    }

    while ($estimatedBudget -gt $usage.thresholdTokens -and $kept.Count -gt $minRecentCount) {
        $kept = @($kept[1..($kept.Count - 1)])
        $pruned++
        $estimatedBudget = $baseSystemUsage + $Script:COMPACTION_SUMMARY_RESERVED_TOKENS
        foreach ($message in $kept) {
            $estimatedBudget += Get-ApproxMessageTokenCount -Message $message
        }
    }

    $prunedMessages = if ($pruned -gt 0) { @($nonSystemMsgs[0..($pruned - 1)]) } else { @() }
    $summaryText = Invoke-CompactionSummary -Token $Token -ModelId $ModelId -ExistingSummary $existingSummary -Messages $prunedMessages
    $result = & $buildResult $kept $pruned $summaryText
    $resultUsage = Get-ConversationTokenUsage -Messages $result -ModelId $ModelId -ThresholdPercent $ThresholdPercent

    while ($resultUsage.totalTokens -gt $resultUsage.thresholdTokens -and $kept.Count -gt $minRecentCount) {
        $kept = @($kept[1..($kept.Count - 1)])
        $pruned++
        $prunedMessages = @($nonSystemMsgs[0..($pruned - 1)])
        $summaryText = Invoke-CompactionSummary -Token $Token -ModelId $ModelId -ExistingSummary $existingSummary -Messages $prunedMessages
        $result = & $buildResult $kept $pruned $summaryText
        $resultUsage = Get-ConversationTokenUsage -Messages $result -ModelId $ModelId -ThresholdPercent $ThresholdPercent
    }

    Write-RunnerConsole "`e[90m  [COMPACTION] $pruned messages pruned ($($Messages.Count) -> $($result.Count), approx tokens $($resultUsage.totalTokens)/$($resultUsage.thresholdTokens))`e[0m"
    Add-ExecutionSummaryEvent -Type 'COMPACTION' -Message "$pruned messages pruned to stay within the token threshold." -ReplaceExisting

    return $result
}
