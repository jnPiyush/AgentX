# Frontier CLI module 'issues-commands': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-GitHubProjectView {
    $projectNumber = Get-GitHubProjectNumber
    $owner = Get-GitHubProjectOwner
    if ($projectNumber -le 0 -or [string]::IsNullOrWhiteSpace($owner)) { return $null }

    $json = & gh project view $projectNumber --owner $owner --format json 2>$null
    if (-not $json) { return $null }
    $result = $json | ConvertFrom-Json
    if ($result.PSObject.Properties['id']) { return $result }
    if ($result.PSObject.Properties['project']) { return $result.project }
    return $result
}

function Get-GitHubProjectStatusField {
    Assert-GitHubCliAvailable
    $projectNumber = Get-GitHubProjectNumber
    $owner = Get-GitHubProjectOwner
    if ($projectNumber -le 0 -or [string]::IsNullOrWhiteSpace($owner)) { return $null }

    $json = & gh project field-list $projectNumber --owner $owner --format json 2>$null
    if (-not $json) { return $null }
    $result = $json | ConvertFrom-Json
    $fields = if ($result.PSObject.Properties['fields']) { @($result.fields) } else { @($result) }
    return ($fields | Where-Object { $_.name -eq 'Status' } | Select-Object -First 1)
}

function Test-GitHubProjectIssueIdentity($content, [string]$repo, [int]$issueNumber) {
    if ($issueNumber -le 0 -or $repo -notmatch '\A[a-z0-9](?:[a-z0-9-]*[a-z0-9])?/[a-z0-9_.-]+\z' -or
        ($repo.Split('/')[-1] -in @('.', '..'))) { return $false }
    if (-not $content -or -not $content.PSObject.Properties['number'] -or
        -not $content.PSObject.Properties['url'] -or -not $content.PSObject.Properties['type']) { return $false }
    return $content.type -eq 'Issue' -and [string]$content.number -ceq [string]$issueNumber -and
        [string]$content.url -ieq "https://github.com/$repo/issues/$issueNumber"
}

function Get-GitHubProjectIssueItem([int]$issueNumber) {
    Assert-GitHubCliAvailable
    $projectNumber = Get-GitHubProjectNumber
    $owner = Get-GitHubProjectOwner
    $repo = Get-GitHubRepoSlug
    if ($projectNumber -le 0 -or [string]::IsNullOrWhiteSpace($owner)) { return $null }

    $json = & gh project item-list $projectNumber --owner $owner --limit 500 --format json 2>$null
    if (-not $json) { return $null }
    $result = $json | ConvertFrom-Json
    $items = if ($result.PSObject.Properties['items']) { @($result.items) } else { @($result) }

    return ($items | Where-Object {
        Test-GitHubProjectIssueIdentity $_.content $repo $issueNumber
    } | Select-Object -First 1)
}

function Get-GitHubProjectIssueStatusMap {
    $map = @{}
    $projectNumber = Get-GitHubProjectNumber
    $owner = Get-GitHubProjectOwner
    $repo = Get-GitHubRepoSlug
    if ($projectNumber -le 0 -or [string]::IsNullOrWhiteSpace($owner)) { return $map }

    $json = & gh project item-list $projectNumber --owner $owner --limit 500 --format json 2>$null
    if (-not $json) { return $map }
    $result = $json | ConvertFrom-Json
    $items = if ($result.PSObject.Properties['items']) { @($result.items) } else { @($result) }

    foreach ($item in $items) {
        $content = $item.content
        if (-not $content) { continue }
        if (-not $content.PSObject.Properties['number']) { continue }
        $issueNumber = 0
        if (-not [int]::TryParse([string]$content.number, [ref]$issueNumber)) { continue }
        if (-not (Test-GitHubProjectIssueIdentity $content $repo $issueNumber)) { continue }
        $map[$issueNumber] = if ($item.PSObject.Properties['status']) { [string]$item.status } else { '' }
    }

    return $map
}

function Initialize-GitHubIssueInProject([int]$issueNumber) {
    $existing = Get-GitHubProjectIssueItem $issueNumber
    if ($existing) { return $existing }

    $projectNumber = Get-GitHubProjectNumber
    $owner = Get-GitHubProjectOwner
    $repo = Get-GitHubRepoSlug
    if ($projectNumber -le 0 -or [string]::IsNullOrWhiteSpace($owner) -or [string]::IsNullOrWhiteSpace($repo)) { return $null }

    $issueUrl = "https://github.com/$repo/issues/$issueNumber"
    try {
        $projectArgs = @('project', 'item-add', "$projectNumber", '--owner', $owner, '--url', $issueUrl)
        $null = Invoke-GitHubCli $projectArgs "Failed to add GitHub issue #$issueNumber to project $projectNumber." -AllowEmptyOutput
    } catch {
        return $null
    }
    return Get-GitHubProjectIssueItem $issueNumber
}

function Set-GitHubProjectIssueStatus([int]$issueNumber, [string]$status, [bool]$addIfMissing = $false) {
    $projectInfo = Get-GitHubProjectView
    if (-not $projectInfo) { return $false }

    $statusField = Get-GitHubProjectStatusField
    if (-not $statusField) { return $false }

    $targetStatusName = Resolve-GitHubProjectStatusName $status
    $targetOption = ($statusField.options | Where-Object { $_.name -ieq $targetStatusName } | Select-Object -First 1)
    if (-not $targetOption) { return $false }

    $item = if ($addIfMissing) { Initialize-GitHubIssueInProject $issueNumber } else { Get-GitHubProjectIssueItem $issueNumber }
    if (-not $item) { return $false }

    try {
        $projectArgs = @('project', 'item-edit', '--id', $item.id, '--project-id', $projectInfo.id, '--field-id', $statusField.id, '--single-select-option-id', $targetOption.id)
        $null = Invoke-GitHubCli $projectArgs "Failed to set GitHub project status for issue #$issueNumber." -AllowEmptyOutput
        return $true
    } catch {
        return $false
    }
}

function Get-AdoIssue([int]$num) {
    $orgUrl = Get-AdoOrganizationUrl
    $project = Get-AdoProjectName
    if ([string]::IsNullOrWhiteSpace($orgUrl) -or [string]::IsNullOrWhiteSpace($project)) {
        throw 'ADO provider requires organization and project in .frontier/config.json.'
    }
    return Invoke-AdoOperation -OperationName 'get' -McpBlock {
        $tool = Get-AdoMcpToolName 'get'
        $result = Invoke-AdoMcpTool -Tool $tool -Arguments @{ project = $project; id = $num }
        $payload = ConvertFrom-AdoMcpToolResult $result
        if ($payload) { return Convert-AdoWorkItemToFrontierIssue $payload }
        return $null
    }
}

function Assert-GitHubCliAvailable {
    if (-not (Test-CommandAvailable 'gh')) {
        throw 'GitHub CLI is required for GitHub provider support. Install gh and run gh auth login.'
    }
}

function ConvertTo-IssueLabels([string]$labelStr) {
    if (-not $labelStr) { return @() }
    return @(($labelStr -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Get-IssueTypeFromLabels([string[]]$labels) {
    foreach ($label in @($labels)) {
        if ($label -match '^type:(.+)$') { return $Matches[1].Trim().ToLowerInvariant() }
    }
    return 'story'
}

function Convert-FrontierTypeToAdoWorkItemType([string[]]$labels) {
    switch (Get-IssueTypeFromLabels $labels) {
        'epic' { return 'Epic' }
        'feature' { return 'Feature' }
        'bug' { return 'Bug' }
        'story' { return 'User Story' }
        default { return 'Task' }
    }
}

function Convert-FrontierStatusToAdoState([string]$status) {
    $cfg = Get-FrontierConfig
    $customMap = Get-ConfigValue $cfg 'adoStateMap'
    if ($customMap) {
        if ($customMap -is [hashtable]) {
            if ($customMap.ContainsKey($status)) { return [string]$customMap[$status] }
        } else {
            $prop = $customMap.PSObject.Properties[$status]
            if ($prop) { return [string]$prop.Value }
        }
    }

    switch ($status) {
        'Backlog' { return 'New' }
        'Ready' { return 'New' }
        'In Progress' { return 'Active' }
        'In Review' { return 'Resolved' }
        'Validating' { return 'Resolved' }
        'Done' { return 'Closed' }
        default { return $status }
    }
}

function Save-Issue($issue) {
    Save-LocalIssue $issue
}

function Invoke-IssueCreate {
    $title = Get-DecodedFlag @('-t', '--title') @('--title-base64')
    $body = Get-DecodedFlag @('-b', '--body') @('--body-base64')
    $labelStr = Get-Flag @('-l', '--labels')
    $issueType = Get-Flag @('--type')
    if (-not $title) { Write-CliOutput 'Error: --title is required'; exit 1 }

    $labels = ConvertTo-IssueLabels $labelStr
    try {
        $issue = New-FrontierIssue $title $body $labels $issueType
        Write-CliOutput "$($C.g)Created issue #$($issue.number): $($issue.title)$($C.n)"
        if ($Script:JsonOutput) { $issue | ConvertTo-Json -Depth 5 }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-IssueUpdate {
    $num = [int](Get-Flag @('-n', '--number') '0')
    if (-not $num) { Write-CliOutput 'Error: --number required'; exit 1 }

    $title = Get-DecodedFlag @('-t', '--title') @('--title-base64')
    $body = Get-DecodedFlag @('-b', '--body') @('--body-base64')
    $status = Get-Flag @('-s', '--status')
    $labelStr = Get-Flag @('-l', '--labels')

    try {
        $updatedIssue = Update-ProviderIssue $num $title $body $status $labelStr
        Write-CliOutput "$($C.g)Updated issue #${num}$($C.n)"
        if ($Script:JsonOutput) { $updatedIssue | ConvertTo-Json -Depth 5 }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-IssueClose {
    $num = [int](Get-Flag @('-n', '--number') '')
    if (-not $num -and $Script:SubArgs.Count -gt 0) { $num = [int]$Script:SubArgs[0] }
    if (-not $num) { Write-CliOutput 'Error: issue number required'; exit 1 }

    try {
        $issue = Close-ProviderIssue $num
        Write-CliOutput "$($C.g)Closed issue #${num}$($C.n)"
        if ($Script:JsonOutput -and $issue) { $issue | ConvertTo-Json -Depth 5 }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-IssueGet {
    $num = [int](Get-Flag @('-n', '--number') '')
    if (-not $num -and $Script:SubArgs.Count -gt 0) { $num = [int]$Script:SubArgs[0] }
    if (-not $num) { Write-CliOutput 'Error: issue number required'; exit 1 }
    $issue = Get-ProviderIssue $num
    if (-not $issue) { Write-CliOutput "Error: Issue #$num not found"; exit 1 }
    $issue | ConvertTo-Json -Depth 5
}

function Invoke-IssueComment {
    $num = [int](Get-Flag @('-n', '--number') '0')
    $body = Get-DecodedFlag @('-c', '--comment', '-b', '--body') @('--comment-base64', '--body-base64')
    if (-not $num -or -not $body) { Write-CliOutput 'Error: --number and --comment required'; exit 1 }

    try {
        $issue = Add-ProviderIssueComment $num $body
        Write-CliOutput "$($C.g)Added comment to issue #${num}$($C.n)"
        if ($Script:JsonOutput -and $issue) { $issue | ConvertTo-Json -Depth 5 }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-IssueList {
    $issues = @(Get-AllIssues | Sort-Object -Property number -Descending)

    if ($Script:JsonOutput) { ConvertTo-Json -InputObject @($issues) -Depth 5; return }
    if ($issues.Count -eq 0) { Write-CliOutput "$($C.y)No issues found.$($C.n)"; return }

    Write-CliOutput "`n$($C.c)Issues [$((Get-FrontierProviderInfo).name)]:$($C.n)"
    Write-CliOutput "$($C.c)===========================================================$($C.n)"
    foreach ($i in $issues) {
        $icon = if ($i.state -eq 'open') { '( )' } else { '(*)' }
        $labels = if ($i.labels -and $i.labels.Count -gt 0) { " [$($i.labels -join ', ')]" } else { '' }
        Write-CliOutput "$icon #$($i.number) $($i.status) - $($i.title)$labels"
    }
    Write-CliOutput "$($C.c)===========================================================$($C.n)"
}
