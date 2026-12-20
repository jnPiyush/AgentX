# Frontier CLI module 'issues-core': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# ISSUE: Local issue manager
# ---------------------------------------------------------------------------




function New-FrontierIssue([string]$title, [string]$body, [string[]]$labels, [string]$issueType = '') {
    $provider = Get-FrontierProvider
    $normalizedLabels = @($labels | Where-Object { $_ })

    if ($provider -eq 'github') {
        $ghArgs = @('issue', 'create', '--title', $title)
        $issueBody = if ([string]::IsNullOrWhiteSpace($body)) { $title } else { $body }
        $ghArgs += @('--body', $issueBody)
        foreach ($label in $normalizedLabels) {
            $ghArgs += @('--label', $label)
        }

        $result = Invoke-GitHubCli $ghArgs "Failed to create GitHub issue '$title'."
        $issueNumber = 0
        $resultText = ($result | Out-String).Trim()
        if ($resultText -match '/issues/(\d+)') {
            $issueNumber = [int]$Matches[1]
        }
        $issue = if ($issueNumber -gt 0) { Get-GitHubIssue $issueNumber } else { $null }
        if (-not $issue) {
            throw 'GitHub issue was created but could not be read back for verification.'
        }
        if (Test-GitHubProjectConfigured) {
            if (-not (Set-GitHubProjectIssueStatus $issue.number 'Backlog' $true) -and -not $Script:JsonOutput) {
                Write-CliOutput "$($C.y)GitHub project status was not updated for issue #$($issue.number). Ensure the configured project is accessible and has a matching Status option.$($C.n)"
            }
        }
        return $issue
    }

    if ($provider -eq 'ado') {
        $project = Get-AdoProjectName
        if ([string]::IsNullOrWhiteSpace($project)) {
            throw 'ADO provider requires organization and project in .frontier/config.json.'
        }

        $workItemType = if ($issueType) { $issueType } else { Convert-FrontierTypeToAdoWorkItemType $normalizedLabels }
        $tagString = if ($normalizedLabels.Count -gt 0) { $normalizedLabels -join '; ' } else { '' }

        $issue = Invoke-AdoOperation -OperationName 'create' -McpBlock {
            $tool = Get-AdoMcpToolName 'create'
            $fields = @{ 'System.Title' = $title }
            if ($body) { $fields['System.Description'] = $body }
            if ($tagString) { $fields['System.Tags'] = $tagString }
            $toolArguments = @{ project = $project; workItemType = $workItemType; fields = $fields }
            $result = Invoke-AdoMcpTool -Tool $tool -Arguments $toolArguments
            $payload = ConvertFrom-AdoMcpToolResult $result
            if ($payload) { return Convert-AdoWorkItemToFrontierIssue $payload }
            return $null
        }

        if (-not $issue) {
            throw "ADO work item '$title' was created but could not be read back for verification."
        }
        return $issue
    }

    return (New-LocalIssue $title $body $normalizedLabels)
}

function Invoke-IssueCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'list' }
    # Shift subargs past the action for issue subcommands
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })
    switch ($action) {
        'create'  { Invoke-IssueCreate }
        'update'  { Invoke-IssueUpdate }
        'close'   { Invoke-IssueClose }
        'get'     { Invoke-IssueGet }
        'comment' { Invoke-IssueComment }
        'list'    { Invoke-IssueList }
        default   { Write-CliOutput "Unknown issue action: $action"; exit 1 }
    }
}

function Get-NextIssueNumber {
    if ((Get-LocalIssueBackend) -eq 'backlog') {
        $result = @{ num = 1 }
        Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
            $existingNumbers = @(Get-LocalBacklogIssues | ForEach-Object { [int]$_.number } | Where-Object { $_ -gt 0 })
            $lockedCfg = Get-FrontierConfig
            $configuredNext = [int](Get-ConfigValue $lockedCfg 'nextIssueNumber' 1)
            $candidate = if (@($existingNumbers).Count -gt 0) { ((($existingNumbers | Measure-Object -Maximum).Maximum) + 1) } else { 1 }
            $result.num = [Math]::Max($candidate, $configuredNext)
            Set-ConfigValue $lockedCfg 'nextIssueNumber' ($result.num + 1)
            Write-JsonFile $Script:CONFIG_FILE $lockedCfg
        }
        return $result.num
    }

    if ((Get-PersistenceMode) -eq 'git') {
        Initialize-GitDataBranch
        $counter = Read-GitJson 'state/counter.json'
        $num = if ($counter -and $counter.PSObject.Properties['nextIssueNumber']) { $counter.nextIssueNumber } else { 1 }
        $newCounter = [PSCustomObject]@{ nextIssueNumber = ($num + 1) }
        Write-GitJson 'state/counter.json' $newCounter "state: increment issue counter to $($num + 1)"
        return $num
    }
    $cfg = Get-FrontierConfig
    $num = if ($cfg.PSObject.Properties['nextIssueNumber']) { $cfg.nextIssueNumber } else { 1 }
    $cfg | Add-Member -NotePropertyName 'nextIssueNumber' -NotePropertyValue ($num + 1) -Force
    Write-JsonFile $Script:CONFIG_FILE $cfg
    return $num
}

function Get-Issue([int]$num) {
    return Get-LocalIssue $num
}

function Convert-GitHubIssueStateToIssueState([string]$state) {
    $normalized = if ($state) { $state.Trim().ToLowerInvariant() } else { '' }
    if ($normalized -eq 'closed') { return 'closed' }
    return 'open'
}

function Convert-GitHubIssueToFrontierIssue($issue, [string]$status = '') {
    $getProp = {
        param($obj, $name)
        if ($null -eq $obj) { return $null }
        $prop = $obj.PSObject.Properties[$name]
        if ($prop) { return $prop.Value }
        return $null
    }
    $labelsValue = & $getProp $issue 'labels'
    $issueLabels = if ($null -ne $labelsValue) { @($labelsValue) } else { @() }
    $bodyValue = & $getProp $issue 'body'
    $stateValue = & $getProp $issue 'state'
    $urlValue = & $getProp $issue 'url'
    $commentsValue = & $getProp $issue 'comments'
    return [PSCustomObject]@{
        number = $issue.number
        title = $issue.title
        body = if ($bodyValue) { $bodyValue } else { '' }
        state = Convert-GitHubIssueStateToIssueState $(if ($stateValue) { [string]$stateValue } else { '' })
        url = if ($urlValue) { $urlValue } else { '' }
        labels = @($issueLabels | ForEach-Object {
            if ($_ -is [string]) { $_ } else { $_.name }
        } | Where-Object { $_ })
        status = $status
        comments = @(if ($null -ne $commentsValue) { @($commentsValue) | ForEach-Object {
            $cBody = & $getProp $_ 'body'
            $cCreated = & $getProp $_ 'createdAt'
            [PSCustomObject]@{ body = $cBody; created = $cCreated }
        } })
    }
}

function Convert-AdoStateToIssueState([string]$state) {
    $normalized = if ($state) { $state.Trim().ToLowerInvariant() } else { '' }
    if ($normalized -in @('closed', 'done', 'completed', 'removed')) { return 'closed' }
    return 'open'
}

function Convert-AdoWorkItemToFrontierIssue($item) {
    $fields = if ($item.fields) { $item.fields } else { [PSCustomObject]@{} }
    $tagsRaw = ''
    $tagsProp = $fields.PSObject.Properties['System.Tags']
    if ($tagsProp) { $tagsRaw = [string]$tagsProp.Value }
    $labels = @($tagsRaw -split ';' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $stateProp = $fields.PSObject.Properties['System.State']
    $titleProp = $fields.PSObject.Properties['System.Title']
    $descriptionProp = $fields.PSObject.Properties['System.Description']

    return [PSCustomObject]@{
        number = [int]$item.id
        title = if ($titleProp) { [string]$titleProp.Value } else { "Work item $($item.id)" }
        body = if ($descriptionProp) { [string]$descriptionProp.Value } else { '' }
        state = Convert-AdoStateToIssueState $(if ($stateProp) { [string]$stateProp.Value } else { '' })
        labels = $labels
        status = if ($stateProp) { [string]$stateProp.Value } else { '' }
        comments = @()
    }
}

function Get-GitHubIssue([int]$num) {
    $json = Invoke-GitHubCli @('issue', 'view', "$num", '--json', 'number,title,body,state,url,labels,comments') "Failed to read GitHub issue #$num."
    return Convert-GitHubIssueToFrontierIssue (ConvertFrom-GitHubCliJson $json "GitHub issue #$num")
}

function ConvertFrom-GitHubCliJson($Output, [string]$Context) {
    # Invoke-GitHubCli merges stderr; parse only stdout text records.
    $text = @($Output | Where-Object { $_ -is [string] })
    if ($text.Count -eq 0) { throw "$Context returned no JSON output." }
    return $text | ConvertFrom-Json
}

function Invoke-GitHubCli([string[]]$arguments, [string]$failureMessage, [switch]$AllowEmptyOutput) {
    Assert-GitHubCliAvailable
    $repo = Get-GitHubRepoSlug
    if (-not [string]::IsNullOrWhiteSpace($repo) -and $arguments.Count -gt 0 -and $arguments[0] -eq 'issue' -and ('-R' -notin $arguments) -and ('--repo' -notin $arguments)) {
        $arguments = @($arguments[0], '-R', $repo) + @($arguments[1..($arguments.Count - 1)])
    }
    $output = & gh @arguments 2>&1
    $exitCode = if (Test-Path variable:LASTEXITCODE) { $LASTEXITCODE } else { 0 }
    $outputText = ($output | Out-String).Trim()

    if ($exitCode -ne 0) {
        if ($outputText) {
            throw "$failureMessage $outputText"
        }
        throw $failureMessage
    }

    if (-not $AllowEmptyOutput -and [string]::IsNullOrWhiteSpace($outputText)) {
        throw $failureMessage
    }

    return $output
}

function Get-GitHubRepoSlug {
    $cfg = Get-FrontierConfig
    $adapterRepo = [string](Get-FrontierAdapterValue $cfg 'github' 'repo' '')
    if (-not [string]::IsNullOrWhiteSpace($adapterRepo)) { return $adapterRepo }

    $rootRepo = [string](Get-ConfigValue $cfg 'repo' '')
    if (-not [string]::IsNullOrWhiteSpace($rootRepo)) { return $rootRepo }

    try {
        $remoteUrl = (& git -C $Script:ROOT remote get-url origin 2>$null | Out-String).Trim()
        if ($remoteUrl -match 'github\.com[:/]([^/]+/[^/.]+)') {
            return $Matches[1].Trim()
        }
    } catch { Write-Verbose "Could not resolve GitHub repo from remote URL: $_" }

    return ''
}

function Get-GitHubProjectOwner {
    $cfg = Get-FrontierConfig
    $owner = [string](Get-ConfigValue $cfg 'projectOwner' '')
    if (-not [string]::IsNullOrWhiteSpace($owner)) { return $owner }

    $repo = Get-GitHubRepoSlug
    if ($repo -match '^([^/]+)/') { return $Matches[1] }
    return ''
}

function Get-GitHubProjectNumber {
    $cfg = Get-FrontierConfig
    $project = Get-FrontierAdapterValue $cfg 'github' 'project'
    if ($null -eq $project -or [string]::IsNullOrWhiteSpace("$project")) {
        $project = Get-ConfigValue $cfg 'project'
    }
    if ($project -is [int]) { return $project }
    if ($project -and "$project" -match '^\d+$') { return [int]$project }
    return 0
}

function Test-GitHubProjectConfigured {
    return (Get-GitHubProjectNumber) -gt 0
}

function Resolve-GitHubProjectStatusName([string]$status) {
    $cfg = Get-FrontierConfig
    $customMap = Get-ConfigValue $cfg 'githubProjectStatusMap'
    if ($customMap) {
        if ($customMap -is [hashtable]) {
            if ($customMap.ContainsKey($status)) { return [string]$customMap[$status] }
        } else {
            $prop = $customMap.PSObject.Properties[$status]
            if ($prop) { return [string]$prop.Value }
        }
    }

    switch ($status) {
        'Backlog' { return 'Backlog' }
        'Ready' { return 'Ready' }
        'In Progress' { return 'In progress' }
        'In Review' { return 'In review' }
        'Validating' { return 'In review' }
        'Done' { return 'Done' }
        default { return $status }
    }
}
