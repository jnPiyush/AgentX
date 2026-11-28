# Frontier CLI module 'work': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# READY: Show unblocked work
# ---------------------------------------------------------------------------




function Get-AllIssues {
    return @(Get-ProviderIssues)
}

function Get-IssueDeps($issue) {
    $deps = @{ blocks = @(); blocked_by = @() }
    if ($issue -and $issue.PSObject.Properties['dependencies']) {
        $deps.blocked_by = @($issue.dependencies | ForEach-Object { [int]$_ } | Where-Object { $_ -gt 0 })
    }
    if (-not $issue.body) { return $deps }
    $inDeps = $false
    foreach ($line in ($issue.body -split "`n")) {
        if ($line -match '^\s*##\s*Dependencies') { $inDeps = $true; continue }
        if ($line -match '^\s*##\s' -and $inDeps) { break }
        if (-not $inDeps) { continue }
        if ($line -match '^\s*-?\s*Blocks:\s*(.+)') {
            $deps.blocks = @([regex]::Matches($Matches[1], '#(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
        }
        if (-not $issue.PSObject.Properties['dependencies'] -and $line -match '^\s*-?\s*Blocked[- ]by:\s*(.+)') {
            $deps.blocked_by = @([regex]::Matches($Matches[1], '#(\d+)') | ForEach-Object { [int]$_.Groups[1].Value })
        }
    }
    return $deps
}

function Get-UnresolvedIssueDependencies($Issue, [array]$AllIssues) {
    foreach ($id in (Get-IssueDeps $Issue).blocked_by) {
        $dependency = $AllIssues | Where-Object { $_.number -eq $id } | Select-Object -First 1
        if (-not $dependency) { $dependency = Get-ProviderIssue $id }
        if (-not $dependency -or ([string]$dependency.state).ToLowerInvariant() -ne 'closed') { $id }
    }
}

function Get-IssuePriority($issue) {
    $issueLabels = if ($null -ne $issue.labels) { @($issue.labels) } else { @() }
    foreach ($l in $issueLabels) {
        $label = if ($l -is [string]) { $l } elseif ($null -ne $l.name) { $l.name } else { '' }
        if ($label -match 'priority:p(\d)') { return [int]$Matches[1] }
    }

    if ($issue -and $issue.PSObject.Properties['priority']) {
        switch (([string]$issue.priority).Trim().ToLowerInvariant()) {
            'urgent' { return 0 }
            'critical' { return 0 }
            'high' { return 1 }
            'medium' { return 2 }
            'low' { return 3 }
        }
    }

    return 9
}

function Get-IssueType($issue) {
    $issueLabels = if ($null -ne $issue.labels) { @($issue.labels) } else { @() }
    foreach ($l in $issueLabels) {
        $label = if ($l -is [string]) { $l } elseif ($null -ne $l.name) { $l.name } else { '' }
        if ($label -match 'type:(\w+)') { return $Matches[1] }
    }
    return 'story'
}

function Invoke-ReadyCmd {
    $all = Get-AllIssues
    $providerInfo = Get-FrontierProviderInfo
    $usesExplicitReadyState = $providerInfo.readyUsesExplicitReadyState -or ($providerInfo.name -eq 'github' -and (Test-GitHubProjectConfigured))
    $open = if ($usesExplicitReadyState) {
        @($all | Where-Object { $_.state -eq 'open' -and $_.status -eq 'Ready' })
    } else {
        @($all | Where-Object { $_.state -eq 'open' })
    }

    $ready = @($open | Where-Object {
        @(Get-UnresolvedIssueDependencies $_ $all).Count -eq 0
    } | Sort-Object { Get-IssuePriority $_ })

    if ($Script:JsonOutput) { $ready | ConvertTo-Json -Depth 5; return }
    if ($ready.Count -eq 0) { Write-CliOutput 'No ready work found.'; return }

    Write-CliOutput "`n$($C.c)  Ready Work (unblocked, sorted by priority):$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    foreach ($i in $ready) {
        $p = Get-IssuePriority $i
        $pLabel = if ($p -lt 9) { "P$p" } else { '  ' }
        $pc = switch ($p) { 0 { $C.r } 1 { $C.y } default { $C.d } }
        $typ = Get-IssueType $i

        Write-CliOutput "  $pc[$pLabel]$($C.n) $($C.c)#$($i.number)$($C.n) $($C.d)($typ)$($C.n) $($i.title)"
    }
    Write-CliOutput ''
}

# ---------------------------------------------------------------------------
# STATE: Agent status tracking
# ---------------------------------------------------------------------------

function Invoke-StateCmd {
    $agent = Get-Flag @('-a', '--agent')
    $set = Get-Flag @('-s', '--set')
    $issue = [int](Get-Flag @('-i', '--issue') '0')

    $data = Read-JsonFile $Script:STATE_FILE
    if (-not $data) { $data = [PSCustomObject]@{} }

    if ($agent -and $set) {
        $entry = [PSCustomObject]@{ status = $set; issue = $(if ($issue) { $issue } else { $null }); lastActivity = Get-Timestamp }
        $data | Add-Member -NotePropertyName $agent -NotePropertyValue $entry -Force
        Write-JsonFile $Script:STATE_FILE $data
        Write-CliOutput "$($C.g)  Agent '$agent' -> $set$($C.n)"
        if ($issue) { Write-CliOutput "$($C.d)  Working on: #$issue$($C.n)" }
        return
    }

    if ($Script:JsonOutput) { $data | ConvertTo-Json -Depth 5; return }

    Write-CliOutput "`n$($C.c)  Agent Status:$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
    $agents = @('product-manager', 'ux-designer', 'architect', 'engineer', 'reviewer', 'auto-fix-reviewer', 'devops-engineer', 'data-scientist', 'tester', 'fabric-engineer', 'power-platform-builder', 'powerbi-analyst', 'consulting-research', 'agile-coach')
    foreach ($a in $agents) {
        $prop = $data.PSObject.Properties[$a]
        $info = if ($prop) { $prop.Value } else { $null }
        $status = if ($info -and $info.status) { $info.status } else { 'idle' }
        $sc = switch ($status) { 'working' { $C.y } 'reviewing' { $C.m } 'stuck' { $C.r } 'done' { $C.g } default { $C.d } }
        $ref = if ($info -and $info.issue) { " -> #$($info.issue)" } else { '' }
        $dt = if ($info -and $info.lastActivity) { " ($("$($info.lastActivity)".Substring(0, 10)))" } else { '' }
        Write-CliOutput "  $($C.w)$a$($C.n) $sc[$status]$($C.n)$($C.d)$ref$dt$($C.n)"
    }
    Write-CliOutput ''
}

# ---------------------------------------------------------------------------
# DEPS: Dependency check
# ---------------------------------------------------------------------------

function Invoke-DepsCmd {
    $rawNum = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { Get-Flag @('-n', '--number') '0' }
    $num = [int]$rawNum
    if (-not $num) { Write-CliOutput 'Usage: frontier deps <issue-number>'; exit 1 }

    $all = Get-AllIssues
    $issue = $all | Where-Object { $_.number -eq $num } | Select-Object -First 1
    if (-not $issue) { $issue = Get-ProviderIssue $num }
    if (-not $issue) { Write-CliOutput "Error: Issue #$num not found"; exit 1 }

    $deps = Get-IssueDeps $issue
    $hasBlockers = $false

    Write-CliOutput "`n$($C.c)  Dependency Check: #$num - $($issue.title)$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    if ($deps.blocked_by.Count -gt 0) {
        Write-CliOutput "$($C.y)  Blocked by:$($C.n)"
        foreach ($bid in $deps.blocked_by) {
            $b = $all | Where-Object { $_.number -eq $bid } | Select-Object -First 1
            if (-not $b) { $b = Get-ProviderIssue $bid }
            if ($b) {
                $ok = $b.state -eq 'closed'
                $mark = if ($ok) { "$($C.g)[PASS]" } else { "$($C.r)[FAIL]" }
                Write-CliOutput "    $mark #$bid - $($b.title) [$($b.state)]$($C.n)"
                if (-not $ok) { $hasBlockers = $true }
            } else {
                Write-CliOutput "    $($C.y)? #$bid - (not found)$($C.n)"
                $hasBlockers = $true
            }
        }
    } else {
        Write-CliOutput "$($C.g)  No blockers - ready to start.$($C.n)"
    }

    if ($deps.blocks.Count -gt 0) {
        Write-CliOutput "$($C.d)  Blocks:$($C.n)"
        foreach ($bid in $deps.blocks) {
            $b = $all | Where-Object { $_.number -eq $bid } | Select-Object -First 1
            $bTitle = if ($b -and $b.title) { $b.title } else { '(not found)' }
            Write-CliOutput "$($C.d)    -> #$bid - $bTitle$($C.n)"
        }
    }

    if ($hasBlockers) {
        Write-CliOutput "`n$($C.r)  [WARN] BLOCKED - resolve open blockers first.$($C.n)`n"
    } else {
        Write-CliOutput "`n$($C.g)  [PASS] All clear - issue is unblocked.$($C.n)`n"
    }
}

# ---------------------------------------------------------------------------
# DIGEST: Weekly summary
# ---------------------------------------------------------------------------

function Invoke-DigestCmd {
    if (-not (Test-Path $Script:DIGESTS_DIR)) { New-Item -ItemType Directory -Path $Script:DIGESTS_DIR -Force | Out-Null }
    $all = Get-AllIssues
    $closed = @($all | Where-Object { $_.state -eq 'closed' } | Sort-Object {
        if ($null -ne $_.updated) { $_.updated } else { '' }
    } -Descending)

    if ($closed.Count -eq 0) { Write-CliOutput 'No closed issues to digest.'; return }

    $d = Get-Date
    $weekOfYear = [math]::Ceiling(($d.DayOfYear + [int]([datetime]::new($d.Year, 1, 1)).DayOfWeek) / 7)
    $weekNum = '{0}-W{1:D2}' -f $d.Year, [int]$weekOfYear
    $digestFile = Join-Path $Script:DIGESTS_DIR "DIGEST-$weekNum.md"

    $lines = @(
        "# Weekly Digest - $weekNum", ''
        "> Auto-generated on $($d.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm'))", ''
        '## Completed Issues', ''
        '| # | Type | Title | Closed |', '|---|------|-------|--------|'
    )
    foreach ($i in $closed) {
        $typ = Get-IssueType $i
        $updatedStr = if ($null -ne $i.updated) { "$($i.updated)" } else { '' }
        $closedDate = if ($updatedStr.Length -ge 10) { $updatedStr.Substring(0, 10) } else { $updatedStr }
        $lines += "| #$($i.number) | $typ | $($i.title) | $closedDate |"
    }
    $lines += @('', '## Key Decisions', '', '_Review closed issues above and note key decisions._', ''
        '## Outcomes', '', "- **Issues closed**: $($closed.Count)", "- **Generated**: $($d.ToString('yyyy-MM-dd'))", '')

    $lines -join "`n" | Set-Content $digestFile -Encoding utf8
    Write-CliOutput "$($C.g)  Digest generated: $digestFile$($C.n)"
    Write-CliOutput "$($C.d)  Closed issues: $($closed.Count)$($C.n)"
}

# ---------------------------------------------------------------------------
# WORKFLOW: Show/run workflow steps
# ---------------------------------------------------------------------------

function Invoke-WorkflowCmd {
    $agentName = if ($Script:SubArgs.Count -gt 0 -and -not $Script:SubArgs[0].StartsWith('-')) {
        $Script:SubArgs[0]
    } else {
        Get-Flag @('-t', '--type', '-Type', '--Type')
    }

    if (-not $agentName) {
        Write-CliOutput "`n$($C.c)  Agent Handoff Chains:$($C.n)"
        Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"
        foreach ($agentFilePath in (Get-AgentDefinitionFiles)) {
            $f = Get-Item $agentFilePath
                $name = $f.BaseName -replace '\.agent$', ''
                $content = Get-Content $f.FullName -Raw -Encoding utf8
                $desc = ''
                if ($content -match '(?m)^description:\s*[''"]?(.+?)[''"]?\s*$') { $desc = $Matches[1] }
                Write-CliOutput "  $($C.w)$name$($C.n) $($C.d)- $desc$($C.n)"
        }
        Write-CliOutput "`n$($C.d)  Usage: frontier workflow <agent-name|issue-type>$($C.n)"
        Write-CliOutput "$($C.d)  Examples: frontier workflow engineer, frontier workflow feature, frontier workflow bug$($C.n)`n"
        return
    }

    $typeAliasMap = @{
        'bug' = 'engineer'
        'data-science' = 'data-scientist'
        'devops' = 'devops'
        'docs' = 'engineer'
        'epic' = 'product-manager'
        'feature' = 'architect'
        'fabric' = 'fabric-engineer'
        'lowcode' = 'power-platform-builder'
        'power-platform' = 'power-platform-builder'
        'powerbi' = 'powerbi-analyst'
        'spike' = 'architect'
        'story' = 'engineer'
        'testing' = 'tester'
    }
    if ($typeAliasMap.ContainsKey($agentName)) {
        $agentName = $typeAliasMap[$agentName]
    }

    $agentFile = Resolve-AgentDefinitionFile $agentName
    if (-not (Test-Path $agentFile)) { Write-CliOutput "Error: Agent '$agentName' not found"; exit 1 }

    $content = Get-Content $agentFile -Raw -Encoding utf8

    # Extract handoffs from YAML frontmatter
    $handoffs = @()
    if ($content -match '(?s)^---\r?\n(.+?)\r?\n---') {
        $fm = $Matches[1]
        # Parse handoffs: array
        $inHandoffs = $false
        foreach ($line in ($fm -split '\r?\n')) {
            if ($line -match '^\s*handoffs:\s*$') { $inHandoffs = $true; continue }
            if ($inHandoffs -and $line -match '^\s+-\s+') {
                # Start of a new handoff entry
                $agent = ''; $label = ''
                if ($line -match 'agent:\s*(.+)') { $agent = $Matches[1].Trim().Trim("'`"") }
            }
            if ($inHandoffs -and $line -match '^\s+agent:\s*(.+)') { $agent = $Matches[1].Trim().Trim("'`"") }
            if ($inHandoffs -and $line -match '^\s+label:\s*(.+)') { $label = $Matches[1].Trim().Trim("'`"") }
            if ($inHandoffs -and $line -match '^\s+send:\s*(.+)') {
                if ($agent) { $handoffs += [PSCustomObject]@{ agent = $agent; label = $label } }
            }
            # Stop parsing handoffs when we hit a non-indented line (next top-level key)
            if ($inHandoffs -and $line -match '^\w' -and $line -notmatch '^\s*handoffs:') { $inHandoffs = $false }
        }
    }

    Write-CliOutput "`n$($C.c)  Handoff Chain: $agentName$($C.n)"
    Write-CliOutput "$($C.d)  ---------------------------------------------$($C.n)"

    if ($handoffs.Count -eq 0) {
        Write-CliOutput "  $($C.d)(no handoffs defined)$($C.n)"
    } else {
        $n = 1
        foreach ($h in $handoffs) {
            Write-CliOutput "  $($C.c)$n.$($C.n) -> $($C.y)$($h.agent)$($C.n) $($C.d)$($h.label)$($C.n)"
            $n++
        }
    }
    Write-CliOutput ''
}
