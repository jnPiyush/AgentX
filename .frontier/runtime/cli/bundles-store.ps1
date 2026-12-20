# Frontier CLI module 'bundles-store': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# BUNDLE: Task bundle management
# ---------------------------------------------------------------------------

function Get-TaskBundleDirectory {
    return $Script:TASK_BUNDLES_DIR
}

function Get-TaskBundleFilePath([string]$bundleId) {
    return Join-Path (Get-TaskBundleDirectory) ("$bundleId.json")
}

function Format-TaskBundleState([string]$value, [string]$default = 'Ready') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'proposed' { return 'Proposed' }
        'ready' { return 'Ready' }
        'in progress' { return 'In Progress' }
        'in-progress' { return 'In Progress' }
        'in_review' { return 'In Review' }
        'in review' { return 'In Review' }
        'in-review' { return 'In Review' }
        'done' { return 'Done' }
        'archived' { return 'Archived' }
        default { throw "Unsupported task bundle state '$value'. Use Proposed, Ready, In Progress, In Review, Done, or Archived." }
    }
}

function Format-TaskBundlePriority([string]$value, [string]$default = 'p1') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    $normalized = $value.Trim().ToLowerInvariant()
    if ($normalized -notin @('p0', 'p1', 'p2', 'p3')) {
        throw "Unsupported task bundle priority '$value'. Use p0, p1, p2, or p3."
    }
    return $normalized
}

function Format-TaskBundlePromotionMode([string]$value, [string]$default = 'none') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'none' { return 'none' }
        'story' { return 'story_candidate' }
        'story_candidate' { return 'story_candidate' }
        'feature' { return 'feature_candidate' }
        'feature_candidate' { return 'feature_candidate' }
        'review-finding' { return 'review_finding_candidate' }
        'review_finding' { return 'review_finding_candidate' }
        'review_finding_candidate' { return 'review_finding_candidate' }
        'review-finding_candidate' { return 'review_finding_candidate' }
        default { throw "Unsupported task bundle promotion mode '$value'." }
    }
}

function Format-TaskBundleTargetType([string]$value, [string]$default = '') {
    if ([string]::IsNullOrWhiteSpace($value)) { return $default }
    switch ($value.Trim().ToLowerInvariant()) {
        'story' { return 'story' }
        'feature' { return 'feature' }
        'review-finding' { return 'review-finding' }
        'review_finding' { return 'review-finding' }
        'none' { return 'none' }
        default { throw "Unsupported task bundle promotion target '$value'." }
    }
}

function Format-TaskBundleTitleKey([string]$value) {
    if ([string]::IsNullOrWhiteSpace($value)) { return '' }
    return (($value.ToLowerInvariant() -replace '[^a-z0-9]+', '-') -replace '^-+', '' -replace '-+$', '')
}

function ConvertTo-StringArray([string]$raw) {
    if ([string]::IsNullOrWhiteSpace($raw)) { return @() }
    return @(($raw -split ',') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function ConvertTo-RelativeWorkspacePath([string]$pathValue) {
    if ([string]::IsNullOrWhiteSpace($pathValue)) { return '' }
    $candidate = $pathValue.Replace('/', [IO.Path]::DirectorySeparatorChar).Replace('\\', [IO.Path]::DirectorySeparatorChar)
    if ([IO.Path]::IsPathRooted($candidate)) {
        $resolved = [IO.Path]::GetFullPath($candidate)
    } else {
        $resolved = [IO.Path]::GetFullPath((Join-Path $Script:ROOT $candidate))
    }

    $rootWithSeparator = $Script:ROOT.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if ($resolved.StartsWith($rootWithSeparator, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $resolved.Substring($rootWithSeparator.Length).Replace([IO.Path]::DirectorySeparatorChar, '/')
    }

    return $resolved.Replace([IO.Path]::DirectorySeparatorChar, '/')
}

function Get-FrontierIssueByNumber([int]$number) {
    $provider = Get-FrontierProvider
    if ($provider -eq 'github') { return Get-GitHubIssue $number }
    if ($provider -eq 'ado') { return Get-AdoIssue $number }
    return Get-Issue $number
}

function Get-TaskBundleActiveThreadContext {
    $filePath = Join-Path $Script:FRONTIER_STATE_DIR 'state' 'harness-state.json'
    $state = Read-JsonFile $filePath
    if (-not $state) { return $null }
    $activeThreads = @($state.threads | Where-Object { $_.status -eq 'active' })
    if (@($activeThreads).Count -gt 1) {
        return [PSCustomObject]@{ ambiguous = $true; source = 'active-thread' }
    }
    if (@($activeThreads).Count -ne 1) { return $null }

    $thread = $activeThreads[0]
    return [PSCustomObject]@{
        issueNumber = if ($thread.PSObject.Properties['issueNumber'] -and $thread.issueNumber) { [int]$thread.issueNumber } else { $null }
        planReference = if ($thread.PSObject.Properties['planPath']) { [string]$thread.planPath } else { '' }
        threadId = if ($thread.PSObject.Properties['id']) { [string]$thread.id } else { '' }
        source = 'active-thread'
    }
}

function Get-TaskBundleActiveIssueContext {
    $activeIssues = @(
        Get-AllIssues | Where-Object {
            $state = if ($_.state) { [string]$_.state } else { 'open' }
            $status = if ($_.status) { [string]$_.status } else { '' }
            ($state -eq 'open') -and ($status.Trim().ToLowerInvariant() -eq 'in progress')
        }
    )
    if (@($activeIssues).Count -gt 1) {
        return [PSCustomObject]@{ ambiguous = $true; source = 'active-issue' }
    }
    if (@($activeIssues).Count -ne 1) { return $null }

    return [PSCustomObject]@{
        issueNumber = [int]$activeIssues[0].number
        issueTitle = [string]$activeIssues[0].title
        source = 'active-issue'
    }
}

function Get-TaskBundlePlanCandidates {
    $candidates = @()
    foreach ($relativeDir in @('docs/execution/plans', 'docs/plans')) {
        $directory = Join-Path $Script:ROOT $relativeDir.Replace('/', [IO.Path]::DirectorySeparatorChar)
        if (-not (Test-Path $directory)) { continue }
        $candidates += @(Get-ChildItem -Path $directory -Filter '*.md' -File -Recurse | ForEach-Object {
            ConvertTo-RelativeWorkspacePath $_.FullName
        })
    }
    return @($candidates | Sort-Object -Unique)
}

function Resolve-TaskBundleContext([int]$issueNumber = 0, [string]$planReference = '', [switch]$AllowAll) {
    $normalizedPlan = if ([string]::IsNullOrWhiteSpace($planReference)) { '' } else { ConvertTo-RelativeWorkspacePath $planReference }

    if ($issueNumber -gt 0 -or $normalizedPlan) {
        $issue = if ($issueNumber -gt 0) { Get-FrontierIssueByNumber $issueNumber } else { $null }
        if ($issueNumber -gt 0 -and -not $issue) {
            throw "Task bundle parent issue #$issueNumber was not found."
        }
        if ($normalizedPlan) {
            $absolutePlanPath = Join-Path $Script:ROOT $normalizedPlan.Replace('/', [IO.Path]::DirectorySeparatorChar)
            if (-not (Test-Path $absolutePlanPath)) {
                throw "Task bundle parent plan '$normalizedPlan' was not found."
            }
        }

        return [PSCustomObject]@{
            issueNumber = if ($issueNumber -gt 0) { $issueNumber } else { $null }
            issueTitle = if ($issue) { [string]$issue.title } else { '' }
            planReference = $normalizedPlan
            threadId = ''
            source = if ($issueNumber -gt 0 -and $normalizedPlan) { 'explicit-issue-and-plan' } elseif ($issueNumber -gt 0) { 'explicit-issue' } else { 'explicit-plan' }
        }
    }

    $threadContext = Get-TaskBundleActiveThreadContext
    if ($threadContext -and $threadContext.PSObject.Properties['ambiguous'] -and $threadContext.ambiguous) {
        throw 'Task bundle context is ambiguous. Use --issue <number>, --plan <path>, or --all for a repo-wide list.'
    }
    if ($threadContext -and ($threadContext.issueNumber -or $threadContext.planReference)) {
        $issueTitle = ''
        if ($threadContext.issueNumber) {
            $issue = Get-FrontierIssueByNumber ([int]$threadContext.issueNumber)
            if ($issue) { $issueTitle = [string]$issue.title }
        }
        return [PSCustomObject]@{
            issueNumber = $threadContext.issueNumber
            issueTitle = $issueTitle
            planReference = $threadContext.planReference
            threadId = $threadContext.threadId
            source = $threadContext.source
        }
    }

    $issueContext = Get-TaskBundleActiveIssueContext
    if ($issueContext -and $issueContext.PSObject.Properties['ambiguous'] -and $issueContext.ambiguous) {
        throw 'Task bundle context is ambiguous. Use --issue <number>, --plan <path>, or --all for a repo-wide list.'
    }
    if ($issueContext) {
        return [PSCustomObject]@{
            issueNumber = $issueContext.issueNumber
            issueTitle = $issueContext.issueTitle
            planReference = ''
            threadId = ''
            source = $issueContext.source
        }
    }

    $planCandidates = Get-TaskBundlePlanCandidates
    if (@($planCandidates).Count -eq 1) {
        return [PSCustomObject]@{
            issueNumber = $null
            issueTitle = ''
            planReference = $planCandidates[0]
            threadId = ''
            source = 'single-plan'
        }
    }

    if ($AllowAll) {
        return [PSCustomObject]@{
            issueNumber = $null
            issueTitle = ''
            planReference = ''
            threadId = ''
            source = 'all'
        }
    }

    throw 'Task bundle context is ambiguous. Use --issue <number>, --plan <path>, or --all for a repo-wide list.'
}

function New-TaskBundleId {
    $stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMdd-HHmmssfff')
    $suffix = [System.Guid]::NewGuid().ToString('N').Substring(0, 6)
    return "bundle-$stamp-$suffix"
}

function Get-TaskBundles {
    $directory = Get-TaskBundleDirectory
    if (-not (Test-Path $directory)) { return @() }

    $records = @()
    foreach ($file in Get-ChildItem -Path $directory -Filter '*.json' -File) {
        $record = Read-JsonFile $file.FullName
        if (-not $record) { continue }
        if (-not $record.PSObject.Properties['bundle_id']) { continue }
        $records += @($record)
    }

    return @($records | Sort-Object -Property @{ Expression = { $_.updated_at } ; Descending = $true })
}

function Get-TaskBundle([string]$bundleId) {
    if ([string]::IsNullOrWhiteSpace($bundleId)) { return $null }
    $filePath = Get-TaskBundleFilePath $bundleId
    return Read-JsonFile $filePath
}

function Save-TaskBundle($bundle) {
    if (-not $bundle) { throw 'Cannot save an empty task bundle.' }
    $filePath = Get-TaskBundleFilePath ([string]$bundle.bundle_id)
    Write-JsonFile $filePath $bundle
}

function Get-TaskBundleFilterMatch($bundle, $context, [string]$stateFilter = '', [string]$priorityFilter = '') {
    if ($context.issueNumber) {
        $bundleIssueNumber = if ($bundle.parent_context.PSObject.Properties['issue_number']) { [int]$bundle.parent_context.issue_number } else { 0 }
        if ($bundleIssueNumber -ne [int]$context.issueNumber) { return $false }
    }
    if ($context.planReference) {
        $bundlePlan = if ($bundle.parent_context.PSObject.Properties['plan_reference']) { [string]$bundle.parent_context.plan_reference } else { '' }
        if ($bundlePlan -ne [string]$context.planReference) { return $false }
    }
    if ($stateFilter) {
        if ((Format-TaskBundleState $bundle.state) -ne (Format-TaskBundleState $stateFilter)) { return $false }
    }
    if ($priorityFilter) {
        if ((Format-TaskBundlePriority $bundle.priority) -ne (Format-TaskBundlePriority $priorityFilter)) { return $false }
    }
    return $true
}

function Get-TaskBundleDefaultEvidence($context) {
    $evidence = @()
    if ($context.issueNumber) { $evidence += @("issue:#$($context.issueNumber)") }
    if ($context.planReference) { $evidence += @([string]$context.planReference) }
    return @($evidence | Sort-Object -Unique)
}

function Get-TaskBundlePromotionTargetFromMode([string]$promotionMode) {
    switch (Format-TaskBundlePromotionMode $promotionMode) {
        'story_candidate' { return 'story' }
        'feature_candidate' { return 'feature' }
        'review_finding_candidate' { return 'review-finding' }
        default { return 'none' }
    }
}

function Get-TaskBundleIssueDraft($bundle, [string]$targetType) {
    $labels = @("type:$targetType", "priority:$($bundle.priority)", 'source:task-bundle')
    $bodyLines = @(
        '## Source Bundle',
        "- Bundle ID: $($bundle.bundle_id)",
        "- Parent Issue: $(if ($bundle.parent_context.issue_number) { "#$($bundle.parent_context.issue_number)" } else { 'none' })",
        "- Parent Plan: $(if ($bundle.parent_context.plan_reference) { $bundle.parent_context.plan_reference } else { 'none' })",
        "- Promotion Mode: $($bundle.promotion_mode)",
        '',
        '## Summary',
        $(if ($bundle.summary) { [string]$bundle.summary } else { 'No bundle summary provided.' })
    )
    if (@($bundle.evidence_links).Count -gt 0) {
        $bodyLines += @('', '## Evidence Links')
        $bodyLines += @($bundle.evidence_links | ForEach-Object { "- $_" })
    }

    return [PSCustomObject]@{
        title = $bundle.title
        body = ($bodyLines -join "`n")
        labels = $labels
    }
}
