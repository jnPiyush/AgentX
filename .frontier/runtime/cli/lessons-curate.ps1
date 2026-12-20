# Frontier CLI module 'lessons-curate': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Invoke-LessonsPromote {
    # Auto-promote LEARNING-*.md artifacts whose frontmatter shows
    # confidence >= threshold and observations >= minObservations.
    #
    # Usage:
    #   frontier lessons promote                    # scan + report; promote >= 0.8 with >= 3 obs
    #   frontier lessons promote --dry-run          # report only
    #   frontier lessons promote --threshold 0.7    # custom threshold
    #   frontier lessons promote <id>               # promote a single LEARNING-<id> regardless of threshold

    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
    $singleId = if ($Script:SubArgs.Count -gt 0 -and $Script:SubArgs[0] -notmatch '^-') { $Script:SubArgs[0] } else { $null }
    $dryRun   = Test-Flag @('--dry-run','-d')
    $thresh   = [double](Get-Flag @('--threshold') | ForEach-Object { if ($_) { $_ } else { '0.8' } } | Select-Object -First 1)
    if (-not $thresh) { $thresh = 0.8 }
    $minObs   = [int](Get-Flag @('--min-observations') | ForEach-Object { if ($_) { $_ } else { '3' } } | Select-Object -First 1)
    if (-not $minObs) { $minObs = 3 }

    function Assert-LearningPath([string]$File) {
        if (Test-FrontierPathWithin $Script:ROOT $File) {
            [void](Resolve-LoopEngineeringPath $Script:ROOT ([IO.Path]::GetRelativePath($Script:ROOT, $File)))
        } else { Assert-FrontierStatePath $File }
    }

    $learningDir = Join-Path $Script:ROOT 'docs/artifacts/learnings'
    Assert-LearningPath $learningDir
    if (-not (Test-Path $learningDir)) {
        Write-CliOutput "$($C.y)No docs/artifacts/learnings directory found.$($C.n)"
        return
    }

    $files = @(Get-ChildItem -LiteralPath $learningDir -File -Filter 'LEARNING-*.md' | Sort-Object Name)
    if ($singleId) {
        $files = $files | Where-Object { $_.Name -match "LEARNING-$([regex]::Escape($singleId))\.md$" }
        if (-not $files) {
            Write-CliOutput "$($C.r)No file matches LEARNING-$singleId.md$($C.n)"
            return
        }
    }

    $conventionsFile = Join-Path $Script:ROOT 'memories/conventions.md'
    Assert-LearningPath $conventionsFile
    $promoted = New-Object 'System.Collections.Generic.List[object]'
    $skipped  = New-Object 'System.Collections.Generic.List[object]'
    $watch = [Diagnostics.Stopwatch]::StartNew()

    function Invoke-LearningYaml([string]$Text, [switch]$Promote) {
        if ($Text.Length -gt 16384) { throw 'Learning frontmatter exceeds 16 KiB; save a smaller learning.' }
        $parser = Resolve-FrontierRuntimeScript 'scripts/parse-yaml.js'
        if (-not $parser) { throw 'Learning promotion requires scripts/parse-yaml.js from the Frontier runtime.' }
        $remaining = 30000 - [int]$watch.ElapsedMilliseconds
        if ($remaining -le 0) { throw 'Lesson promotion time budget reached. Completed writes are retained; retry a specific learning ID.' }
        $start = [Diagnostics.ProcessStartInfo]::new('node')
        $start.StandardInputEncoding = [Text.UTF8Encoding]::new($false)
        $start.StandardOutputEncoding = [Text.UTF8Encoding]::new($false)
        $start.StandardErrorEncoding = [Text.UTF8Encoding]::new($false)
        $start.ArgumentList.Add($parser)
        if ($Promote) { $start.ArgumentList.Add('--promote') }
        $result = Invoke-LoopCheckProcess -StartInfo $start -InputText $Text -TimeoutMilliseconds ([Math]::Min(10000, $remaining))
        if ($result.exitCode -ne 0) { throw "Learning YAML processing failed: $($result.output)" }
        return $result.stdout
    }

    function Write-LearningText([string]$File, [string]$Text, [AllowNull()][object]$ExpectedText) {
        Assert-LearningPath $File
        $directory = Split-Path $File -Parent
        [void][IO.Directory]::CreateDirectory($directory)
        $temporary = "$File.$([guid]::NewGuid().ToString('N')).tmp"
        try {
            [IO.File]::WriteAllText($temporary, $Text, [Text.UTF8Encoding]::new($false))
            Assert-LearningPath $File
            if ($null -ne $ExpectedText -and
                (-not [IO.File]::Exists($File) -or [IO.File]::ReadAllText($File) -cne $ExpectedText)) {
                throw "Learning or memory changed during promotion: $File. Defer this save and retry with current content."
            }
            [IO.File]::Move($temporary, $File, ($null -ne $ExpectedText))
        } finally {
            if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
        }
    }

    $lease = $null
    if (-not $dryRun) {
        $lockPath = Join-Path $Script:FRONTIER_STATE_DIR 'state/lesson-promotion.lock'
        Assert-LearningPath $lockPath
        [void][IO.Directory]::CreateDirectory((Split-Path $lockPath -Parent))
        try { $lease = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None) }
        catch [IO.IOException] { throw 'Another lesson promotion is active. Defer this save and retry later; no lesson was marked saved.' }
    }

    try {
    foreach ($f in $files) {
        Assert-LearningPath $f.FullName
        if ($f.Length -gt 1MB) { throw "Learning exceeds 1 MiB: $($f.Name)" }
        $raw = [IO.File]::ReadAllText($f.FullName)
        if (-not $raw) { continue }
        # Parse frontmatter
        $fm = @{}
        $frontmatterMatch = [regex]::Match($raw, '(?s)\A---[ \t]*\r?\n(?<yaml>.*?)\r?\n---[ \t]*(?:\r?\n|\z)')
        if ($frontmatterMatch.Success) {
            $block = $frontmatterMatch.Groups['yaml'].Value
            $json = Invoke-LearningYaml $block
            $fm = $json | ConvertFrom-Json -AsHashtable
        }
        $confidence = 0.0
        $observations = 1
        if ($fm.ContainsKey('confidence') -and
            (-not [double]::TryParse([string]$fm['confidence'], [Globalization.NumberStyles]::Float,
                [Globalization.CultureInfo]::InvariantCulture, [ref]$confidence) -or
                -not [double]::IsFinite($confidence) -or $confidence -lt 0 -or $confidence -gt 1)) {
            throw "Invalid learning confidence in $($f.Name). Expected a number between 0 and 1."
        }
        if ($fm.ContainsKey('observations') -and
            (-not [int]::TryParse([string]$fm['observations'], [ref]$observations) -or $observations -lt 0)) {
            throw "Invalid learning observations in $($f.Name). Expected a nonnegative integer."
        }
        $status      = if ($fm.ContainsKey('status'))      { $fm['status']               } else { 'draft' }
        if ($status -isnot [string] -or [string]::IsNullOrWhiteSpace($status)) {
            throw "Invalid learning status in $($f.Name). Expected a nonempty string."
        }

        $status = $status.Trim()
        $eligible = $frontmatterMatch.Success -and $status -notin @('promoted', 'archived') -and
            ($singleId -or ($confidence -ge $thresh -and $observations -ge $minObs))
        if (-not $eligible) {
            $skipped.Add([PSCustomObject]@{ file=$f.Name; confidence=$confidence; observations=$observations; status=$status }) | Out-Null
            continue
        }

        $title = if ($fm['title'] -is [string] -and -not [string]::IsNullOrWhiteSpace($fm['title'])) {
            $fm['title'].Trim()
        } else { ($raw -split "`n" | Where-Object { $_ -match '^#\s+' } | Select-Object -First 1) -replace '^#\s+','' }
        if ([string]::IsNullOrWhiteSpace($title)) { throw "Learning $($f.Name) needs a title before promotion." }
        $bullet = "- {0:yyyy-MM-dd}: {1} (LEARNING [{2}], conf={3:N2}, obs={4})" -f (Get-Date), $title, $f.BaseName, $confidence, $observations

        if ($dryRun) {
            Write-CliOutput "$($C.y)[dry-run] would promote $($f.Name) -> memories/conventions.md$($C.n)"
            Write-CliOutput "  $bullet"
            $promoted.Add([PSCustomObject]@{ file=$f.Name; confidence=$confidence; observations=$observations }) | Out-Null
            continue
        }

        $serialized = Invoke-LearningYaml $block -Promote
        $updated = "---`n$($serialized.TrimEnd())`n---`n" + $raw.Substring($frontmatterMatch.Length)

        $conventions = "# Conventions`n`nPromoted learnings (auto-graduated by frontier lessons promote).`n"
        $expectedConventions = $null
        if (Test-Path -LiteralPath $conventionsFile) {
            Assert-LearningPath $conventionsFile
            if ((Get-Item -LiteralPath $conventionsFile).Length -gt 1MB) { throw 'Conventions exceed 1 MiB; defer promotion until the memory is curated.' }
            $conventions = [IO.File]::ReadAllText($conventionsFile)
            $expectedConventions = $conventions
        }
        if ([IO.File]::ReadAllText($f.FullName) -cne $raw) { throw "Learning changed during promotion: $($f.Name). Retry with the current content." }
        if (-not $conventions.Contains("(LEARNING [$($f.BaseName)],")) {
            Write-LearningText $conventionsFile ($conventions.TrimEnd() + "`n$bullet`n") $expectedConventions
        }
        Write-LearningText $f.FullName $updated $raw

        Write-CliOutput "$($C.g)[promoted]$($C.n) $($f.Name) (conf=$confidence, obs=$observations) -> memories/conventions.md"
        $promoted.Add([PSCustomObject]@{ file=$f.Name; confidence=$confidence; observations=$observations }) | Out-Null
    }
    } finally { if ($lease) { $lease.Dispose() } }

    Write-CliOutput ""
    Write-CliOutput "$($C.c)Summary:$($C.n) promoted=$($promoted.Count) skipped=$($skipped.Count) (threshold=$thresh, min-observations=$minObs)"
    if ($skipped.Count -gt 0 -and $skipped.Count -le 10) {
        foreach ($s in $skipped) { Write-CliOutput "  $($C.d)skip$($C.n) $($s.file) (conf=$($s.confidence), obs=$($s.observations), status=$($s.status))" }
    }
}

function Invoke-LessonsArchive {
    $id = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { '' }
    if (-not $id) {
        Write-CliOutput "Usage: frontier lessons archive <lesson-id>"
        return
    }
    
    Write-CliOutput "$($C.y)Archive functionality uses /memories/*.md files in v8.0.0.$($C.n)"
    Write-CliOutput "$($C.d)Archive lessons by moving entries from /memories/ to /memories/session/.$($C.n)"
}

function Invoke-LessonsStats {
    $globalLessonsDir = Join-Path ([Environment]::GetFolderPath([Environment+SpecialFolder]::UserProfile)) '.frontier' 'lessons'
    
    $projectCount = 0
    $globalCount = 0
    
    # Count project lessons
    if (Test-Path $lessonsDir) {
        foreach ($file in (Get-ChildItem $lessonsDir -Filter '*.jsonl' -ErrorAction SilentlyContinue)) {
            try {
                $lines = @(Get-Content $file.FullName -Encoding utf8 | Where-Object { $_.Trim() })
                $projectCount += $lines.Count
            } catch { Write-Verbose "Could not read project lesson for count: $_" }
        }
    }

    # Count global lessons
    if (Test-Path $globalLessonsDir) {
        foreach ($file in (Get-ChildItem $globalLessonsDir -Filter '*.jsonl' -ErrorAction SilentlyContinue)) {
            try {
                $lines = @(Get-Content $file.FullName -Encoding utf8 | Where-Object { $_.Trim() })
                $globalCount += $lines.Count
            } catch { Write-Verbose "Could not read global lesson for count: $_" }
        }
    }

    Write-CliOutput "`n$($C.c)  Learning Pipeline Statistics$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    Write-CliOutput "  Project lessons:     $projectCount"
    Write-CliOutput "  Global lessons:      $globalCount"
    Write-CliOutput "  Total lessons:       $($projectCount + $globalCount)"
    Write-CliOutput ""
    
    $configFile = Join-Path $Script:FRONTIER_STATE_DIR 'config.json'
    $config = Read-JsonFile $configFile
    $learningEnabled = if ($config -and $config.PSObject.Properties['learningEnabled']) { $config.learningEnabled } else { $true }
    
    Write-CliOutput "  Learning enabled:    $learningEnabled"
    Write-CliOutput "  Storage mode:        JSONL (two-tier)"
    Write-CliOutput ""
    
    if ($projectCount -eq 0 -and $globalCount -eq 0) {
        Write-CliOutput "$($C.y)  No lessons found yet. Lessons are automatically extracted from agent sessions$($C.n)"
        Write-CliOutput "$($C.d)  when context compaction occurs. Start using agents to build your lesson base.$($C.n)"
    }
    Write-CliOutput ""
}

function Invoke-LessonsClean {
    $dryRun = Test-Flag @('--dry-run', '-d')
    
    if ($dryRun) {
        Write-CliOutput "$($C.c)  Dry Run: Lesson Cleanup$($C.n)"
        Write-CliOutput "$($C.d)  Would clean up archived and low-confidence lessons older than 90 days$($C.n)"
    } else {
        Write-CliOutput "$($C.y)Clean functionality uses /memories/*.md files in v8.0.0.$($C.n)"
        Write-CliOutput "$($C.d)Manually review and prune /memories/ files as needed.$($C.n)"
    }
}

function Invoke-LessonsHelp {
    Write-CliOutput "`n$($C.c)  Lessons Commands$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    Write-CliOutput "$($C.w)  Usage:$($C.n)"
    Write-CliOutput "    frontier lessons list                Show lessons overview"
    Write-CliOutput "    frontier lessons query [options]     Search lessons"
    Write-CliOutput "    frontier lessons show <id>           Show lesson details"
    Write-CliOutput "    frontier lessons promote <id>        Promote lesson to higher confidence"
    Write-CliOutput "    frontier lessons archive <id>        Archive lesson"
    Write-CliOutput "    frontier lessons stats               Show learning pipeline statistics"
    Write-CliOutput "    frontier lessons clean [--dry-run]   Clean up old archived lessons"
    Write-CliOutput ""
    Write-CliOutput "$($C.w)  Query Options:$($C.n)"
    Write-CliOutput "    -c, --category <name>     Filter by category (error-pattern, success-pattern, etc.)"
    Write-CliOutput "    -t, --tag <tag>           Filter by tag"
    Write-CliOutput "    -p, --pattern <text>      Search in lesson patterns and descriptions"
    Write-CliOutput "    --confidence <level>      Filter by confidence (high, medium, low)"
    Write-CliOutput "    -l, --limit <n>           Limit results (default: 10)"
    Write-CliOutput ""
    Write-CliOutput "$($C.d)  Note: Lessons are automatically extracted from agent sessions during context$($C.n)"
    Write-CliOutput "$($C.d)  compaction. Full query/modify uses /memories/*.md files in v8.0.0.$($C.n)"
    Write-CliOutput ""
}
