# Frontier CLI module 'issue-sync': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-ProviderIssue([int]$num) {
    $provider = Get-FrontierProvider
    if ($provider -eq 'github') { return Get-GitHubIssue $num }
    if ($provider -eq 'ado') { return Get-AdoIssue $num }
    return Get-LocalIssue $num
}

function Get-ProviderIssues {
    $provider = Get-FrontierProvider
    if ($provider -eq 'github') {
        try {
            $json = Invoke-GitHubCli @('issue', 'list', '--state', 'all', '--json', 'number,title,labels,body,state,url', '--limit', '200') 'Failed to list GitHub issues.'
            if ($json) {
                $raw = ConvertFrom-GitHubCliJson $json 'GitHub issue list'
                $statusByIssue = if (Test-GitHubProjectConfigured) { Get-GitHubProjectIssueStatusMap } else { @{} }
                return @($raw | ForEach-Object {
                    $status = ''
                    $issueNumber = [int]$_.number
                    if ($statusByIssue.ContainsKey($issueNumber)) {
                        $status = [string]$statusByIssue[$issueNumber]
                    }
                    Convert-GitHubIssueToFrontierIssue $_ $status
                })
            }
        } catch { throw "GitHub issue fetch failed: $($_.Exception.Message)" }
        return @()
    }

    if ($provider -eq 'ado') {
        try {
            $orgUrl = Get-AdoOrganizationUrl
            $project = Get-AdoProjectName
            if ([string]::IsNullOrWhiteSpace($orgUrl) -or [string]::IsNullOrWhiteSpace($project)) {
                throw 'ADO provider requires organization and project in .frontier/config.json.'
            }
            $wiql = "Select [System.Id] From WorkItems Where [System.TeamProject] = '$project' Order By [System.ChangedDate] Desc"
            $refs = Invoke-AdoOperation -OperationName 'list' -McpBlock {
                $tool = Get-AdoMcpToolName 'query'
                $result = Invoke-AdoMcpTool -Tool $tool -Arguments @{ project = $project; wiql = $wiql }
                $payload = ConvertFrom-AdoMcpToolResult $result
                if ($null -eq $payload) { return @() }
                if ($payload.PSObject.Properties['workItems']) { return @($payload.workItems) }
                if ($payload.PSObject.Properties['value']) { return @($payload.value) }
                return @($payload)
            }

            $issues = @()
            foreach ($ref in (@($refs) | Where-Object { $null -ne $_ } | Select-Object -First 200)) {
                $workItemId = [int](Get-ConfigValue $ref 'id' (Get-ConfigValue (Get-ConfigValue $ref 'fields') 'System.Id' 0))
                if ($workItemId -le 0) { throw 'ADO query returned a work item without a valid ID.' }
                $issue = Get-AdoIssue $workItemId
                if ($issue) { $issues += $issue }
            }
            if ($issues.Count -gt 0) { return $issues }
        } catch { throw "ADO issue fetch failed: $($_.Exception.Message)" }
        return @()
    }

    return @(Get-LocalBacklogIssues)
}

function Update-ProviderIssue([int]$num, [string]$title, [string]$body, [string]$status, [string]$labelStr) {
    $provider = Get-FrontierProvider
    $issue = Get-ProviderIssue $num
    if (-not $issue) { throw "Issue #$num not found" }

    if ($provider -eq 'github') {
        $ghArgs = @('issue', 'edit', "$num")
        $hasEdit = $false

        if ($title) {
            $ghArgs += @('--title', $title)
            $hasEdit = $true
        }
        if ($body) {
            $ghArgs += @('--body', $body)
            $hasEdit = $true
        }
        if ($labelStr) {
            $newLabels = ConvertTo-IssueLabels $labelStr
            $existingLabels = @($issue.labels)
            foreach ($label in $newLabels | Where-Object { $_ -notin $existingLabels }) {
                $ghArgs += @('--add-label', $label)
                $hasEdit = $true
            }
            foreach ($label in $existingLabels | Where-Object { $_ -notin $newLabels }) {
                $ghArgs += @('--remove-label', $label)
                $hasEdit = $true
            }
        }

        if ($hasEdit) {
            $null = Invoke-GitHubCli $ghArgs "Failed to update GitHub issue #$num." -AllowEmptyOutput
        }
        if ($status) {
            if (-not (Set-GitHubProjectIssueStatus $num $status $false)) {
                if (Test-GitHubProjectConfigured) {
                    Write-CliOutput "$($C.y)GitHub project status was not updated for issue #${num}. Ensure the issue is added to the configured project and the project has a matching Status option.$($C.n)"
                } else {
                    Write-CliOutput "$($C.y)GitHub project status was not updated because no project number is configured. Set .frontier/config.json `project` to enable Project V2 status sync.$($C.n)"
                }
            }
        }

        return (Get-GitHubIssue $num)
    }

    if ($provider -eq 'ado') {
        $project = Get-AdoProjectName
        $hasEdit = $false

        $mcpFields = @{}
        if ($title) { $mcpFields['System.Title'] = $title; $hasEdit = $true }
        if ($body) { $mcpFields['System.Description'] = $body; $hasEdit = $true }
        if ($status) { $mcpFields['System.State'] = (Convert-FrontierStatusToAdoState $status); $hasEdit = $true }
        if ($labelStr) {
            $labels = ConvertTo-IssueLabels $labelStr
            $mcpFields['System.Tags'] = ($labels -join '; ')
            $hasEdit = $true
        }

        if ($hasEdit) {
            Invoke-AdoOperation -OperationName 'update' -McpBlock {
                $tool = Get-AdoMcpToolName 'update'
                $toolArguments = @{ project = $project; id = $num; fields = $mcpFields }
                $null = Invoke-AdoMcpTool -Tool $tool -Arguments $toolArguments
            }
        }

        return (Get-AdoIssue $num)
    }

    if ($title) { $issue.title = $title }
    if ($status) { $issue.status = $status }
    if ($body) { $issue.body = $body }
    if ($labelStr) { $issue.labels = @(ConvertTo-IssueLabels $labelStr) }
    $issue.updated = Get-Timestamp
    Save-LocalIssue $issue
    return $issue
}

function Close-ProviderIssue([int]$num) {
    $provider = Get-FrontierProvider

    if ($provider -eq 'github') {
        $ghArgs = @('issue', 'close', "$num", '--reason', 'completed')
        $null = Invoke-GitHubCli $ghArgs "Failed to close GitHub issue #$num." -AllowEmptyOutput
        if (Test-GitHubProjectConfigured) {
            if (-not (Set-GitHubProjectIssueStatus $num 'Done' $false)) {
                Write-CliOutput "$($C.y)GitHub issue #${num} was closed, but the configured project status could not be updated to Done.$($C.n)"
            }
        }
        return (Get-GitHubIssue $num)
    }

    if ($provider -eq 'ado') {
        $project = Get-AdoProjectName
        Invoke-AdoOperation -OperationName 'close' -McpBlock {
            $tool = Get-AdoMcpToolName 'update'
            $null = Invoke-AdoMcpTool -Tool $tool -Arguments @{
                project = $project
                id = $num
                fields = @{ 'System.State' = 'Closed' }
            }
        }
        return (Get-AdoIssue $num)
    }

    $issue = Get-LocalIssue $num
    if (-not $issue) { throw "Issue #$num not found" }
    $issue.state = 'closed'
    $issue.status = 'Done'
    $issue.updated = Get-Timestamp
    Save-LocalIssue $issue
    return $issue
}

function Add-ProviderIssueComment([int]$num, [string]$body) {
    $provider = Get-FrontierProvider

    if ($provider -eq 'github') {
        $ghArgs = @('issue', 'comment', "$num", '--body', $body)
        $null = Invoke-GitHubCli $ghArgs "Failed to add a comment to GitHub issue #$num." -AllowEmptyOutput
        return (Get-GitHubIssue $num)
    }

    if ($provider -eq 'ado') {
        $project = Get-AdoProjectName
        Invoke-AdoOperation -OperationName 'comment' -McpBlock {
            $tool = Get-AdoMcpToolName 'comment'
            $null = Invoke-AdoMcpTool -Tool $tool -Arguments @{
                project = $project
                workItemId = $num
                comment = $body
            }
        }
        return (Get-AdoIssue $num)
    }

    $issue = Get-LocalIssue $num
    if (-not $issue) { throw "Issue #$num not found" }
    $comment = [PSCustomObject]@{ body = $body; created = Get-Timestamp }
    $issue.comments = @($issue.comments) + @($comment)
    $issue.updated = Get-Timestamp
    Save-LocalIssue $issue
    return $issue
}

function Get-BacklogSyncStatus($issue) {
    if ($issue.state -eq 'closed') { return 'Done' }
    if (-not [string]::IsNullOrWhiteSpace([string]$issue.status)) { return [string]$issue.status }
    return 'Backlog'
}

function Get-GitHubBacklogSyncState($cfg, [string]$repo) {
    $rawState = Get-ConfigValue $cfg 'githubBacklogSync'
    $issueMap = @{}
    if ($rawState) {
        $rawMap = Get-ConfigValue $rawState 'issueMap'
        if ($rawMap -is [hashtable]) {
            foreach ($entry in $rawMap.GetEnumerator()) {
                $issueMap[[string]$entry.Key] = [int]$entry.Value
            }
        } elseif ($rawMap) {
            foreach ($property in $rawMap.PSObject.Properties) {
                $issueMap[[string]$property.Name] = [int]$property.Value
            }
        }
    }

    $stateRepo = [string](Get-ConfigValue $rawState 'repo' '')
    if ($stateRepo -and $repo -and $stateRepo -ne $repo) {
        $issueMap = @{}
        $rawState = $null
        $stateRepo = ''
    }

    return [PSCustomObject]@{
        repo = if ($stateRepo) { $stateRepo } else { $repo }
        completed = [bool](Get-ConfigValue $rawState 'completed' $false)
        issueMap = $issueMap
        migratedAt = [string](Get-ConfigValue $rawState 'migratedAt' '')
    }
}

function Save-GitHubBacklogSyncState($cfg, [string]$repo, [hashtable]$issueMap, [bool]$completed) {
    $syncState = [PSCustomObject]@{
        repo = $repo
        completed = $completed
        issueMap = $issueMap
        migratedAt = if ($completed) { Get-Timestamp } else { '' }
    }
    Set-ConfigValue $cfg 'githubBacklogSync' $syncState
}

function Sync-LocalIssueCommentsToGitHub($localIssue, $remoteIssue, [int]$remoteIssueNumber) {
    $remoteCommentBodies = @{}
    foreach ($remoteComment in @($remoteIssue.comments)) {
        $body = [string](Get-ConfigValue $remoteComment 'body' '')
        if (-not [string]::IsNullOrWhiteSpace($body)) {
            $remoteCommentBodies[$body] = $true
        }
    }

    $syncStatus = Get-BacklogSyncStatus $localIssue
    $migrationSummary = "[Frontier migration] Migrated from local issue #$($localIssue.number). Original status: $syncStatus. Original state: $($localIssue.state)."
    if (-not $remoteCommentBodies.ContainsKey($migrationSummary)) {
        $null = Invoke-GitHubCli @('issue', 'comment', "$remoteIssueNumber", '--body', $migrationSummary) "Failed to write migration summary for GitHub issue #$remoteIssueNumber." -AllowEmptyOutput
        $remoteCommentBodies[$migrationSummary] = $true
    }

    foreach ($comment in @($localIssue.comments)) {
        $commentBody = [string](Get-ConfigValue $comment 'body' '')
        if ([string]::IsNullOrWhiteSpace($commentBody)) { continue }
        $createdAt = [string](Get-ConfigValue $comment 'created' '')
        $prefix = if ($createdAt) {
            "[Migrated local comment from $createdAt]"
        } else {
            '[Migrated local comment]'
        }
        $formattedBody = "$prefix`n$commentBody"
        if ($remoteCommentBodies.ContainsKey($formattedBody)) { continue }
        $null = Invoke-GitHubCli @('issue', 'comment', "$remoteIssueNumber", '--body', $formattedBody) "Failed to migrate a comment for GitHub issue #$remoteIssueNumber." -AllowEmptyOutput
        $remoteCommentBodies[$formattedBody] = $true
    }
}

function Sync-LocalIssueToGitHub($localIssue, [int]$remoteIssueNumber) {
    $remoteIssue = Get-GitHubIssue $remoteIssueNumber
    if (-not $remoteIssue) { return $false }

    $editArgs = @('issue', 'edit', "$remoteIssueNumber")
    $hasEdit = $false
    if ($remoteIssue.title -ne $localIssue.title) {
        $editArgs += @('--title', $localIssue.title)
        $hasEdit = $true
    }

    $localBody = if ($localIssue.body) { [string]$localIssue.body } else { '' }
    $remoteBody = if ($remoteIssue.body) { [string]$remoteIssue.body } else { '' }
    if ($remoteBody -ne $localBody) {
        $editArgs += @('--body', $localBody)
        $hasEdit = $true
    }

    $localLabels = @($localIssue.labels | ForEach-Object { [string]$_ } | Where-Object { $_ })
    $remoteLabels = @($remoteIssue.labels | ForEach-Object { [string]$_ } | Where-Object { $_ })
    foreach ($label in ($localLabels | Where-Object { $_ -notin $remoteLabels })) {
        $editArgs += @('--add-label', $label)
        $hasEdit = $true
    }
    foreach ($label in ($remoteLabels | Where-Object { $_ -notin $localLabels })) {
        $editArgs += @('--remove-label', $label)
        $hasEdit = $true
    }

    if ($hasEdit) {
        $null = Invoke-GitHubCli $editArgs "Failed to update migrated GitHub issue #$remoteIssueNumber." -AllowEmptyOutput
        $remoteIssue = Get-GitHubIssue $remoteIssueNumber
        if (-not $remoteIssue) { return $false }
    }

    Sync-LocalIssueCommentsToGitHub $localIssue $remoteIssue $remoteIssueNumber

    $syncStatus = Get-BacklogSyncStatus $localIssue
    if ($localIssue.state -eq 'closed') {
        if ($remoteIssue.state -ne 'closed') {
            $null = Invoke-GitHubCli @('issue', 'close', "$remoteIssueNumber", '--reason', 'completed') "Failed to close migrated GitHub issue #$remoteIssueNumber." -AllowEmptyOutput
        }
        if (Test-GitHubProjectConfigured) {
            $null = Set-GitHubProjectIssueStatus $remoteIssueNumber 'Done' $true
        }
        return $true
    }

    if ($remoteIssue.state -eq 'closed') {
        $null = Invoke-GitHubCli @('issue', 'reopen', "$remoteIssueNumber") "Failed to reopen migrated GitHub issue #$remoteIssueNumber." -AllowEmptyOutput
    }
    if (Test-GitHubProjectConfigured) {
        $null = Set-GitHubProjectIssueStatus $remoteIssueNumber $syncStatus $true
    }
    return $true
}

function New-GitHubIssueFromLocalIssue($localIssue, [string]$localIssueNumber) {
    $createArgs = @('issue', 'create', '--title', $localIssue.title)
    $issueBody = if ([string]::IsNullOrWhiteSpace($localIssue.body)) { $localIssue.title } else { $localIssue.body }
    $createArgs += @('--body', $issueBody)
    foreach ($label in @($localIssue.labels)) {
        if ($label) { $createArgs += @('--label', [string]$label) }
    }

    $createResult = Invoke-GitHubCli $createArgs "Failed to migrate local issue #$localIssueNumber to GitHub."
    $createText = ($createResult | Out-String).Trim()
    if ($createText -notmatch '/issues/(\d+)') {
        throw "GitHub migration created local issue #$localIssueNumber but could not determine the remote issue number."
    }

    return [int]$Matches[1]
}

function Sync-LocalBacklogToGitHubIfNeeded([string]$Repo, [string]$Reason, [switch]$Force) {
    if ([string]::IsNullOrWhiteSpace($Repo) -or -not (Test-GitHubCliAuthenticated)) { return }

    $localIssues = @(Get-LocalBacklogIssues)
    Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
        $cfg = Get-FrontierConfig
        $syncState = Get-GitHubBacklogSyncState $cfg $Repo
        Set-ConfigValue $cfg 'repo' $Repo
        Set-FrontierAdapterValue $cfg 'github' 'repo' $Repo
        if (-not $syncState.completed) {
            Save-GitHubBacklogSyncState $cfg $Repo $syncState.issueMap $false
        }
        Write-JsonFile $Script:CONFIG_FILE $cfg
    }

    $cfg = Get-FrontierConfig
    $syncState = Get-GitHubBacklogSyncState $cfg $Repo
    if ($syncState.completed -and -not $Force) { return }

    if ($localIssues.Count -eq 0) {
        Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
            $lockedCfg = Get-FrontierConfig
            Save-GitHubBacklogSyncState $lockedCfg $Repo $syncState.issueMap $true
            Write-JsonFile $Script:CONFIG_FILE $lockedCfg
        }
        return
    }

    $migratedCount = 0
    $syncedCount = 0
    foreach ($issue in $localIssues) {
        $localIssueNumber = [string]$issue.number
        if ($syncState.issueMap.ContainsKey($localIssueNumber)) {
            $remoteIssueNumber = [int]$syncState.issueMap[$localIssueNumber]
            if (-not (Sync-LocalIssueToGitHub $issue $remoteIssueNumber)) {
                $remoteIssueNumber = New-GitHubIssueFromLocalIssue $issue $localIssueNumber
                $syncState.issueMap[$localIssueNumber] = $remoteIssueNumber
                $migratedCount++
            } else {
                $syncedCount++
                continue
            }
        } else {
            $remoteIssueNumber = New-GitHubIssueFromLocalIssue $issue $localIssueNumber
            $syncState.issueMap[$localIssueNumber] = $remoteIssueNumber
            $migratedCount++
        }

        $null = Sync-LocalIssueToGitHub $issue $remoteIssueNumber

        Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
            $lockedCfg = Get-FrontierConfig
            Save-GitHubBacklogSyncState $lockedCfg $Repo $syncState.issueMap $false
            Write-JsonFile $Script:CONFIG_FILE $lockedCfg
        }
    }

    Invoke-WithJsonLock $Script:CONFIG_FILE 'cli' {
        $lockedCfg = Get-FrontierConfig
        Save-GitHubBacklogSyncState $lockedCfg $Repo $syncState.issueMap $true
        Write-JsonFile $Script:CONFIG_FILE $lockedCfg
    }

    if (-not $Script:JsonOutput -and ($migratedCount -gt 0 -or $syncedCount -gt 0)) {
        Write-CliOutput "$($C.g)  Synced local backlog to GitHub for $Repo. Created: $migratedCount, refreshed: $syncedCount.$($C.n)"
    }
}
