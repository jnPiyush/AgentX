# Session summaries: part of agentic-runner.ps1, dot-sourced in order by it.

function Get-ResearchFirstMode($Config) {
    $nested = Get-RunnerNestedConfigValue $Config 'harness' 'researchFirstMode'
    $rawValue = if ($null -ne $nested -and -not [string]::IsNullOrWhiteSpace([string]$nested)) {
        [string]$nested
    } else {
        [string](Get-RunnerConfigValue $Config 'researchFirstMode' 'off')
    }

    switch ($rawValue.Trim().ToLowerInvariant()) {
        'enforced' { return 'enforced' }
        'strict' { return 'enforced' }
        'true' { return 'enforced' }
        'advisory' { return 'advisory' }
        'on' { return 'advisory' }
        'off' { return 'off' }
        'false' { return 'off' }
        'disabled' { return 'off' }
        'none' { return 'off' }
        default { return 'off' }
    }
}

function Get-SessionSummaryCharacterLimit($Config) {
    $nested = Get-RunnerNestedConfigValue $Config 'harness' 'sessionSummaryMaxChars'
    $rawValue = if ($null -ne $nested) { $nested } else { Get-RunnerConfigValue $Config 'sessionSummaryMaxChars' $Script:DEFAULT_SESSION_SUMMARY_MAX_CHARS }
    $value = 0
    if (-not [int]::TryParse([string]$rawValue, [ref]$value)) {
        return $Script:DEFAULT_SESSION_SUMMARY_MAX_CHARS
    }

    return [Math]::Min([Math]::Max($value, 400), 4000)
}

function Get-BoundedPreview([string]$Text, [int]$MaxChars) {
    if (-not $Text) { return '' }

    $normalized = (($Text -replace "\r", '') -replace "\n{3,}", "`n`n").Trim()
    if (-not $normalized) { return '' }
    if ($normalized.Length -le $MaxChars) { return $normalized }
    if ($MaxChars -le 3) { return $normalized.Substring(0, $MaxChars) }
    return $normalized.Substring(0, $MaxChars - 3).TrimEnd() + '...'
}

function Get-MessagePreview([object]$Message, [int]$MaxChars = 320) {
    if ($null -eq $Message) { return '' }
    $content = [string](Get-MessageFieldValue -Message $Message -Name 'content')
    return Get-BoundedPreview -Text $content -MaxChars $MaxChars
}

function Get-PlainTextPreview([string]$Text, [int]$MaxChars = 220) {
    if (-not $Text) { return '' }
    $normalized = (($Text -replace "\r", '') -replace "\s+", ' ').Trim()
    if (-not $normalized) { return '' }
    if ($normalized.Length -le $MaxChars) { return $normalized }
    if ($MaxChars -le 3) { return $normalized.Substring(0, $MaxChars) }
    return $normalized.Substring(0, $MaxChars - 3).TrimEnd() + '...'
}

function Add-OrderedUniqueMatch {
    param(
        [System.Collections.Generic.List[string]]$Target,
        [string]$Value,
        [int]$MaxItems = $Script:COMPACTION_DETERMINISTIC_MAX_ITEMS
    )

    if ($null -eq $Target) { return }
    if (-not $Value) { return }
    $normalized = $Value.Trim()
    if (-not $normalized) { return }
    if ($Target.Contains($normalized)) { return }
    if ($Target.Count -ge $MaxItems) { return }
    $Target.Add($normalized)
}

function Get-DeterministicCompactionSummary {
    [CmdletBinding()]
    param(
        [string]$ExistingSummary = '',
        [Parameter(Mandatory)][array]$Messages,
        [int]$MaxChars = $Script:COMPACTION_SUMMARY_MAX_CHARS
    )

    $issueRefs = New-Object System.Collections.Generic.List[string]
    $fileRefs = New-Object System.Collections.Generic.List[string]
    $toolRefs = New-Object System.Collections.Generic.List[string]
    $highlights = New-Object System.Collections.Generic.List[string]

    foreach ($message in $Messages) {
        $content = [string](Get-MessageFieldValue -Message $message -Name 'content')
        if ($content) {
            foreach ($match in [regex]::Matches($content, '#\d+')) {
                Add-OrderedUniqueMatch -Target $issueRefs -Value $match.Value
            }

            foreach ($match in [regex]::Matches($content, '(?<![A-Za-z0-9_.-])(?:[A-Za-z0-9_.-]+[\\/])+[A-Za-z0-9_.-]+\.[A-Za-z0-9]+')) {
                Add-OrderedUniqueMatch -Target $fileRefs -Value ($match.Value -replace '\\', '/')
            }

            $preview = Get-PlainTextPreview -Text $content -MaxChars 160
            if ($preview) {
                Add-OrderedUniqueMatch -Target $highlights -Value $preview
            }
        }

        $toolCalls = Get-MessageFieldValue -Message $message -Name 'tool_calls'
        if ($null -ne $toolCalls) {
            foreach ($toolCall in @($toolCalls)) {
                $toolName = [string]$toolCall.function.name
                Add-OrderedUniqueMatch -Target $toolRefs -Value $toolName
            }
        }
    }

    $lines = @('[Context Compaction Summary]')
    if ($ExistingSummary) {
        $lines += 'Prior summary:'
        $lines += (Get-BoundedPreview -Text $ExistingSummary -MaxChars 500)
        $lines += ''
    }

    $lines += 'Deterministic facts:'
    $lines += if ($issueRefs.Count -gt 0) { "- Issues: $($issueRefs -join ', ')" } else { '- Issues: None' }
    $lines += if ($fileRefs.Count -gt 0) { "- Files: $($fileRefs -join ', ')" } else { '- Files: None' }
    $lines += if ($toolRefs.Count -gt 0) { "- Tools: $($toolRefs -join ', ')" } else { '- Tools: None' }
    if ($highlights.Count -gt 0) {
        $lines += '- Recent highlights:'
        foreach ($highlight in $highlights) {
            $lines += "  - $highlight"
        }
    } else {
        $lines += '- Recent highlights: None'
    }

    return Get-BoundedPreview -Text (($lines -join "`n").Trim()) -MaxChars $MaxChars
}

function Build-BoundedSessionSummary {
    param(
        [array]$Messages,
        [string]$FinalText = '',
        [array]$ExecutionSummaryEvents = @(),
        $PendingHumanClarification = $null,
        [int]$MaxChars = $Script:DEFAULT_SESSION_SUMMARY_MAX_CHARS
    )

    $parts = @()
    $userMessages = @($Messages | Where-Object {
        $_.role -eq 'user' -and (Get-MessageFieldValue $_ 'contextKind') -ne 'repository'
    })
    if ($userMessages.Count -gt 0) {
        $promptPreview = Get-MessagePreview -Message $userMessages[0] -MaxChars 260
        if ($promptPreview) {
            $parts += "Prompt: $promptPreview"
        }
    }

    if ($ExecutionSummaryEvents.Count -gt 0) {
        $executionSummary = Format-ExecutionSummary -Events $ExecutionSummaryEvents
        $executionPreview = Get-BoundedPreview -Text $executionSummary -MaxChars 500
        if ($executionPreview) {
            $parts += "Execution: $executionPreview"
        }
    }

    $summaryMessages = @($Messages | Where-Object { Test-IsCompactionSummaryMessage -Message $_ })
    if ($summaryMessages.Count -gt 0) {
        $summaryPreview = Get-MessagePreview -Message $summaryMessages[-1] -MaxChars 600
        if ($summaryPreview) {
            $parts += "Context: $summaryPreview"
        }
    }

    $finalPreview = Get-BoundedPreview -Text $FinalText -MaxChars 420
    if ($finalPreview) {
        $parts += "Latest Output: $finalPreview"
    }

    if ($null -ne $PendingHumanClarification) {
        $topic = [string]$PendingHumanClarification.topic
        $target = [string]$PendingHumanClarification.targetAgent
        $status = [string]$PendingHumanClarification.status
        $pendingText = if ($topic -or $target) {
            "Awaiting clarification from $target on $topic."
        } else {
            'Awaiting human clarification.'
        }
        if ($status) {
            $pendingText += " Status: $status."
        }
        $parts += "Pending: $pendingText"
    }

    if ($parts.Count -eq 0) {
        return ''
    }

    return Get-BoundedPreview -Text ($parts -join "`n`n") -MaxChars $MaxChars
}
