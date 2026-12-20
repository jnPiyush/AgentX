# Curated learnings: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Curated-learning retrieval (learning loop)
# Reads curated learnings from memories/*.md and ranks them by keyword
# overlap with the active task prompt so the most relevant prior learnings
# can be injected into the system prompt. Pure + file-local to the runner.
# ---------------------------------------------------------------------------

function Get-RunnerLearningStopWords {
    return @(
        'the','and','for','with','that','this','from','have','has','was','were','are',
        'you','your','our','out','use','using','used','into','not','but','all','any',
        'can','via','per','its','it','of','to','in','on','is','as','by','or','be','at','a','an'
    )
}

function ConvertTo-RunnerLearningTokens {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    $stop = Get-RunnerLearningStopWords
    $lower = $Text.ToLowerInvariant()
    $parts = [regex]::Split($lower, '[^a-z0-9]+') | Where-Object { $_.Length -ge 3 -and ($stop -notcontains $_) }
    return @($parts | Select-Object -Unique)
}

function Get-RunnerCuratedLearnings {
    param([string]$WorkspaceRoot)
    $entries = New-Object 'System.Collections.Generic.List[object]'
    $memDir = Join-Path $WorkspaceRoot 'memories'
    foreach ($name in @('conventions.md', 'decisions.md', 'pitfalls.md')) {
        $path = Join-Path $memDir $name
        if (-not (Test-Path $path)) { continue }
        $category = [System.IO.Path]::GetFileNameWithoutExtension($name)
        $lines = Get-Content $path -ErrorAction SilentlyContinue
        foreach ($line in $lines) {
            if ($line -match '^\s*-\s+(.+?)\s*$') {
                $text = $Matches[1].Trim()
                if ([string]::IsNullOrWhiteSpace($text)) { continue }
                $date = ''
                if ($text -match '^(\d{4}-\d{2}-\d{2})\s*:\s*(.+)$') {
                    $date = $Matches[1]
                    $text = $Matches[2].Trim()
                }
                $entries.Add([PSCustomObject]@{ text = $text; category = $category; date = $date }) | Out-Null
            }
        }
    }
    return $entries.ToArray()
}

function Get-RunnerRelevantLearnings {
    param(
        [string]$WorkspaceRoot,
        [string]$Query,
        [int]$Limit = 5
    )
    $queryTokens = @(ConvertTo-RunnerLearningTokens $Query)
    if ($queryTokens.Count -eq 0) { return @() }
    $entries = @(Get-RunnerCuratedLearnings -WorkspaceRoot $WorkspaceRoot)
    if ($entries.Count -eq 0) { return @() }
    $scored = foreach ($e in $entries) {
        $tokens = @(ConvertTo-RunnerLearningTokens $e.text)
        $lowerText = $e.text.ToLowerInvariant()
        $score = 0
        foreach ($qt in $queryTokens) {
            if ($tokens -contains $qt) { $score += 2 }
            elseif ($lowerText.Contains($qt)) { $score += 1 }
        }
        [PSCustomObject]@{ text = $e.text; category = $e.category; date = $e.date; score = $score }
    }
    $ranked = $scored |
        Where-Object { $_.score -gt 0 } |
        Sort-Object -Property @{ Expression = { $_.score }; Descending = $true }, @{ Expression = { $_.date }; Descending = $true }
    return @($ranked | Select-Object -First $Limit)
}
