# Frontier CLI module 'discover': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# DISCOVER: Analyze signals + git history to extract reusable patterns
# ---------------------------------------------------------------------------

function Invoke-DiscoverCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'run' }
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })

    switch ($action) {
        'run'     { Invoke-DiscoverRun }
        'status'  { Invoke-DiscoverStatus }
        'reset'   { Invoke-DiscoverReset }
        default   { Invoke-DiscoverHelp }
    }
}

function Invoke-DiscoverRun {
    $patternsDir = Join-Path $Script:FRONTIER_STATE_DIR 'patterns'
    $signalsDir = Join-Path $Script:FRONTIER_STATE_DIR 'signals'
    $patternsFile = Join-Path $patternsDir 'discovered.yaml'

    if (-not (Test-Path $patternsDir)) { New-Item -ItemType Directory -Path $patternsDir -Force | Out-Null }

    Write-CliOutput "`n$($C.c)  Pattern Discovery$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    function Get-SignalFieldValue([string]$JsonLine, [string]$FieldName) {
        try {
            $pattern = '"' + [regex]::Escape($FieldName) + '"\s*:\s*"((?:\\.|[^"\\])*)"'
            $match = [regex]::Match($JsonLine, $pattern)
            if (-not $match.Success) { return $null }

            return [regex]::Unescape($match.Groups[1].Value)
        } catch {
            return $null
        }
    }

    # --- Evidence Source 1: Signal capture data ---
    $signalCount = 0
    $toolFrequency = @{}
    $errorPatterns = @()
    $signalsFile = Join-Path $signalsDir 'sessions.jsonl'

    # Pre-read watermark from existing patterns file to avoid re-scoring already-processed signals
    $lastWatermark = $null
    $maxNewTimestamp = $null
    if (Test-Path $patternsFile) {
        foreach ($hLine in (Get-Content $patternsFile -Encoding utf8 | Select-Object -First 15)) {
            if ($hLine -match '^#\s*last_signal_watermark:\s*(.+)$') {
                $lastWatermark = $Matches[1].Trim()
                break
            }
        }
    }

    if (Test-Path $signalsFile) {
        $lines = @(Get-Content $signalsFile -Encoding utf8 | Where-Object { $_.Trim() })
        foreach ($line in $lines) {
            $toolName = $null
            $errorMessage = $null
            $sigTimestamp = $null
            try {
                $sig = $line | ConvertFrom-Json
                $toolName = if ($sig.PSObject.Properties.Name -contains 'tool') { [string]$sig.tool } else { $null }
                $errorMessage = if ($sig.PSObject.Properties.Name -contains 'error') { [string]$sig.error } else { $null }
                $sigTimestamp = if ($sig.PSObject.Properties.Name -contains 'timestamp') { [string]$sig.timestamp } else { $null }
            } catch {
                $toolName = Get-SignalFieldValue $line 'tool'
                $errorMessage = Get-SignalFieldValue $line 'error'
                $sigTimestamp = Get-SignalFieldValue $line 'timestamp'
            }

            # Skip signals already processed in a previous run (DateTime comparison handles mixed formats)
            if ($lastWatermark -and $sigTimestamp) {
                [DateTime]$wmDate = [DateTime]::MinValue
                [DateTime]$sigDate = [DateTime]::MinValue
                $dateStyles = [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal
                $wmParsed = [DateTime]::TryParse($lastWatermark, [System.Globalization.CultureInfo]::InvariantCulture, $dateStyles, [ref]$wmDate)
                $sigParsed = [DateTime]::TryParse($sigTimestamp, [System.Globalization.CultureInfo]::InvariantCulture, $dateStyles, [ref]$sigDate)
                if ($wmParsed -and $sigParsed) {
                    if ($sigDate -le $wmDate) { continue }
                } elseif ($sigTimestamp -le $lastWatermark) {
                    # Fallback to string comparison when parsing fails
                    continue
                }
            }

            # Track the latest new timestamp seen for the watermark (string compare is safe for same-format timestamps within one run)
            if ($sigTimestamp -and (-not $maxNewTimestamp -or $sigTimestamp -gt $maxNewTimestamp)) {
                $maxNewTimestamp = $sigTimestamp
            }

            $signalCount++
            if (-not [string]::IsNullOrWhiteSpace($toolName)) {
                if (-not $toolFrequency.ContainsKey($toolName)) { $toolFrequency[$toolName] = 0 }
                $toolFrequency[$toolName]++
            }
            if (-not [string]::IsNullOrWhiteSpace($errorMessage)) {
                $errorPatterns += $errorMessage
            }
        }
        $newLabel = if ($lastWatermark) { " ($signalCount new)" } else { '' }
        Write-CliOutput "  Signals analyzed:    $($lines.Count)$newLabel"
        Write-CliOutput "  Unique tools used:   $($toolFrequency.Count)"
        Write-CliOutput "  Error signals:       $($errorPatterns.Count)"
    } else {
        Write-CliOutput "$($C.y)  No signal data found at $signalsFile$($C.n)"
        Write-CliOutput "$($C.d)  Signal capture starts automatically via Copilot hooks.$($C.n)"
    }

    # --- Evidence Source 2: Git history ---
    $gitPatterns = @{}
    try {
        $recentCommits = & git log --oneline -20 2>$null
        $diffStat = & git diff HEAD~5..HEAD --stat 2>$null
        if ($recentCommits) {
            Write-CliOutput "  Recent commits:      $(($recentCommits | Measure-Object).Count)"
        }

        # Extract file change frequency from diff stat
        if ($diffStat) {
            foreach ($statLine in $diffStat) {
                if ($statLine -match '^\s*([^\|]+)\|') {
                    $filePath = $Matches[1].Trim()
                    $ext = [System.IO.Path]::GetExtension($filePath)
                    if ($ext) {
                        if (-not $gitPatterns.ContainsKey($ext)) { $gitPatterns[$ext] = 0 }
                        $gitPatterns[$ext]++
                    }
                }
            }
        }
        $global:LASTEXITCODE = 0
    } catch {
        Write-CliOutput "$($C.d)  Git history not available.$($C.n)"
        $global:LASTEXITCODE = 0
    }

    # --- Evidence Source 3: Existing lessons ---
    $lessonsDir = Join-Path $Script:FRONTIER_STATE_DIR 'lessons'
    $lessonCount = 0
    if (Test-Path $lessonsDir) {
        foreach ($file in (Get-ChildItem $lessonsDir -Filter '*.jsonl' -ErrorAction SilentlyContinue)) {
            try {
                $lc = @(Get-Content $file.FullName -Encoding utf8 | Where-Object { $_.Trim() })
                $lessonCount += $lc.Count
            } catch { continue }
        }
    }
    if ($lessonCount -gt 0) {
        Write-CliOutput "  Existing lessons:    $lessonCount"
    }

    # --- Read existing patterns ---
    $existingPatterns = @()
    if (Test-Path $patternsFile) {
        $content = Get-Content $patternsFile -Raw -Encoding utf8
        # Simple YAML parser for our known format
        $currentPattern = $null
        $inEvidence = $false
        foreach ($yamlLine in ($content -split "`n")) {
            if ($yamlLine -match '^\s*- id:\s*(.+)') {
                if ($currentPattern) { $existingPatterns += $currentPattern }
                $currentPattern = @{ id = $Matches[1].Trim(); confidence = 0.5; observations = 0; evidence = @() }
                $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+confidence:\s*([\d.]+)') {
                $currentPattern.confidence = [double]$Matches[1]; $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+observations:\s*(\d+)') {
                $currentPattern.observations = [int]$Matches[1]; $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+trigger:\s*(.+)') {
                $currentPattern.trigger = $Matches[1].Trim().Trim('"'); $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+behavior:\s*(.+)') {
                $currentPattern.behavior = $Matches[1].Trim().Trim('"'); $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+domain:\s*(.+)') {
                $currentPattern.domain = $Matches[1].Trim(); $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+first_seen:\s*(.+)') {
                $currentPattern.firstSeen = $Matches[1].Trim(); $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+last_seen:\s*(.+)') {
                $currentPattern.lastSeen = $Matches[1].Trim(); $inEvidence = $false
            } elseif ($currentPattern -and $yamlLine -match '^\s+evidence:\s*$') {
                $inEvidence = $true
            } elseif ($currentPattern -and $inEvidence -and $yamlLine -match '^\s+-\s+"(.+)"\s*$') {
                $currentPattern.evidence += $Matches[1] -replace '\\"', '"'
            }
        }
        if ($currentPattern) { $existingPatterns += $currentPattern }
    }

    Write-CliOutput ""

    # --- Discover new patterns from tool usage frequency ---
    $newPatterns = @()
    $updatedPatterns = @()
    $now = (Get-Date).ToString('yyyy-MM-dd')

    foreach ($entry in ($toolFrequency.GetEnumerator() | Sort-Object -Property Value -Descending | Select-Object -First 10)) {
        $toolName = $entry.Key
        $count = $entry.Value
        if ($count -lt 2) { continue }

        $patternId = "tool-preference-$($toolName -replace '[^a-zA-Z0-9]', '-')"
        $existing = $existingPatterns | Where-Object { $_.id -eq $patternId }

        if ($existing) {
            # Update existing pattern confidence
            $newObs = $existing.observations + $count
            $newConf = [Math]::Min(0.95, $existing.confidence + ($count * 0.05))
            $updatedPatterns += @{
                id = $patternId
                oldConfidence = $existing.confidence
                newConfidence = $newConf
                observations = $newObs
            }
            $existing.confidence = $newConf
            $existing.observations = $newObs
        } else {
            $newPatterns += @{
                id = $patternId
                trigger = "when working with $toolName"
                behavior = "prefer $toolName for this type of operation (used $count times)"
                confidence = 0.50
                domain = 'tooling'
                observations = $count
                firstSeen = $now
                lastSeen = $now
                evidence = @("Signal capture: $toolName used $count times in recent sessions")
            }
        }
    }

    # --- Discover patterns from error frequency ---
    $errorGroups = @{}
    foreach ($err in $errorPatterns) {
        $key = if ($err.Length -gt 60) { $err.Substring(0, 60) } else { $err }
        if (-not $errorGroups.ContainsKey($key)) { $errorGroups[$key] = 0 }
        $errorGroups[$key]++
    }

    foreach ($entry in ($errorGroups.GetEnumerator() | Where-Object { $_.Value -ge 2 } | Sort-Object -Property Value -Descending | Select-Object -First 5)) {
        $errKey = $entry.Key -replace '[^a-zA-Z0-9\s]', '' -replace '\s+', '-'
        $patternId = "error-avoid-$($errKey.Substring(0, [Math]::Min(40, $errKey.Length)).ToLower())"
        $existing = $existingPatterns | Where-Object { $_.id -eq $patternId }

        if (-not $existing) {
            $newPatterns += @{
                id = $patternId
                trigger = "when encountering: $($entry.Key)"
                behavior = "avoid this error pattern (occurred $($entry.Value) times)"
                confidence = 0.50
                domain = 'error-handling'
                observations = $entry.Value
                firstSeen = $now
                lastSeen = $now
                evidence = @("Signal capture: error occurred $($entry.Value) times")
            }
        }
    }

    # --- Discover patterns from file extension frequency ---
    # Only process git-derived patterns when new signals exist in this run. This keeps git
    # activity tied to active Copilot work and preserves idempotency on signal-empty reruns.
    if ($signalCount -gt 0) {
        foreach ($entry in ($gitPatterns.GetEnumerator() | Where-Object { $_.Value -ge 3 } | Sort-Object -Property Value -Descending | Select-Object -First 5)) {
            $ext = $entry.Key
            $patternId = "primary-lang-$($ext.TrimStart('.').ToLower())"
            $existing = $existingPatterns | Where-Object { $_.id -eq $patternId }

            if ($existing) {
                # Refresh existing git-derived pattern so it does not decay while still active.
                # Observations are set (not accumulated) to reflect the current diff window rather than a running total.
                $newObs = [Math]::Max($existing.observations, $entry.Value)
                $newConf = [Math]::Min(0.95, $existing.confidence + 0.05)
                $updatedPatterns += @{
                    id = $patternId
                    oldConfidence = $existing.confidence
                    newConfidence = $newConf
                    observations = $newObs
                }
                $existing.confidence = $newConf
                $existing.observations = $newObs
            } else {
                $newPatterns += @{
                    id = $patternId
                    trigger = "when creating new files"
                    behavior = "this project primarily uses $ext files ($($entry.Value) changed recently)"
                    confidence = 0.50
                    domain = 'code-style'
                    observations = $entry.Value
                    firstSeen = $now
                    lastSeen = $now
                    evidence = @("Git diff: $($entry.Value) $ext files changed in recent commits")
                }
            }
        }
    }

    # --- Apply confidence decay to patterns not seen recently ---
    # Only decay when new signals were processed; skips spurious decay on reruns with identical data
    if ($signalCount -gt 0) {
        foreach ($p in $existingPatterns) {
            if ($p.id -notin ($updatedPatterns | ForEach-Object { $_.id })) {
                # Decay by 0.05 for unexercised patterns
                $newConf = [Math]::Max(0.10, $p.confidence - 0.05)
                if ($newConf -ne $p.confidence) {
                    $updatedPatterns += @{
                        id = $p.id
                        oldConfidence = $p.confidence
                        newConfidence = $newConf
                        observations = $p.observations
                    }
                    $p.confidence = $newConf
                }
            }
        }
    }

    # --- Remove patterns below minimum confidence ---
    $existingPatterns = @($existingPatterns | Where-Object { $_.confidence -ge 0.10 })

    # --- Merge new patterns into existing ---
    foreach ($np in $newPatterns) {
        $existingPatterns += $np
    }

    # --- Write patterns file ---
    $yaml = "# Frontier Discovered Patterns`n"
    $yaml += "# Auto-generated by 'frontier discover' -- do not edit manually`n"
    $yaml += "# Patterns with confidence > 0.80 can be graduated to skills via 'frontier graduate'`n"
    $yaml += "# Last updated: $now`n"
    $newWatermark = if ($maxNewTimestamp) { $maxNewTimestamp } elseif ($lastWatermark) { $lastWatermark } else { $null }
    if ($newWatermark) { $yaml += "# last_signal_watermark: $newWatermark`n" }
    $yaml += "`n"
    $yaml += "patterns:`n"

    # Cap at 50 patterns, sorted by confidence descending
    $sorted = @($existingPatterns | Sort-Object { -($_.confidence) } | Select-Object -First 50)

    foreach ($p in $sorted) {
        $safeTrigger = $p.trigger -replace '\\', '\\' -replace '"', '\"'
        $safeBehavior = $p.behavior -replace '\\', '\\' -replace '"', '\"'
        $yaml += "  - id: $($p.id)`n"
        $yaml += "    trigger: `"$safeTrigger`"`n"
        $yaml += "    behavior: `"$safeBehavior`"`n"
        $yaml += "    confidence: $([string]::Format('{0:F2}', $p.confidence))`n"
        $yaml += "    domain: $($p.domain)`n"
        $yaml += "    observations: $($p.observations)`n"
        $yaml += "    first_seen: $(if ($p.firstSeen) { $p.firstSeen } else { $now })`n"
        $yaml += "    last_seen: $now`n"
        if ($p.evidence) {
            $yaml += "    evidence:`n"
            foreach ($ev in $p.evidence) {
                $safeEv = $ev -replace '\\', '\\' -replace '"', '\"'
                $yaml += "      - `"$safeEv`"`n"
            }
        }
        $yaml += "`n"
    }

    Set-Content $patternsFile $yaml -Encoding utf8 -NoNewline

    # --- Report ---
    $readyCount = @($sorted | Where-Object { $_.confidence -ge 0.80 }).Count

    if ($newPatterns.Count -gt 0) {
        Write-CliOutput "$($C.g)  New patterns:$($C.n)"
        foreach ($np in $newPatterns) {
            Write-CliOutput "    + $($np.id) ($([string]::Format('{0:F2}', $np.confidence))) -- $($np.behavior)"
        }
    }

    if ($updatedPatterns.Count -gt 0) {
        Write-CliOutput "$($C.c)  Updated patterns:$($C.n)"
        foreach ($up in $updatedPatterns) {
            $arrow = if ($up.newConfidence -gt $up.oldConfidence) { '+' } else { '-' }
            Write-CliOutput "    $arrow $($up.id) ($([string]::Format('{0:F2}', $up.oldConfidence)) -> $([string]::Format('{0:F2}', $up.newConfidence)))"
        }
    }

    if ($readyCount -gt 0) {
        Write-CliOutput "`n$($C.y)  Ready to graduate ($readyCount patterns with confidence > 0.80):$($C.n)"
        foreach ($rp in ($sorted | Where-Object { $_.confidence -ge 0.80 })) {
            Write-CliOutput "    [*] $($rp.id) ($([string]::Format('{0:F2}', $rp.confidence))) -- run 'frontier graduate' to promote"
        }
    }

    $total = $sorted.Count
    Write-CliOutput "`n  Total: $total patterns ($($newPatterns.Count) new, $($updatedPatterns.Count) updated)"
    Write-CliOutput "  Patterns file: $patternsFile`n"

    if ($Script:JsonOutput) {
        [PSCustomObject]@{
            total = $total
            new = $newPatterns.Count
            updated = $updatedPatterns.Count
            readyToGraduate = $readyCount
            patternsFile = $patternsFile
        } | ConvertTo-Json -Depth 5
    }
}

function Invoke-DiscoverStatus {
    $patternsFile = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'discovered.yaml'
    $signalsFile = Join-Path $Script:FRONTIER_STATE_DIR 'signals' 'sessions.jsonl'

    Write-CliOutput "`n$($C.c)  Pattern Discovery Status$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    # Signal stats
    if (Test-Path $signalsFile) {
        $lines = @(Get-Content $signalsFile -Encoding utf8 | Where-Object { $_.Trim() })
        $size = (Get-Item $signalsFile).Length
        $sizeKB = [Math]::Round($size / 1024, 1)
        Write-CliOutput "  Signal file:    $signalsFile"
        Write-CliOutput "  Signal entries: $($lines.Count) ($sizeKB KB)"
    } else {
        Write-CliOutput "  Signal file:    (not yet created)"
        Write-CliOutput "$($C.d)  Signals capture automatically via Copilot hooks.$($C.n)"
    }

    # Pattern stats
    if (Test-Path $patternsFile) {
        $content = Get-Content $patternsFile -Raw -Encoding utf8
        $patternCount = ([regex]::Matches($content, '^\s*- id:', [System.Text.RegularExpressions.RegexOptions]::Multiline)).Count
        $readyCount = ([regex]::Matches($content, 'confidence:\s*0\.(8\d|9\d)', [System.Text.RegularExpressions.RegexOptions]::Multiline)).Count
        Write-CliOutput "  Patterns file:  $patternsFile"
        Write-CliOutput "  Total patterns: $patternCount"
        Write-CliOutput "  Ready to graduate: $readyCount (confidence > 0.80)"
    } else {
        Write-CliOutput "  Patterns file:  (not yet created)"
        Write-CliOutput "$($C.d)  Run 'frontier discover' to analyze signals and git history.$($C.n)"
    }
    Write-CliOutput ""
}

function Invoke-DiscoverReset {
    $patternsFile = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'discovered.yaml'
    $archiveDir = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'archive'

    if (-not (Test-Path $patternsFile)) {
        Write-CliOutput "$($C.y)  No patterns file to reset.$($C.n)"
        return
    }

    if (-not (Test-Path $archiveDir)) { New-Item -ItemType Directory -Path $archiveDir -Force | Out-Null }
    $ts = (Get-Date).ToString('yyyy-MM-dd-HHmmss')
    $archivePath = Join-Path $archiveDir "discovered-$ts.yaml"
    Copy-Item $patternsFile $archivePath -Force
    Remove-Item $patternsFile -Force
    Write-CliOutput "$($C.g)  Patterns archived to: $archivePath$($C.n)"
    Write-CliOutput "  Run 'frontier discover' to start fresh.`n"
}

function Invoke-DiscoverHelp {
    Write-CliOutput "`n$($C.c)  Discover Commands$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    Write-CliOutput "    frontier discover               Analyze signals + git history for patterns"
    Write-CliOutput "    frontier discover run           Same as above (default)"
    Write-CliOutput "    frontier discover status        Show signal and pattern statistics"
    Write-CliOutput "    frontier discover reset         Archive current patterns and start fresh"
    Write-CliOutput ""
}
