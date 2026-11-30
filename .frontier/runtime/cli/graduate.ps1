# Frontier CLI module 'graduate': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# GRADUATE: Promote high-confidence patterns to permanent skills
# ---------------------------------------------------------------------------

function Invoke-GraduateCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'run' }
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })

    switch ($action) {
        'run'     { Invoke-GraduateRun }
        'list'    { Invoke-GraduateList }
        'preview' { Invoke-GraduateList }
        'publish' { Invoke-GraduatePublish }
        default   { Invoke-GraduateHelp }
    }
}

function Get-GraduateStagedSkillsDirectory {
    return (Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'staged-skills')
}

function Invoke-GraduateRun {
    $patternsFile = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'discovered.yaml'
    # Generated skills are staged outside discoverable skill folders until a person reviews and publishes them.
    $stagedSkillsDir = Get-GraduateStagedSkillsDirectory
    $archiveDir = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'archive'

    if (-not (Test-Path $patternsFile)) {
        Write-CliOutput "$($C.y)  No patterns found. Run 'frontier discover' first.$($C.n)"
        return
    }

    # Parse patterns
    $content = Get-Content $patternsFile -Raw -Encoding utf8
    $patterns = @()
    $currentPattern = $null
    foreach ($yamlLine in ($content -split "`n")) {
        if ($yamlLine -match '^\s*- id:\s*(.+)') {
            if ($currentPattern) { $patterns += [PSCustomObject]$currentPattern }
            $currentPattern = @{ id = $Matches[1].Trim(); confidence = 0.5; observations = 0; domain = 'general'; trigger = ''; behavior = ''; evidence = @() }
        } elseif ($currentPattern -and $yamlLine -match '^\s+confidence:\s*([\d.]+)') {
            $currentPattern.confidence = [double]$Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+observations:\s*(\d+)') {
            $currentPattern.observations = [int]$Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+trigger:\s*"?(.+?)"?\s*$') {
            $currentPattern.trigger = $Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+behavior:\s*"?(.+?)"?\s*$') {
            $currentPattern.behavior = $Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+domain:\s*(.+)') {
            $currentPattern.domain = $Matches[1].Trim()
        } elseif ($currentPattern -and $yamlLine -match '^\s+- "(.+)"') {
            $currentPattern.evidence += $Matches[1]
        }
    }
    if ($currentPattern) { $patterns += [PSCustomObject]$currentPattern }

    # Filter candidates: confidence > 0.80 and observations >= 5
    $candidates = @($patterns | Where-Object { $_.confidence -ge 0.80 -and $_.observations -ge 5 })

    if ($candidates.Count -eq 0) {
        Write-CliOutput "$($C.y)  No patterns ready to graduate yet.$($C.n)"
        Write-CliOutput "$($C.d)  Patterns need confidence > 0.80 and 5+ observations.$($C.n)"
        Write-CliOutput "$($C.d)  Run 'frontier discover' to build pattern confidence.`n$($C.n)"
        return
    }

    Write-CliOutput "`n$($C.c)  Pattern Graduation$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    # Group candidates by domain -> each domain cluster becomes one skill
    $clusters = @{}
    foreach ($candidate in $candidates) {
        $domain = $candidate.domain
        if (-not $clusters.ContainsKey($domain)) { $clusters[$domain] = @() }
        $clusters[$domain] += $candidate
    }

    $generatedSkills = @()
    $graduatedIds = @()
    $now = (Get-Date).ToString('yyyy-MM-dd')

    foreach ($entry in $clusters.GetEnumerator()) {
        $domain = $entry.Key
        $clusterPatterns = $entry.Value
        if ($domain -cnotmatch '^[a-z0-9][a-z0-9-]{0,50}$') {
            Write-CliOutput "  $($C.y)[SKIP]$($C.n) Domain '$domain' is not a lowercase skill-name slug; its patterns stay active."
            continue
        }
        $skillName = "graduated-$domain"
        $skillDir = Join-Path $stagedSkillsDir $skillName
        $skillFile = Join-Path $skillDir 'SKILL.md'
        # Never replace a staged draft awaiting review or a published skill; the patterns stay active for later.
        if ((Test-Path -LiteralPath $skillFile) -or (Test-Path -LiteralPath (Join-Path $Script:ROOT '.github' 'skills' 'development' $skillName))) {
            Write-CliOutput "  $($C.y)[SKIP]$($C.n) $skillName is already staged or published; publish or remove it first. Its patterns stay active."
            continue
        }

        if (-not (Test-Path $skillDir)) { New-Item -ItemType Directory -Path $skillDir -Force | Out-Null }

        # Generate SKILL.md
        $totalObs = ($clusterPatterns | Measure-Object -Property observations -Sum).Sum
        $patternCount = $clusterPatterns.Count

        $skillContent = "---`n"
        $skillContent += "name: $skillName`n"
        $skillContent += "description: `"[Auto-graduated] Project conventions for $domain domain from $totalObs observations across $patternCount patterns.`"`n"
        $skillContent += "---`n`n"
        $skillContent += "# Graduated Patterns: $($domain.Substring(0,1).ToUpper())$($domain.Substring(1))`n`n"
        $skillContent += "These conventions were automatically graduated from observed patterns.`n"
        $skillContent += "Each pattern reached high confidence (>0.80) through repeated observation in this project.`n`n"
        $skillContent += "**Review these and adjust as needed -- they are a starting point from observed behavior.**`n`n"
        $skillContent += "## Conventions`n`n"

        $idx = 1
        foreach ($p in $clusterPatterns) {
            $skillContent += "### $idx. $($p.id)`n`n"
            $skillContent += "- **When:** $($p.trigger)`n"
            $skillContent += "- **Then:** $($p.behavior)`n"
            $skillContent += "- **Confidence:** $([string]::Format('{0:F2}', $p.confidence)) ($($p.observations) observations)`n"
            if ($p.evidence -and $p.evidence.Count -gt 0) {
                $skillContent += "- **Evidence:**`n"
                foreach ($ev in $p.evidence) {
                    $skillContent += "  - $ev`n"
                }
            }
            $skillContent += "`n"
            $idx++
            $graduatedIds += $p.id
        }

        $skillContent += "## Notes`n`n"
        $skillContent += "- Generated on $now by ``frontier graduate```n"
        $skillContent += "- Source: ``.frontier/patterns/discovered.yaml```n"
        $skillContent += "- Staged for review; agents do not load it until ``frontier graduate publish $skillName`` copies it into ``.github/skills/development/```n"
        $skillContent += "- Delete this file if the conventions no longer apply -- patterns will re-accumulate if still valid`n"

        Set-Content $skillFile $skillContent -Encoding utf8 -NoNewline
        $generatedSkills += $skillFile

        Write-CliOutput "  $($C.g)[STAGED]$($C.n) $skillFile (from $patternCount patterns)"
    }

    if ($generatedSkills.Count -eq 0) {
        Write-CliOutput "$($C.y)  No skills were staged; discovered patterns are unchanged.$($C.n)`n"
        return
    }

    # Archive graduated patterns
    if (-not (Test-Path $archiveDir)) { New-Item -ItemType Directory -Path $archiveDir -Force | Out-Null }
    $archivePath = Join-Path $archiveDir "graduated-$((Get-Date).ToString('yyyy-MM-ddTHHmmss'))-$([guid]::NewGuid().ToString('N')).yaml"
    $archiveYaml = "# Graduated patterns - $now`n"
    $archiveYaml += "# These patterns were staged as skills for review under patterns/staged-skills/`n`n"
    foreach ($candidate in @($candidates | Where-Object { $_.id -in $graduatedIds })) {
        $archiveYaml += "- id: $($candidate.id)`n"
        $archiveYaml += "  staged_as: patterns/staged-skills/graduated-$($candidate.domain)/SKILL.md`n"
        $archiveYaml += "  publish_to: .github/skills/development/graduated-$($candidate.domain)/SKILL.md`n"
        $archiveYaml += "  graduated_at: $now`n"
        $archiveYaml += "  final_confidence: $([string]::Format('{0:F2}', $candidate.confidence))`n`n"
    }
    Set-Content $archivePath $archiveYaml -Encoding utf8 -NoNewline

    # Remove graduated patterns from active file
    $remainingPatterns = @($patterns | Where-Object { $_.id -notin $graduatedIds })
    $remainingYaml = "# Frontier Discovered Patterns`n"
    $remainingYaml += "# Auto-generated by 'frontier discover' -- do not edit manually`n"
    $remainingYaml += "# Patterns with confidence > 0.80 can be graduated to skills via 'frontier graduate'`n"
    $remainingYaml += "# Last updated: $now`n`n"
    $remainingYaml += "patterns:`n"
    foreach ($p in $remainingPatterns) {
        $safeTrigger = $p.trigger -replace '\\', '\\' -replace '"', '\"'
        $safeBehavior = $p.behavior -replace '\\', '\\' -replace '"', '\"'
        $remainingYaml += "  - id: $($p.id)`n"
        $remainingYaml += "    trigger: `"$safeTrigger`"`n"
        $remainingYaml += "    behavior: `"$safeBehavior`"`n"
        $remainingYaml += "    confidence: $([string]::Format('{0:F2}', $p.confidence))`n"
        $remainingYaml += "    domain: $($p.domain)`n"
        $remainingYaml += "    observations: $($p.observations)`n`n"
    }
    Set-Content $patternsFile $remainingYaml -Encoding utf8 -NoNewline

    Write-CliOutput "`n  Staged:    $($graduatedIds.Count) patterns -> $($generatedSkills.Count) skills awaiting review"
    Write-CliOutput "  Archived:  $archivePath"
    Write-CliOutput "  Remaining: $($remainingPatterns.Count) active patterns"
    Write-CliOutput "$($C.d)  Review each staged SKILL.md, then run 'frontier graduate publish <name>' to make it discoverable.$($C.n)`n"

    if ($Script:JsonOutput) {
        [PSCustomObject]@{
            graduated = $graduatedIds.Count
            skills = $generatedSkills
            stagedForReview = $true
            remaining = $remainingPatterns.Count
            archivePath = $archivePath
        } | ConvertTo-Json -Depth 5
    }
}

function Invoke-GraduatePublish {
    $name = if ($Script:SubArgs.Count -gt 0) { [string]$Script:SubArgs[0] } else { '' }
    if ($name -cnotmatch '^graduated-[a-z0-9][a-z0-9-]{0,50}$') {
        Write-CliOutput "$($C.r)  Error: provide a staged skill name such as 'graduated-tooling'. Run 'frontier graduate list' to see staged skills.$($C.n)"
        exit 1
    }
    $stagedDir = Join-Path (Get-GraduateStagedSkillsDirectory) $name
    $stagedFile = Join-Path $stagedDir 'SKILL.md'
    if (-not (Test-Path -LiteralPath $stagedFile -PathType Leaf)) {
        Write-CliOutput "$($C.r)  Error: no staged skill '$name'. Run 'frontier graduate run' first.$($C.n)"
        exit 1
    }
    $targetDir = Join-Path $Script:ROOT '.github' 'skills' 'development' $name
    if (Test-Path -LiteralPath $targetDir) {
        Write-CliOutput "$($C.r)  Error: $targetDir already exists. Merge or remove it before publishing; nothing was changed.$($C.n)"
        exit 1
    }
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    Get-ChildItem -LiteralPath $stagedDir -Force | Copy-Item -Destination $targetDir -Recurse -Force
    Remove-Item -LiteralPath $stagedDir -Recurse -Force
    Write-CliOutput "  $($C.g)[PASS]$($C.n) Published $name to $targetDir"
    Write-CliOutput "$($C.d)  Agents can now discover it.$($C.n)`n"
}

function Write-GraduateStagedSkills {
    $staged = @(Get-ChildItem -LiteralPath (Get-GraduateStagedSkillsDirectory) -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md') -PathType Leaf })
    if ($staged.Count -gt 0) {
        Write-CliOutput "`n$($C.y)  Staged for review (not yet discoverable):$($C.n)"
        foreach ($skill in $staged) { Write-CliOutput "    $($skill.Name) -> frontier graduate publish $($skill.Name)" }
    }
}

function Invoke-GraduateList {
    $patternsFile = Join-Path $Script:FRONTIER_STATE_DIR 'patterns' 'discovered.yaml'

    if (-not (Test-Path $patternsFile)) {
        Write-CliOutput "$($C.y)  No patterns found. Run 'frontier discover' first.$($C.n)"
        Write-GraduateStagedSkills
        return
    }

    $content = Get-Content $patternsFile -Raw -Encoding utf8
    $patterns = @()
    $currentPattern = $null
    foreach ($yamlLine in ($content -split "`n")) {
        if ($yamlLine -match '^\s*- id:\s*(.+)') {
            if ($currentPattern) { $patterns += [PSCustomObject]$currentPattern }
            $currentPattern = @{ id = $Matches[1].Trim(); confidence = 0.5; observations = 0; domain = 'general' }
        } elseif ($currentPattern -and $yamlLine -match '^\s+confidence:\s*([\d.]+)') {
            $currentPattern.confidence = [double]$Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+observations:\s*(\d+)') {
            $currentPattern.observations = [int]$Matches[1]
        } elseif ($currentPattern -and $yamlLine -match '^\s+domain:\s*(.+)') {
            $currentPattern.domain = $Matches[1].Trim()
        }
    }
    if ($currentPattern) { $patterns += [PSCustomObject]$currentPattern }

    $candidates = @($patterns | Where-Object { $_.confidence -ge 0.80 -and $_.observations -ge 5 })
    $building = @($patterns | Where-Object { $_.confidence -lt 0.80 -or $_.observations -lt 5 })

    Write-CliOutput "`n$($C.c)  Graduation Candidates$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    if ($candidates.Count -gt 0) {
        Write-CliOutput "$($C.g)  Ready to graduate:$($C.n)"
        foreach ($candidate in $candidates) {
            Write-CliOutput "    [*] $($candidate.id) (conf: $([string]::Format('{0:F2}', $candidate.confidence)), obs: $($candidate.observations), domain: $($candidate.domain))"
        }
    } else {
        Write-CliOutput "$($C.y)  No patterns ready yet.$($C.n)"
    }

    if ($building.Count -gt 0) {
        Write-CliOutput "`n$($C.d)  Building confidence:$($C.n)"
        foreach ($b in ($building | Sort-Object { -($_.confidence) } | Select-Object -First 10)) {
            Write-CliOutput "    $($C.d)  $($b.id) (conf: $([string]::Format('{0:F2}', $b.confidence)), obs: $($b.observations))$($C.n)"
        }
    }
    Write-GraduateStagedSkills
    Write-CliOutput ""
}

function Invoke-GraduateHelp {
    Write-CliOutput "`n$($C.c)  Graduate Commands$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    Write-CliOutput "    frontier graduate               Stage high-confidence patterns as skills for review"
    Write-CliOutput "    frontier graduate run           Same as above (default)"
    Write-CliOutput "    frontier graduate list          Preview candidates and staged skills"
    Write-CliOutput "    frontier graduate preview       Same as list"
    Write-CliOutput "    frontier graduate publish <name> Copy a reviewed staged skill into .github/skills/development/"
    Write-CliOutput ""
    Write-CliOutput "$($C.d)  Patterns need confidence > 0.80 and 5+ observations to graduate.$($C.n)"
    Write-CliOutput "$($C.d)  Staged skills live under the Frontier state patterns/staged-skills/ folder and are not loaded by agents until published.$($C.n)"
    Write-CliOutput ""
}
