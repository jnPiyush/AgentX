# Frontier CLI module 'bundles-commands': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-TaskBundleDuplicateIssueMatch($bundle, [string]$targetType) {
    $targetLabel = "type:$targetType"
    $titleKey = Format-TaskBundleTitleKey $bundle.title
    $parentIssue = if ($bundle.parent_context.issue_number) { [int]$bundle.parent_context.issue_number } else { 0 }
    $parentPlan = if ($bundle.parent_context.plan_reference) { [string]$bundle.parent_context.plan_reference } else { '' }

    foreach ($issue in @(Get-AllIssues)) {
        $issueState = if ($null -ne $issue.state -and $issue.state) { $issue.state } else { 'open' }
        if ($issueState -ne 'open') { continue }
        if ($targetLabel -notin @($issue.labels)) { continue }
        $issueBody = if ($issue.body) { [string]$issue.body } else { '' }
        $issueTitleKey = Format-TaskBundleTitleKey ([string]$issue.title)
        if ($issueTitleKey -ne $titleKey) { continue }

        $issueParentMatch = [regex]::Match($issueBody, 'Parent Issue:\s+#(?<issue>\d+)')
        $issuePlanMatch = [regex]::Match($issueBody, 'Parent Plan:\s+(?<plan>[^\r\n]+)')
        $issueParent = if ($issueParentMatch.Success) { [int]$issueParentMatch.Groups['issue'].Value } else { 0 }
        $issuePlan = if ($issuePlanMatch.Success) { $issuePlanMatch.Groups['plan'].Value.Trim() } else { '' }

        if ($parentIssue -gt 0 -and $issueParent -ne $parentIssue) { continue }
        if ($parentPlan -and $issuePlan -ne $parentPlan) { continue }
        return $issue
    }

    return $null
}

function Get-TaskBundleFindingDirectory {
    return Join-Path $Script:ROOT 'docs' 'artifacts' 'reviews' 'findings'
}

function Get-TaskBundleFindingPath([string]$bundleId) {
    return Join-Path (Get-TaskBundleFindingDirectory) ("FINDING-$bundleId.md")
}

function New-TaskBundleFinding($bundle) {
    $directory = Get-TaskBundleFindingDirectory
    if (-not (Test-Path $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }

    $findingPath = Get-TaskBundleFindingPath ([string]$bundle.bundle_id)
    if (-not (Test-Path $findingPath)) {
        $content = @(
            '---',
            "id: FINDING-$($bundle.bundle_id)",
            "title: $($bundle.title)",
            "source_review: task-bundle:$($bundle.bundle_id)",
            "source_issue: $(if ($bundle.parent_context.issue_number) { $bundle.parent_context.issue_number } else { '' })",
            'severity: medium',
            'status: Backlog',
            "priority: $($bundle.priority)",
            "owner: $($bundle.owner)",
            'promotion: required',
            'suggested_type: story',
            'labels: type:story,source:task-bundle',
            "evidence: $((@($bundle.evidence_links) -join ','))",
            'backlog_issue: ',
            "created: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd'))",
            "updated: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd'))",
            '---',
            '',
            "# Review Finding: $($bundle.title)",
            '',
            '## Summary',
            '',
            $(if ($bundle.summary) { [string]$bundle.summary } else { 'Task bundle promoted into a durable review finding.' }),
            '',
            '## Impact',
            '',
            '- Follow-up should remain visible in durable review findings.',
            '',
            '## Recommended Action',
            '',
            '- Promote this finding into the normal backlog if it becomes durable implementation work.',
            ''
        ) -join "`n"
        Set-Content -Path $findingPath -Value $content -Encoding utf8
    }

    return ConvertTo-RelativeWorkspacePath $findingPath
}

function Get-TaskBundlePromotionResult($bundle, [string]$targetType, [string]$targetReference, [string]$duplicateCheckResult) {
    return [PSCustomObject]@{
        bundle = $bundle
        targetType = $targetType
        targetReference = $targetReference
        duplicateCheckResult = $duplicateCheckResult
    }
}

function Invoke-BundleCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'list' }
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })
    switch ($action) {
        'create' { Invoke-BundleCreate }
        'list' { Invoke-BundleList }
        'get' { Invoke-BundleGet }
        'resolve' { Invoke-BundleResolve }
        'promote' { Invoke-BundlePromote }
        default { Write-CliOutput "Unknown bundle action: $action"; exit 1 }
    }
}

function Invoke-BundleCreate {
    $title = Get-DecodedFlag @('-t', '--title') @('--title-base64')
    $summary = Get-DecodedFlag @('-s', '--summary') @('--summary-base64')
    $owner = Get-Flag @('-o', '--owner') 'engineer'
    $priority = Format-TaskBundlePriority (Get-Flag @('-p', '--priority') 'p1')
    $promotionMode = Format-TaskBundlePromotionMode (Get-Flag @('--promotion-mode') 'none')
    $explicitIssueNumber = [int](Get-Flag @('-i', '--issue') '0')
    $explicitPlan = Get-Flag @('--plan')
    $tags = ConvertTo-StringArray (Get-Flag @('--tags'))
    $evidenceLinks = ConvertTo-StringArray (Get-Flag @('-e', '--evidence'))

    if ([string]::IsNullOrWhiteSpace($title)) { Write-CliOutput 'Error: --title is required'; exit 1 }

    try {
        $context = Resolve-TaskBundleContext -issueNumber $explicitIssueNumber -planReference $explicitPlan
        $bundle = [PSCustomObject]@{
            bundle_id = New-TaskBundleId
            title = $title
            summary = $summary
            parent_context = [PSCustomObject]@{
                issue_number = $context.issueNumber
                issue_title = $context.issueTitle
                plan_reference = $context.planReference
                thread_id = $context.threadId
                source = $context.source
            }
            priority = $priority
            state = 'Ready'
            owner = $owner
            evidence_links = @((@($evidenceLinks) + @(Get-TaskBundleDefaultEvidence $context)) | Sort-Object -Unique)
            promotion_mode = $promotionMode
            created_at = Get-Timestamp
            updated_at = Get-Timestamp
            tags = @($tags)
        }
        Save-TaskBundle $bundle
        if ($Script:JsonOutput) {
            $bundle | ConvertTo-Json -Depth 8
        } else {
            Write-CliOutput "$($C.g)Created task bundle $($bundle.bundle_id): $($bundle.title)$($C.n)"
        }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-BundleList {
    $explicitIssueNumber = [int](Get-Flag @('-i', '--issue') '0')
    $explicitPlan = Get-Flag @('--plan')
    $stateFilter = Get-Flag @('--state')
    $priorityFilter = Get-Flag @('--priority')
    $showAll = Test-Flag @('--all')

    try {
        $context = Resolve-TaskBundleContext -issueNumber $explicitIssueNumber -planReference $explicitPlan -AllowAll:$showAll
        $bundles = @(Get-TaskBundles | Where-Object { Get-TaskBundleFilterMatch $_ $context $stateFilter $priorityFilter })
        if ($Script:JsonOutput) {
            $bundles | ConvertTo-Json -Depth 8
            return
        }
        if ($bundles.Count -eq 0) {
            Write-CliOutput "$($C.y)No task bundles found.$($C.n)"
            return
        }
        foreach ($bundle in $bundles) {
            Write-CliOutput "$($bundle.bundle_id) [$($bundle.state)] $($bundle.priority) - $($bundle.title)"
        }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-BundleGet {
    $bundleId = Get-Flag @('--id', '-n')
    if ([string]::IsNullOrWhiteSpace($bundleId)) { Write-CliOutput 'Error: --id is required'; exit 1 }
    $bundle = Get-TaskBundle $bundleId
    if (-not $bundle) { Write-CliOutput "Error: Task bundle '$bundleId' was not found."; exit 1 }
    $bundle | ConvertTo-Json -Depth 8
}

function Invoke-BundleResolve {
    $bundleId = Get-Flag @('--id', '-n')
    $stateValue = Get-Flag @('--state')
    $archiveReason = Get-DecodedFlag @('--archive-reason') @('--archive-reason-base64')
    if ([string]::IsNullOrWhiteSpace($bundleId)) { Write-CliOutput 'Error: --id is required'; exit 1 }

    $bundle = Get-TaskBundle $bundleId
    if (-not $bundle) { Write-CliOutput "Error: Task bundle '$bundleId' was not found."; exit 1 }

    try {
        $targetState = if ($stateValue) { Format-TaskBundleState $stateValue } elseif ($archiveReason) { 'Archived' } else { 'Done' }
        if ($targetState -eq 'Archived' -and [string]::IsNullOrWhiteSpace($archiveReason)) {
            throw 'Archived task bundles require --archive-reason.'
        }
        $bundle.state = $targetState
        if ($archiveReason) {
            $bundle | Add-Member -NotePropertyName 'archive_reason' -NotePropertyValue $archiveReason -Force
        }
        $bundle.updated_at = Get-Timestamp
        Save-TaskBundle $bundle
        if ($Script:JsonOutput) {
            $bundle | ConvertTo-Json -Depth 8
        } else {
            Write-CliOutput "$($C.g)Resolved task bundle $bundleId as $targetState.$($C.n)"
        }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}

function Invoke-BundlePromote {
    $bundleId = Get-Flag @('--id', '-n')
    $targetType = Format-TaskBundleTargetType (Get-Flag @('--target') (Get-TaskBundlePromotionTargetFromMode (Get-Flag @('--promotion-mode'))))
    if ([string]::IsNullOrWhiteSpace($bundleId)) { Write-CliOutput 'Error: --id is required'; exit 1 }

    $bundle = Get-TaskBundle $bundleId
    if (-not $bundle) { Write-CliOutput "Error: Task bundle '$bundleId' was not found."; exit 1 }
    if ([string]::IsNullOrWhiteSpace($targetType)) {
        $targetType = Get-TaskBundlePromotionTargetFromMode ([string]$bundle.promotion_mode)
    }
    if ($targetType -eq 'none') {
        Write-CliOutput "Error: Task bundle '$bundleId' has no durable promotion target. Set --target or use a candidate promotion mode."
        exit 1
    }

    if ($bundle.PSObject.Properties['promotion_history'] -and $bundle.promotion_history -and $bundle.promotion_history.target_reference) {
        $result = Get-TaskBundlePromotionResult $bundle ([string]$bundle.promotion_history.target_type) ([string]$bundle.promotion_history.target_reference) 'already-promoted'
        if ($Script:JsonOutput) { $result | ConvertTo-Json -Depth 8 } else { Write-CliOutput "$($C.y)Task bundle $bundleId already promoted to $($bundle.promotion_history.target_reference).$($C.n)" }
        return
    }

    try {
        $targetReference = ''
        $duplicateCheckResult = 'created-new'

        switch ($targetType) {
            'story' {
                $existing = Get-TaskBundleDuplicateIssueMatch $bundle 'story'
                if ($existing) {
                    $targetReference = "#$($existing.number)"
                    $duplicateCheckResult = 'linked-existing'
                } else {
                    $draft = Get-TaskBundleIssueDraft $bundle 'story'
                    $issue = New-FrontierIssue $draft.title $draft.body $draft.labels
                    $targetReference = "#$($issue.number)"
                }
            }
            'feature' {
                $existing = Get-TaskBundleDuplicateIssueMatch $bundle 'feature'
                if ($existing) {
                    $targetReference = "#$($existing.number)"
                    $duplicateCheckResult = 'linked-existing'
                } else {
                    $draft = Get-TaskBundleIssueDraft $bundle 'feature'
                    $issue = New-FrontierIssue $draft.title $draft.body $draft.labels
                    $targetReference = "#$($issue.number)"
                }
            }
            'review-finding' {
                $targetReference = New-TaskBundleFinding $bundle
            }
            default {
                throw "Unsupported promotion target '$targetType'."
            }
        }

        $bundle | Add-Member -NotePropertyName 'promotion_history' -NotePropertyValue ([PSCustomObject]@{
            promotion_decision = $targetType
            target_type = $targetType
            target_reference = $targetReference
            duplicate_check_result = $duplicateCheckResult
            searchable_status = 'archived'
            promoted_at = Get-Timestamp
        }) -Force
        $bundle.state = 'Archived'
        $bundle | Add-Member -NotePropertyName 'archive_reason' -NotePropertyValue "Promoted to $targetReference" -Force
        $bundle.updated_at = Get-Timestamp
        Save-TaskBundle $bundle

        $result = Get-TaskBundlePromotionResult $bundle $targetType $targetReference $duplicateCheckResult
        if ($Script:JsonOutput) {
            $result | ConvertTo-Json -Depth 8
        } else {
            Write-CliOutput "$($C.g)Promoted task bundle $bundleId -> $targetReference.$($C.n)"
        }
    } catch {
        Write-CliOutput "Error: $($_.Exception.Message)"
        exit 1
    }
}
