# Frontier CLI module 'lessons-query': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# LESSONS: Learning pipeline management
# ---------------------------------------------------------------------------

function Invoke-LessonsCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'list' }
    # Shift subargs past the action for lesson subcommands
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })
    
    switch ($action) {
        'list'    { Invoke-LessonsList }
        'query'   { Invoke-LessonsQuery }
        'show'    { Invoke-LessonsShow }
        'promote' { Invoke-LessonsPromote }
        'archive' { Invoke-LessonsArchive }
        'stats'   { Invoke-LessonsStats }
        'clean'   { Invoke-LessonsClean }
        default   { Write-CliOutput "Unknown lessons action: $action"; Invoke-LessonsHelp }
    }
}

function Invoke-LessonsList {
    $globalLessonsDir = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile)) '.frontier' 'lessons'
    
    $projectLessons = @()
    $globalLessons = @()
    
    # Read project lessons
    if (Test-Path $lessonsDir) {
        foreach ($file in (Get-ChildItem $lessonsDir -Filter '*.jsonl' -ErrorAction SilentlyContinue)) {
            try {
                $content = Get-Content $file.FullName -Encoding utf8
                foreach ($line in $content) {
                    if ($line.Trim()) {
                        $lesson = $line | ConvertFrom-Json
                        $lesson | Add-Member -NotePropertyName '__source' -NotePropertyValue 'project' -Force
                        $projectLessons += $lesson
                    }
                }
            } catch { Write-Verbose "Could not read project lesson file: $_" }
        }
    }

    # Read global lessons (top 5 for overview)
    if (Test-Path $globalLessonsDir) {
        foreach ($file in (Get-ChildItem $globalLessonsDir -Filter '*.jsonl' -ErrorAction SilentlyContinue | Select-Object -First 3)) {
            try {
                $content = Get-Content $file.FullName -Encoding utf8 | Select-Object -Last 5
                foreach ($line in $content) {
                    if ($line.Trim()) {
                        $lesson = $line | ConvertFrom-Json
                        $lesson | Add-Member -NotePropertyName '__source' -NotePropertyValue 'global' -Force
                        $globalLessons += $lesson
                    }
                }
            } catch { Write-Verbose "Could not read global lesson file: $_" }
        }
    }
    
    $allLessons = @($projectLessons) + @($globalLessons)
    
    if ($Script:JsonOutput) {
        $allLessons | ConvertTo-Json -Depth 5
        return
    }
    
    if ($allLessons.Count -eq 0) {
        Write-CliOutput "$($C.y)No lessons found. Lessons are extracted automatically from agent sessions.$($C.n)"
        return
    }
    
    Write-CliOutput "`n$($C.c)  Lessons Learned Overview$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    Write-CliOutput "  Project lessons: $(@($projectLessons).Count)"
    Write-CliOutput "  Global lessons:  $(@($globalLessons).Count) (showing sample)"
    Write-CliOutput ""
    
    # Group by category and show recent
    $byCategory = @{}
    foreach ($lesson in ($allLessons | Sort-Object updatedAt -Descending | Select-Object -First 10)) {
        if (-not $byCategory[$lesson.category]) {
            $byCategory[$lesson.category] = @()
        }
        $byCategory[$lesson.category] += $lesson
    }
    
    foreach ($category in $byCategory.Keys) {
        $categoryLessons = @($byCategory[$category])
        Write-CliOutput "$($C.w)  $($category.ToUpper()) ($($categoryLessons.Count)):$($C.n)"
        foreach ($lesson in ($categoryLessons | Select-Object -First 3)) {
            $source = if ($lesson.__source -eq 'project') { '' } else { ' (global)' }
            $confidence = $lesson.confidence
            $cc = switch ($confidence) { 'high' { $C.g } 'medium' { $C.y } 'low' { $C.d } }
            Write-CliOutput "    $cc[$confidence]$($C.n) $($lesson.pattern)$source"
        }
        Write-CliOutput ""
    }
    
    Write-CliOutput "$($C.d)Use 'frontier lessons query' for specific searches or 'frontier lessons show <id>' for details.$($C.n)"
}

# ---------------------------------------------------------------------------
# Curated-learning retrieval helpers (pure; file-local to the CLI)
# Source of truth: memories/conventions.md, decisions.md, pitfalls.md
# Bullet format: '- YYYY-MM-DD: <text>' (date optional)
# ---------------------------------------------------------------------------

function Get-CliLearningStopWords {
    return @(
        'the','and','for','with','that','this','from','have','has','was','were','are',
        'you','your','our','out','use','using','used','into','not','but','all','any',
        'can','via','per','its','it','of','to','in','on','is','as','by','or','be','at','a','an'
    )
}

function ConvertTo-CliLearningTokens {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    $stop = Get-CliLearningStopWords
    $lower = $Text.ToLowerInvariant()
    $parts = [regex]::Split($lower, '[^a-z0-9]+') | Where-Object { $_.Length -ge 3 -and ($stop -notcontains $_) }
    return @($parts | Select-Object -Unique)
}

function Get-CliCuratedLearnings {
    param([string]$Root)
    $entries = New-Object 'System.Collections.Generic.List[object]'
    $memDir = Join-Path $Root 'memories'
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
                $entries.Add([PSCustomObject]@{
                    text     = $text
                    category = $category
                    date     = $date
                    source   = "memories/$name"
                }) | Out-Null
            }
        }
    }
    return $entries.ToArray()
}

function Select-CliRankedLearnings {
    param(
        [object[]]$Entries,
        [string]$Query,
        [int]$Limit = 10
    )
    if (-not $Entries -or $Entries.Count -eq 0) { return @() }
    $queryTokens = @(ConvertTo-CliLearningTokens $Query)
    $scored = foreach ($e in $Entries) {
        $score = 0
        if ($queryTokens.Count -gt 0) {
            $tokens = @(ConvertTo-CliLearningTokens $e.text)
            $lowerText = $e.text.ToLowerInvariant()
            foreach ($qt in $queryTokens) {
                if ($tokens -contains $qt) { $score += 2 }
                elseif ($lowerText.Contains($qt)) { $score += 1 }
            }
        }
        [PSCustomObject]@{
            text = $e.text; category = $e.category; date = $e.date; source = $e.source; score = $score
        }
    }
    if ($queryTokens.Count -eq 0) {
        $ranked = $scored | Sort-Object -Property @{ Expression = { $_.date }; Descending = $true }
    } else {
        $ranked = $scored |
            Where-Object { $_.score -gt 0 } |
            Sort-Object -Property @{ Expression = { $_.score }; Descending = $true }, @{ Expression = { $_.date }; Descending = $true }
    }
    return @($ranked | Select-Object -First $Limit)
}

function Invoke-LessonsQuery {
    $category = Get-Flag @('-c', '--category')
    $pattern  = Get-Flag @('-p', '--pattern')
    # Accepted for backward compatibility (advisory only in the curated-learning model)
    $null = Get-Flag @('--confidence')
    $null = Get-Flag @('-t', '--tag')
    $limitRaw = Get-Flag @('-l', '--limit')
    $limit = 10
    if ($limitRaw) { [void][int]::TryParse($limitRaw, [ref]$limit) }
    if ($limit -le 0) { $limit = 10 }

    # Collect positional query terms (anything that is not a known flag or its value)
    $valueFlags = @('-c', '--category', '-p', '--pattern', '-l', '--limit', '-t', '--tag', '--confidence')
    $positional = New-Object 'System.Collections.Generic.List[string]'
    for ($i = 0; $i -lt $Script:SubArgs.Count; $i++) {
        $tok = $Script:SubArgs[$i]
        if ($tok -match '^-') {
            if ($valueFlags -contains $tok) { $i++ }
            continue
        }
        $positional.Add($tok) | Out-Null
    }

    $queryParts = New-Object 'System.Collections.Generic.List[string]'
    if ($pattern) { $queryParts.Add($pattern) | Out-Null }
    foreach ($p in $positional) { $queryParts.Add($p) | Out-Null }
    $query = ($queryParts -join ' ').Trim()

    if (-not $query -and -not $category) {
        Write-CliOutput "`n$($C.c)  Query Curated Learnings$($C.n)"
        Write-CliOutput "$($C.w)  Usage:$($C.n)"
        Write-CliOutput "    frontier lessons query <terms>"
        Write-CliOutput "    frontier lessons query -p 'loop gate' -l 5"
        Write-CliOutput "    frontier lessons query timeout -c pitfalls"
        Write-CliOutput "`n$($C.w)  Sources:$($C.n)"
        Write-CliOutput "    memories/conventions.md, memories/decisions.md, memories/pitfalls.md"
        Write-CliOutput "`n$($C.w)  Categories (-c):$($C.n)"
        Write-CliOutput "    conventions, decisions, pitfalls"
        Write-CliOutput ""
        return
    }

    $entries = @(Get-CliCuratedLearnings -Root $Script:ROOT)
    if ($category) {
        $entries = @($entries | Where-Object { $_.category -ieq $category })
    }
    $results = @(Select-CliRankedLearnings -Entries $entries -Query $query -Limit $limit)

    if ($Script:JsonOutput) {
        $payload = [PSCustomObject]@{
            query    = $query
            category = $category
            count    = $results.Count
            results  = @($results)
        }
        Write-CliOutput ($payload | ConvertTo-Json -Depth 5)
        return
    }

    if ($results.Count -eq 0) {
        $label = if ($query) { "'$query'" } else { "category '$category'" }
        Write-CliOutput "$($C.y)No curated learnings matched $label.$($C.n)"
        Write-CliOutput "$($C.d)Sources scanned: memories/conventions.md, memories/decisions.md, memories/pitfalls.md$($C.n)"
        return
    }

    $header = if ($query) { "query: $query" } else { "category: $category" }
    Write-CliOutput "`n$($C.c)  Curated Learnings$($C.n) $($C.d)($header, top $($results.Count))$($C.n)"
    foreach ($r in $results) {
        $datePart = if ($r.date) { "$($C.d)$($r.date)$($C.n) " } else { '' }
        $catTag = "$($C.b)[$($r.category)]$($C.n)"
        Write-CliOutput "  $catTag $datePart$($r.text)"
    }
    Write-CliOutput ""
}

function Invoke-LessonsShow {
    $id = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { '' }
    if (-not $id) {
        Write-CliOutput "Usage: frontier lessons show <lesson-id>"
        return
    }
    
    # Search for lesson by ID
    Write-CliOutput "$($C.y)Show lesson by ID uses /memories/*.md files in v8.0.0.$($C.n)"
    Write-CliOutput "$($C.d)Check /memories/ for cross-session decisions and pitfalls.$($C.n)"
}
