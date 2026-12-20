# Frontier CLI module 'backlog-store': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-MarkdownSectionContent([string]$content, [string]$heading) {
    $pattern = '(?ms)^##\s+' + [regex]::Escape($heading) + '\s*\r?\n(?<section>.*?)(?=^##\s|\z)'
    $match = [regex]::Match($content, $pattern)
    if (-not $match.Success) { return '' }
    return $match.Groups['section'].Value.Trim()
}

function Remove-MarkdownSection([string]$content, [string]$heading) {
    $pattern = '(?ms)^##\s+' + [regex]::Escape($heading) + '\s*\r?\n.*?(?=^##\s|\z)'
    return ([regex]::Replace($content, $pattern, '')).Trim()
}

function Set-MarkdownSectionContent([string]$content, [string]$heading, [string]$sectionContent) {
    $replacement = "## $heading`n`n$($sectionContent.Trim())"
    $pattern = '(?ms)^##\s+' + [regex]::Escape($heading) + '\s*\r?\n.*?(?=^##\s|\z)'
    if ([regex]::IsMatch($content, $pattern)) {
        $updated = [regex]::Replace($content, $pattern, $replacement, 1)
        return $updated.Trim() + "`n"
    }
    if ([string]::IsNullOrWhiteSpace($content)) {
        return $replacement + "`n"
    }
    return ($content.Trim() + "`n`n" + $replacement + "`n")
}

function Format-YamlScalar([string]$value) {
    $escaped = ([string]$value).Replace("'", "''")
    return "'$escaped'"
}

function Format-BacklogTaskFileName([string]$taskPrefix, [int]$number, [string]$title) {
    $safeTitle = [string]$title
    foreach ($char in [System.IO.Path]::GetInvalidFileNameChars()) {
        $safeTitle = $safeTitle.Replace([string]$char, '-')
    }
    foreach ($char in @('[', ']')) {
        $safeTitle = $safeTitle.Replace($char, '-')
    }
    $safeTitle = ($safeTitle -replace '\s+', '-').Trim('-')
    $safeTitle = ($safeTitle -replace '-{2,}', '-')
    if (-not $safeTitle) { $safeTitle = "issue-$number" }
    return "{0}-{1} - {2}.md" -f $taskPrefix.ToLowerInvariant(), $number, $safeTitle
}

function Initialize-BacklogLocalStructure {
    $paths = Get-BacklogLocalPaths
    foreach ($dir in @($paths.backlogPath, $paths.tasksDir, $paths.completedDir)) {
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    }

    if (-not (Test-Path $paths.configPath)) {
        $projectName = Split-Path $Script:ROOT -Leaf
        $configContent = @(
            "project_name: $(Format-YamlScalar $projectName)",
            "default_status: 'Backlog'",
            "statuses: ['Backlog', 'Ready', 'In Progress', 'In Review', 'Done']",
            'labels: []',
            'milestones: []',
            'definition_of_done: []',
            'date_format: yyyy-mm-dd hh:mm',
            'auto_open_browser: true',
            'default_port: 6420',
            'remote_operations: true',
            'auto_commit: false',
            'zero_padded_ids: 0',
            'bypass_git_hooks: false',
            'check_active_branches: true',
            'active_branch_days: 30',
            "task_prefix: 'task'"
        ) -join "`n"
        $parentDir = Split-Path $paths.configPath -Parent
        if (-not (Test-Path $parentDir)) { New-Item -ItemType Directory -Path $parentDir -Force | Out-Null }
        Set-Content -LiteralPath $paths.configPath -Value $configContent -Encoding utf8
    }
}

function Convert-BacklogTaskFileToFrontierIssue([string]$path, [string]$defaultState) {
    if (-not (Test-Path $path)) { return $null }
    try {
        $content = Get-Content -LiteralPath $path -Raw -Encoding utf8
    } catch {
        return $null
    }
    $parts = Get-BacklogFrontmatterParts $content
    $metadata = $parts.metadata
    $taskId = if ($metadata.ContainsKey('id')) { [string]$metadata['id'] } else { '' }
    $number = Get-BacklogTaskNumber $taskId
    if ($number -le 0) { return $null }

    $labels = @()
    if ($metadata.ContainsKey('labels')) { $labels = @($metadata['labels']) }
    $priorityValue = if ($metadata.ContainsKey('priority')) { [string]$metadata['priority'] } else { '' }
    $priorityLabel = Convert-BacklogPriorityToFrontierLabel $priorityValue
    if ($priorityLabel -and $priorityLabel -notin $labels) { $labels += $priorityLabel }

    $dependencies = @()
    if ($metadata.ContainsKey('dependencies')) {
        $dependencies = @($metadata['dependencies'] | ForEach-Object { Get-BacklogTaskNumber ([string]$_) } | Where-Object { $_ -gt 0 })
    }

    $agentxMetadata = Get-FrontierMetadataFromMarkdown $parts.body
    $comments = if ($agentxMetadata -and $agentxMetadata.PSObject.Properties['comments']) { @($agentxMetadata.comments) } else { @() }
    $description = Get-MarkdownSectionContent $parts.body 'Description'
    $status = if ($metadata.ContainsKey('status')) { [string]$metadata['status'] } else { '' }
    $normalizedState = if ($defaultState -eq 'closed' -or $status -eq 'Done') { 'closed' } else { 'open' }

    return [PSCustomObject]@{
        number = $number
        title = if ($metadata.ContainsKey('title')) { [string]$metadata['title'] } else { "Issue $number" }
        body = $description
        labels = @($labels)
        status = $status
        state = $normalizedState
        created = if ($metadata.ContainsKey('created_date')) { [string]$metadata['created_date'] } else { '' }
        updated = if ($metadata.ContainsKey('updated_date')) { [string]$metadata['updated_date'] } else { '' }
        comments = @($comments)
        dependencies = @($dependencies)
        priority = $priorityValue
        filePath = $path
        taskId = $taskId
    }
}

function Get-BacklogIssueRecord([int]$num) {
    return Get-LocalBacklogIssues | Where-Object { [int]$_.number -eq $num } | Select-Object -First 1
}

function Build-BacklogTaskContent($issue, [string]$existingContent = '') {
    $taskPrefix = Get-BacklogTaskPrefix
    $taskId = Format-BacklogTaskId $taskPrefix ([int]$issue.number)
    $labels = @($issue.labels | ForEach-Object { [string]$_ } | Where-Object { $_ })
    $dependencies = @()
    if ($issue.PSObject.Properties['dependencies']) {
        $dependencies = @($issue.dependencies | ForEach-Object { [int]$_ } | Where-Object { $_ -gt 0 })
    }
    $priority = Convert-FrontierLabelsToBacklogPriority $labels

    $frontmatterLines = @(
        '---',
        "id: $(Format-YamlScalar $taskId)",
        "title: $(Format-YamlScalar ([string]$issue.title))",
        "status: $(Format-YamlScalar ([string]$issue.status))",
        'assignee: []',
        "created_date: $(Format-YamlScalar ([string]$issue.created))",
        "updated_date: $(Format-YamlScalar ([string]$issue.updated))"
    )

    if (@($labels).Count -gt 0) {
        $frontmatterLines += 'labels:'
        foreach ($label in $labels) {
            $frontmatterLines += "  - $(Format-YamlScalar $label)"
        }
    } else {
        $frontmatterLines += 'labels: []'
    }

    if (@($dependencies).Count -gt 0) {
        $frontmatterLines += 'dependencies:'
        foreach ($dependency in $dependencies) {
            $frontmatterLines += "  - $(Format-YamlScalar (Format-BacklogTaskDependencyId $taskPrefix $dependency))"
        }
    } else {
        $frontmatterLines += 'dependencies: []'
    }

    $frontmatterLines += "priority: $(Format-YamlScalar $priority)"
    $frontmatterLines += '---'

    $bodyContent = if ($existingContent) {
        (Get-BacklogFrontmatterParts $existingContent).body
    } else {
        ''
    }
    $bodyContent = Set-MarkdownSectionContent $bodyContent 'Description' ([string]$issue.body)

    $commentPayload = [PSCustomObject]@{ comments = @($issue.comments) }
    if (@($issue.comments).Count -gt 0) {
        $metadataJson = $commentPayload | ConvertTo-Json -Depth 10
        $metadataSection = "<!-- AGENTX:METADATA`n$metadataJson`n-->"
        $bodyContent = Set-MarkdownSectionContent $bodyContent 'Frontier Metadata' $metadataSection
    } else {
        $bodyContent = Remove-MarkdownSection $bodyContent 'Frontier Metadata'
    }

    return (($frontmatterLines -join "`n") + "`n`n" + $bodyContent.Trim() + "`n")
}

function New-LocalIssue([string]$title, [string]$body, [string[]]$labels) {
    $num = Get-NextIssueNumber
    $issue = [PSCustomObject]@{
        number = $num
        title = $title
        body = $body
        labels = @($labels)
        status = 'Backlog'
        state = 'open'
        created = Get-Timestamp
        updated = Get-Timestamp
        comments = @()
        dependencies = @()
    }
    Save-LocalIssue $issue
    return $issue
}

function Get-LocalIssue([int]$num) {
    if ((Get-LocalIssueBackend) -eq 'backlog') {
        return Get-BacklogIssueRecord $num
    }

    if ((Get-PersistenceMode) -eq 'git') {
        return Read-GitJson "issues/$num.json"
    }
    return Read-JsonFile (Join-Path $Script:ISSUES_DIR "$num.json")
}

function Save-LocalIssue($issue) {
    if ((Get-LocalIssueBackend) -eq 'backlog') {
        Initialize-BacklogLocalStructure
        $paths = Get-BacklogLocalPaths
        $taskPrefix = Get-BacklogTaskPrefix
        $existing = Get-BacklogIssueRecord ([int]$issue.number)
        $targetDir = if ($issue.state -eq 'closed' -or $issue.status -eq 'Done') { $paths.completedDir } else { $paths.tasksDir }
        $targetPath = Join-Path $targetDir (Format-BacklogTaskFileName $taskPrefix ([int]$issue.number) ([string]$issue.title))
        $existingPath = if ($existing -and $existing.PSObject.Properties['filePath']) { [string]$existing.filePath } else { '' }
        $existingContent = if ($existingPath -and (Test-Path $existingPath)) { Get-Content -LiteralPath $existingPath -Raw -Encoding utf8 } else { '' }
        $content = Build-BacklogTaskContent $issue $existingContent
        Set-Content -LiteralPath $targetPath -Value $content -Encoding utf8
        if ($existingPath -and $existingPath -ne $targetPath -and (Test-Path $existingPath)) {
            Remove-Item -LiteralPath $existingPath -Force
        }
        return
    }

    if ((Get-PersistenceMode) -eq 'git') {
        Write-GitJson "issues/$($issue.number).json" $issue "issue: update #$($issue.number) - $($issue.title)"
        return
    }
    if (-not (Test-Path $Script:ISSUES_DIR)) { New-Item -ItemType Directory -Path $Script:ISSUES_DIR -Force | Out-Null }
    Write-JsonFile (Join-Path $Script:ISSUES_DIR "$($issue.number).json") $issue
}
