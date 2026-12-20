# Frontier CLI module 'backlog-format': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-LocalBacklogIssues {
    $backend = Get-LocalIssueBackend
    if ($backend -eq 'backlog') {
        $paths = Get-BacklogLocalPaths
        $records = @()
        foreach ($pair in @(
            @{ Path = $paths.tasksDir; State = 'open' },
            @{ Path = $paths.completedDir; State = 'closed' }
        )) {
            if (-not (Test-Path $pair.Path)) { continue }
            $records += @(Get-ChildItem $pair.Path -Filter '*.md' -File -ErrorAction SilentlyContinue |
                ForEach-Object { Convert-BacklogTaskFileToFrontierIssue $_.FullName $pair.State } |
                Where-Object { $_ })
        }
        return @($records | Sort-Object -Property number)
    }

    if ((Get-PersistenceMode) -eq 'git') {
        $files = Get-GitFileList 'issues'
        return @($files | Where-Object { $_ -match '\.json$' } | ForEach-Object {
            Read-GitJson "issues/$_"
        } | Where-Object { $_ } | Sort-Object -Property number)
    }

    if (-not (Test-Path $Script:ISSUES_DIR)) { return @() }
    return @(Get-ChildItem $Script:ISSUES_DIR -Filter '*.json' |
        ForEach-Object { Read-JsonFile $_.FullName } |
        Where-Object { $_ } |
        Sort-Object -Property number)
}

function Remove-SurroundingQuotes([string]$value) {
    $trimmed = [string]$value
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return '' }
    $trimmed = $trimmed.Trim()
    if ($trimmed.Length -ge 2) {
        if ($trimmed.StartsWith("'") -and $trimmed.EndsWith("'")) {
            return $trimmed.Substring(1, $trimmed.Length - 2).Replace("''", "'")
        }
        if ($trimmed.StartsWith('"') -and $trimmed.EndsWith('"')) {
            return $trimmed.Substring(1, $trimmed.Length - 2)
        }
    }
    return $trimmed
}

function ConvertFrom-BacklogInlineArray([string]$value) {
    $trimmed = [string]$value
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return @() }
    $trimmed = $trimmed.Trim()
    if ($trimmed -eq '[]') { return @() }
    if (-not ($trimmed.StartsWith('[') -and $trimmed.EndsWith(']'))) { return @() }
    $inner = $trimmed.Substring(1, $trimmed.Length - 2).Trim()
    if (-not $inner) { return @() }
    return @(($inner -split ',') | ForEach-Object { Remove-SurroundingQuotes $_ } | Where-Object { $_ })
}

function ConvertFrom-BacklogYamlFrontmatter([string]$yamlText) {
    $metadata = @{}
    $currentArrayKey = ''
    foreach ($rawLine in ($yamlText -split '\r?\n')) {
        if ($rawLine -match '^\s*$') { continue }
        if ($rawLine.TrimStart().StartsWith('#')) { continue }

        if ($rawLine -match '^\s{2,}-\s*(.*)$' -and $currentArrayKey) {
            $itemValue = Remove-SurroundingQuotes $Matches[1]
            if (-not $metadata.ContainsKey($currentArrayKey)) { $metadata[$currentArrayKey] = @() }
            $metadata[$currentArrayKey] = @($metadata[$currentArrayKey]) + @($itemValue)
            continue
        }

        $currentArrayKey = ''
        if ($rawLine -match '^([A-Za-z0-9_]+)\s*:\s*(.*)$') {
            $key = [string]$Matches[1]
            $value = [string]$Matches[2]
            if ([string]::IsNullOrWhiteSpace($value)) {
                $metadata[$key] = @()
                $currentArrayKey = $key
                continue
            }

            if ($value.Trim().StartsWith('[') -and $value.Trim().EndsWith(']')) {
                $metadata[$key] = @(ConvertFrom-BacklogInlineArray $value)
                continue
            }

            $metadata[$key] = Remove-SurroundingQuotes $value
        }
    }
    return $metadata
}

function Get-BacklogFrontmatterParts([string]$content) {
    if ($content -match '(?ms)^---\s*\r?\n(?<yaml>.*?)\r?\n---\s*\r?\n?(?<body>.*)$') {
        return [PSCustomObject]@{
            metadata = ConvertFrom-BacklogYamlFrontmatter $Matches['yaml']
            body = [string]$Matches['body']
        }
    }
    return [PSCustomObject]@{
        metadata = @{}
        body = [string]$content
    }
}

function Read-BacklogConfigMetadata([string]$configPath) {
    if (-not (Test-Path $configPath)) { return @{} }
    try {
        $content = Get-Content $configPath -Raw -Encoding utf8
    } catch {
        return @{}
    }
    return ConvertFrom-BacklogYamlFrontmatter $content
}

function Get-BacklogLocalResolution {
    $rootConfigPath = Join-Path $Script:ROOT 'backlog.config.yml'
    $rootMetadata = Read-BacklogConfigMetadata $rootConfigPath
    $configuredDir = ''
    if ($rootMetadata.ContainsKey('backlog_directory')) { $configuredDir = [string]$rootMetadata['backlog_directory'] }
    elseif ($rootMetadata.ContainsKey('backlogDirectory')) { $configuredDir = [string]$rootMetadata['backlogDirectory'] }

    if (-not [string]::IsNullOrWhiteSpace($configuredDir)) {
        $normalizedDir = $configuredDir.Trim().Trim('/').Trim('\\')
        return [PSCustomObject]@{
            backlogDir = $normalizedDir
            backlogPath = Join-Path $Script:ROOT $normalizedDir
            configPath = $rootConfigPath
            configSource = 'root'
            exists = (Test-Path (Join-Path $Script:ROOT $normalizedDir))
        }
    }

    foreach ($dirName in @('backlog', '.backlog')) {
        $dirPath = Join-Path $Script:ROOT $dirName
        $configCandidates = @(
            (Join-Path $dirPath 'config.yml'),
            (Join-Path $dirPath 'config.yaml')
        )
            $configPath = $configCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
        if ($configPath) {
            return [PSCustomObject]@{
                backlogDir = $dirName
                backlogPath = $dirPath
                configPath = $configPath
                configSource = 'folder'
                exists = $true
            }
        }
        if (Test-Path $dirPath) {
            return [PSCustomObject]@{
                backlogDir = $dirName
                backlogPath = $dirPath
                configPath = (Join-Path $dirPath 'config.yml')
                configSource = 'folder'
                exists = $true
            }
        }
    }

    return [PSCustomObject]@{
        backlogDir = 'backlog'
        backlogPath = (Join-Path $Script:ROOT 'backlog')
        configPath = (Join-Path $Script:ROOT 'backlog' 'config.yml')
        configSource = 'folder'
        exists = $false
    }
}

function Get-LocalIssueBackend {
    if ((Get-PersistenceMode) -eq 'git') { return 'json' }
    $cfg = Get-FrontierConfig
    $configured = [string](Get-ConfigValue $cfg 'localBackend' '')
    if (-not [string]::IsNullOrWhiteSpace($configured)) {
        $normalized = $configured.Trim().ToLowerInvariant()
        if ($normalized -eq 'backlog') { return 'backlog' }
        return 'json'
    }

    $resolution = Get-BacklogLocalResolution
    if ($resolution.exists) { return 'backlog' }
    return 'json'
}

function Get-BacklogLocalPaths {
    $resolution = Get-BacklogLocalResolution
    return [PSCustomObject]@{
        backlogDir = $resolution.backlogDir
        backlogPath = $resolution.backlogPath
        configPath = $resolution.configPath
        tasksDir = (Join-Path $resolution.backlogPath 'tasks')
        completedDir = (Join-Path $resolution.backlogPath 'completed')
        configSource = $resolution.configSource
    }
}

function Get-BacklogTaskPrefix {
    $paths = Get-BacklogLocalPaths
    $metadata = Read-BacklogConfigMetadata $paths.configPath
    if ($metadata.ContainsKey('task_prefix') -and -not [string]::IsNullOrWhiteSpace([string]$metadata['task_prefix'])) {
        return [string]$metadata['task_prefix']
    }
    if ($metadata.ContainsKey('taskPrefix') -and -not [string]::IsNullOrWhiteSpace([string]$metadata['taskPrefix'])) {
        return [string]$metadata['taskPrefix']
    }
    return 'task'
}

function Format-BacklogTaskId([string]$taskPrefix, [int]$number) {
    return "{0}-{1}" -f $taskPrefix.ToUpperInvariant(), $number
}

function Format-BacklogTaskDependencyId([string]$taskPrefix, [int]$number) {
    return "{0}-{1}" -f $taskPrefix.ToLowerInvariant(), $number
}

function Get-BacklogTaskNumber([string]$taskId) {
    if ([string]::IsNullOrWhiteSpace($taskId)) { return 0 }
    $trimmed = $taskId.Trim()
    if ($trimmed -match '^[A-Za-z]+-(\d+)$') { return [int]$Matches[1] }
    return 0
}

function Convert-FrontierLabelsToBacklogPriority([string[]]$labels) {
    foreach ($label in @($labels)) {
        switch ([string]$label) {
            'priority:p0' { return 'urgent' }
            'priority:p1' { return 'high' }
            'priority:p2' { return 'medium' }
            'priority:p3' { return 'low' }
        }
    }
    return 'medium'
}

function Convert-BacklogPriorityToFrontierLabel([string]$priority) {
    switch (($priority ?? '').Trim().ToLowerInvariant()) {
        'urgent' { return 'priority:p0' }
        'critical' { return 'priority:p0' }
        'high' { return 'priority:p1' }
        'medium' { return 'priority:p2' }
        'low' { return 'priority:p3' }
        default { return '' }
    }
}

function Get-FrontierMetadataFromMarkdown([string]$content) {
    if ($content -match '(?ms)<!--\s*AGENTX:METADATA\s*(?<json>\{.*?\})\s*-->') {
        try { return ($Matches['json'] | ConvertFrom-Json -Depth 10) } catch { return $null }
    }
    return $null
}
