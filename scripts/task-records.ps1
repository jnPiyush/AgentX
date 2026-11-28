#!/usr/bin/env pwsh
#Requires -Version 7.0
<#
.SYNOPSIS
  Durable Frontier task records with revision-bound milestone acceptance.

.DESCRIPTION
  Actions: create, show, list, link-session, link, stage, accept, reconcile and where (read-only
  advisory: continue or new-task). Records live in <state>/state/tasks/<id>.json under the resolved
  state root. Every mutation needs -ExpectedRevision (compare-and-swap; create uses 0); there is no
  implicit current task; invalid records are reported, never rewritten. Flags per action are listed
  in $actionFlags. Exit codes: 0 success (including no-ops), 1 rejection, 2 usage.
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Action = '',
    [string]$Id = '', [string]$Title = '', [string]$Request = '', [string]$Plan = '', [string]$Stages = '',
    [string]$Session = '', [string]$Reason = '', [string]$Issue = '', [string]$LoopId = '', [string]$Name = '',
    [string]$Status = '', [string]$State = '', [string]$Note = '', [string]$Why = '', [string]$ExpectedRevision = '',
    [string]$WorkspaceRoot = '', [switch]$Json, [Parameter(ValueFromRemainingArguments = $true)][object[]]$Unexpected
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..' '.frontier' 'runtime' 'workspace-state.ps1')
. (Join-Path $PSScriptRoot 'task-records-store.ps1')

$Action = $Action.ToLowerInvariant()
$bound = $PSBoundParameters
$synopsis = 'usage: task-records.ps1 <create|show|list|link-session|link|stage|accept|reconcile|where> [action flags] [-WorkspaceRoot <dir>] [-Json]'
# Required flags | optional flags; any other action flag is a usage error for that action.
$actionFlags = [ordered]@{
    'create' = 'Title,Request,ExpectedRevision|Id,Plan,Stages,Session,Issue,LoopId'; 'show' = 'Id|'; 'list' = '|'
    'link-session' = 'Id,Session,ExpectedRevision|Reason'; 'link' = 'Id,ExpectedRevision|Issue,LoopId'
    'stage' = 'Id,Name,Status,ExpectedRevision|Why'; 'accept' = 'Id,Name,State,ExpectedRevision|Note'
    'reconcile' = 'Id,ExpectedRevision|Plan,Why'; 'where' = 'Request|'
}
$flagNames = @('Id', 'Title', 'Request', 'Plan', 'Stages', 'Session', 'Reason', 'Issue', 'LoopId', 'Name', 'Status', 'State', 'Note', 'Why', 'ExpectedRevision')
$sessionRule = "use 1-128 letters, digits, '.', '_' or '-' starting with a letter or digit"
$stageRule = 'use 2-40 lowercase letters, digits or hyphens starting with a letter'
$loopRule = "use 1-64 letters, digits, '.', '_', ':', '+' or '-' starting with a letter or digit, or none"

function New-UsageError([string]$Detail) { return New-TaskError 'usage' "usage: $Detail" }
function Assert-TaskUsage {
    if ($bound.ContainsKey('Unexpected')) { throw (New-UsageError "unexpected argument '$(@($Unexpected)[0])'") }
    if (-not $actionFlags.Contains($Action)) { throw (New-UsageError ($Action ? "unknown action '$Action'" : 'missing action')) }
    $required = @($actionFlags[$Action].Split('|')[0].Split(',', [StringSplitOptions]::RemoveEmptyEntries))
    $allowed = @($actionFlags[$Action].Replace('|', ',').Split(',', [StringSplitOptions]::RemoveEmptyEntries))
    foreach ($flag in $flagNames) {
        if ($bound.ContainsKey($flag) -and $flag -notin $allowed) { throw (New-UsageError "-$flag does not apply to $Action") }
        if (-not $bound.ContainsKey($flag) -and $flag -in $required) { throw (New-UsageError "$Action requires -$flag") }
    }
    $revisionOk = -not $bound.ContainsKey('ExpectedRevision') -or ($ExpectedRevision -match '^[0-9]{1,10}\z' -and [long]$ExpectedRevision -le [int]::MaxValue)
    if (-not $revisionOk) { throw (New-UsageError '-ExpectedRevision must be a whole number from 0 to 2147483647') }
    if ($bound.ContainsKey('Issue') -and $Issue -ne 'none' -and $Issue -notmatch '^[0-9]+\z') { throw (New-UsageError '-Issue must be a number or none') }
    if ($Action -eq 'link' -and -not ($bound.ContainsKey('Issue') -or $bound.ContainsKey('LoopId'))) { throw (New-UsageError 'link requires -Issue or -LoopId') }
    if ($Action -eq 'stage' -and $Status -ceq 'skipped' -and [string]::IsNullOrWhiteSpace($Why)) { throw (New-UsageError '-Status skipped requires -Why') }
}

function Resolve-TaskRoot {
    $envRoot = $env:FRONTIER_WORKSPACE_ROOT
    $candidate = $WorkspaceRoot ? $WorkspaceRoot : (($envRoot -and (Test-Path -LiteralPath $envRoot -PathType Container)) ? $envRoot : (Join-Path $PSScriptRoot '..'))
    if (-not (Test-Path -LiteralPath $candidate -PathType Container)) { throw (New-TaskError 'invalid-argument' "invalid workspace root '$candidate': use an existing directory") }
    return [IO.Path]::TrimEndingDirectorySeparator((Resolve-Path -LiteralPath $candidate).ProviderPath)
}
function Get-TaskText([string]$Field, [string]$Value, [int]$Min, [int]$Max, [switch]$SingleLine) {
    $text = $Value.Replace("`r`n", "`n")
    if (Test-TaskText $text $Min $Max -SingleLine:$SingleLine) { return $text }
    $rule = $SingleLine ? 'without control characters' : 'without control characters other than tab and newline'
    throw (New-TaskError 'invalid-argument' "invalid ${Field}: use $Min-$Max characters $rule")
}
function Get-TaskMatch([string]$Field, [string]$Value, [string]$Pattern, [string]$Rule) {
    if ($Value -cmatch $Pattern) { return $Value }
    throw (New-TaskError 'invalid-argument' "invalid $Field '$Value': $Rule")
}

# Values of the given -Issue and -LoopId flags; 'none' clears a link.
function Get-TaskLinks {
    $values = @{}
    if ($bound.ContainsKey('Issue')) {
        if ($Issue -ne 'none' -and ($Issue.Length -gt 10 -or [long]$Issue -lt 1 -or [long]$Issue -gt [int]::MaxValue)) {
            throw (New-TaskError 'invalid-argument' "invalid issue '$Issue': use a number from 1 to 2147483647 or none")
        }
        $values['issue'] = ($Issue -eq 'none') ? $null : [long]$Issue
    }
    if ($bound.ContainsKey('LoopId')) { $values['loopId'] = ($LoopId -eq 'none') ? $null : (Get-TaskMatch 'loopId' $LoopId $script:TaskLoopPattern $loopRule) }
    return $values
}
function New-TaskResult([string]$RecordPath, $Rec, [bool]$Changed, $Extra) {
    $result = [ordered]@{ ok = $true; action = $Action; changed = $Changed; path = $RecordPath; task = $Rec }
    if ($Extra) { foreach ($key in $Extra.Keys) { $result[$key] = $Extra[$key] } }
    return $result
}

# Lock, load (fail closed), compare-and-swap, apply $Change, then write only when it changed something.
# A missing record counts as revision 0, so create's CAS is -ExpectedRevision 0.
function Invoke-TaskMutation([string]$TaskId, [scriptblock]$Change) {
    $expected = [long]$ExpectedRevision
    return Invoke-TaskStoreLocked $root {
        param($storeDir)
        $recordPath = Get-TaskRecordPath $storeDir $TaskId
        $rec = $null
        if (Test-Path -LiteralPath $recordPath -PathType Leaf) {
            $loaded = Read-TaskRecord $recordPath
            if (-not $loaded.ok) { throw (New-TaskInvalidError $recordPath $loaded.error) }
            if ($Action -eq 'create') { throw (New-TaskError 'task-exists' "task '$TaskId' already exists") }
            $rec = $loaded.record
        } elseif ($Action -ne 'create') { throw (New-TaskError 'unknown-task' "unknown task '$TaskId'") }
        $currentRevision = ($null -eq $rec) ? 0 : $rec['revision']
        if ($currentRevision -ne $expected) { throw (New-TaskError 'stale-revision' "stale revision for task '$TaskId': expected $expected, current $currentRevision; re-read the task and retry") }
        $outcome = & $Change $rec $storeDir
        if ($null -ne $outcome['record']) { $rec = $outcome['record'] }
        elseif ($outcome['changed']) { $rec['revision'] = [long]$rec['revision'] + 1; $rec['updatedAt'] = Get-TaskTimestamp }
        if ($outcome['changed']) { Write-TaskRecord $recordPath $rec }
        return New-TaskResult $recordPath $rec $outcome['changed'] $outcome['extra']
    }
}

function Invoke-TaskCreate {
    $titleText = Get-TaskText 'title' $Title 1 120 -SingleLine
    $requestText = Get-TaskText 'request' $Request 1 4000
    $slug = ([regex]::Replace($titleText.ToLowerInvariant(), '[^a-z0-9]+', '-')).Trim('-')
    $slug = ($slug.Length -gt 40) ? $slug.Substring(0, 40).TrimEnd('-') : $slug
    $stamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmm', [Globalization.CultureInfo]::InvariantCulture)
    $taskId = $bound.ContainsKey('Id') ? (Assert-TaskId $Id) : "$stamp-$($slug ? $slug : 'task')"
    $planTarget = $bound.ContainsKey('Plan') ? (Resolve-PlanPath $root $Plan) : $null
    $stageNames = @($Stages.Split(',', [StringSplitOptions]'RemoveEmptyEntries, TrimEntries') | ForEach-Object { Get-TaskMatch 'stage' $_ $script:TaskStagePattern $stageRule })
    if (@($stageNames | Sort-Object -Unique).Count -ne $stageNames.Count) { throw (New-TaskError 'invalid-argument' 'invalid stages: names must be unique') }
    $sessionId = $bound.ContainsKey('Session') ? (Get-TaskMatch 'session' $Session $script:TaskSessionPattern $sessionRule) : ''
    $linkValues = Get-TaskLinks
    return Invoke-TaskMutation $taskId {
        param($rec, $storeDir)
        $existing = @(Get-ChildItem -LiteralPath $storeDir -Filter '*.json' -File -Force).Count
        if ($existing -ge $script:TaskRecordLimit) { throw (New-TaskError 'limit-reached' "task record limit reached ($($script:TaskRecordLimit))") }
        if ($stageNames.Count -gt 20) { throw (New-TaskError 'limit-reached' 'stage limit reached (20)') }
        return @{ changed = $true; record = (New-TaskRecord $taskId $titleText $requestText $planTarget $stageNames $sessionId $linkValues) }
    }
}

function Invoke-TaskShow {
    $recordPath = Get-TaskRecordPath (Get-TaskStoreDir $root) (Assert-TaskId $Id)
    if (-not (Test-Path -LiteralPath $recordPath -PathType Leaf)) { throw (New-TaskError 'unknown-task' "unknown task '$Id'") }
    $loaded = Read-TaskRecord $recordPath
    if (-not $loaded.ok) { throw (New-TaskInvalidError $recordPath $loaded.error) }
    return New-TaskResult $recordPath $loaded.record $false @{ planStatus = (Get-TaskPlanStatus $root $loaded.record) }
}

function Invoke-TaskList {
    $summary = Get-TaskStoreSummary $root
    $items = [System.Collections.Generic.List[object]]::new()
    foreach ($rec in $summary.records) {
        $counts = [ordered]@{ planned = 0; active = 0; done = 0; skipped = 0 }
        foreach ($stageItem in $rec['stages']) { $counts[$stageItem['status']] += 1 }
        $planInfo = ($null -eq $rec['plan']) ? $null : [ordered]@{ path = $rec['plan']['path']; revision = $rec['plan']['revision'] }
        $items.Add([ordered]@{ id = $rec['id']; title = $rec['title']; revision = $rec['revision']; updatedAt = $rec['updatedAt']
                open = (Test-TaskOpen $rec); plan = $planInfo; links = $rec['links']; stageCounts = $counts })
    }
    $sorted = @($items | Sort-Object -Property @{ Expression = { $_['updatedAt'] }; Descending = $true }, @{ Expression = { $_['id'] } })
    return [ordered]@{ ok = $true; action = 'list'; count = $sorted.Count; tasks = $sorted; invalid = $summary.invalid }
}

function Invoke-TaskLinkSession {
    $sessionId = Get-TaskMatch 'session' $Session $script:TaskSessionPattern $sessionRule
    $linkReason = $bound.ContainsKey('Reason') ? (Get-TaskMatch 'reason' $Reason '^(reopened|edited|linked)\z' 'use reopened, edited or linked') : 'linked'
    return Invoke-TaskMutation (Assert-TaskId $Id) {
        param($rec)
        if ($null -ne (Find-TaskItem $rec['sessions'] 'id' $sessionId)) { return @{ changed = $false } }
        Add-TaskCapped $rec 'sessions' ([ordered]@{ id = $sessionId; linkedAt = (Get-TaskTimestamp); reason = $linkReason }) 50
        return @{ changed = $true }
    }
}

function Invoke-TaskLink {
    $linkValues = Get-TaskLinks
    return Invoke-TaskMutation (Assert-TaskId $Id) {
        param($rec)
        $changed = $false
        foreach ($key in @($linkValues.Keys)) {
            # Issue numbers and loop ids are never empty, so '' stands only for an unset link.
            if ([string]$rec['links'][$key] -cne [string]$linkValues[$key]) { $rec['links'][$key] = $linkValues[$key]; $changed = $true }
        }
        return @{ changed = $changed }
    }
}

function Invoke-TaskStage {
    $stageName = Get-TaskMatch 'stage' $Name $script:TaskStagePattern $stageRule
    $newStatus = Get-TaskMatch 'status' $Status '^(planned|active|done|skipped)\z' 'use planned, active, done or skipped'
    $whyText = $bound.ContainsKey('Why') ? (Get-TaskText 'why' $Why 0 600) : ''
    return Invoke-TaskMutation (Assert-TaskId $Id) {
        param($rec)
        $stageItem = Find-TaskItem $rec['stages'] 'name' $stageName
        $changed = $false
        if ($null -eq $stageItem) {
            if ($rec['stages'].Count -ge 20) { throw (New-TaskError 'limit-reached' 'stage limit reached (20)') }
            $stageItem = [ordered]@{ name = $stageName; status = $newStatus; acceptance = $null }; $rec['stages'].Add($stageItem); $changed = $true
        } elseif ($stageItem['status'] -cne $newStatus) { $stageItem['status'] = $newStatus; $changed = $true }
        if (($newStatus -in @('planned', 'active')) -and $null -ne $stageItem['acceptance']) { $stageItem['acceptance'] = $null; $changed = $true }
        if ($whyText) { Add-TaskDecision $rec "stage '$stageName' -> $newStatus" $whyText; $changed = $true }
        return @{ changed = $changed }
    }
}

function Invoke-TaskAccept {
    $taskId = Assert-TaskId $Id
    $stageName = Get-TaskMatch 'stage' $Name $script:TaskStagePattern $stageRule
    $newState = Get-TaskMatch 'state' $State '^(accepted|changes)\z' 'use accepted or changes'
    $noteText = $bound.ContainsKey('Note') ? (Get-TaskText 'note' $Note 0 300) : ''
    return Invoke-TaskMutation $taskId {
        param($rec)
        $stageItem = Find-TaskItem $rec['stages'] 'name' $stageName
        if ($null -eq $stageItem) { throw (New-TaskError 'unknown-stage' "unknown stage '$stageName' for task '$taskId'") }
        $planInfo = $rec['plan']
        if ($null -eq $planInfo) { throw (New-TaskError 'plan-unbound' "no plan bound to task '$taskId'; run reconcile -Plan <path>") }
        $digest = Get-PlanDigest (Resolve-PlanPath $root $planInfo['path'])
        if ($digest -cne $planInfo['sha256']) { throw (New-TaskError 'plan-changed' 'plan changed since it was approved; run reconcile') }
        $prior = $stageItem['acceptance']
        $same = $null -ne $prior -and $prior['state'] -ceq $newState -and $prior['note'] -ceq $noteText -and $prior['planRevision'] -eq $planInfo['revision']
        if ($same) { return @{ changed = $false } }
        $stageItem['acceptance'] = [ordered]@{ state = $newState; note = $noteText; planRevision = $planInfo['revision']; at = (Get-TaskTimestamp) }
        return @{ changed = $true }
    }
}

function Invoke-TaskReconcile {
    $taskId = Assert-TaskId $Id
    $newTarget = $bound.ContainsKey('Plan') ? (Resolve-PlanPath $root $Plan) : $null
    $whyText = $bound.ContainsKey('Why') ? (Get-TaskText 'why' $Why 0 600) : ''
    return Invoke-TaskMutation $taskId {
        param($rec)
        $planInfo = $rec['plan']
        if ($null -eq $newTarget -and $null -eq $planInfo) { throw (New-TaskError 'plan-unbound' "no plan bound to task '$taskId'; run reconcile -Plan <path>") }
        $target = if ($null -ne $newTarget) { $newTarget } else { Resolve-PlanPath $root $planInfo['path'] }
        $digest = Get-PlanDigest $target
        if ($null -eq $planInfo) {
            $rec['plan'] = [ordered]@{ path = $target.rel; sha256 = $digest; revision = 1 }
            Add-TaskDecision $rec "plan bound at revision 1 ($($target.rel))" ($whyText ? $whyText : 'plan bound')
            return @{ changed = $true; extra = @{ cleared = @() } }
        }
        if ($planInfo['path'] -ceq $target.rel -and $planInfo['sha256'] -ceq $digest) { return @{ changed = $false; extra = @{ cleared = @() } } }
        $nextRevision = [long]$planInfo['revision'] + 1
        $cleared = @($rec['stages'] | Where-Object { $null -ne $_['acceptance'] -and $_['acceptance']['planRevision'] -ne $nextRevision } |
            ForEach-Object { $_['acceptance'] = $null; $_['name'] })
        $rec['plan'] = [ordered]@{ path = $target.rel; sha256 = $digest; revision = $nextRevision }
        $clearedText = ($cleared.Count -gt 0) ? ($cleared -join ', ') : 'none'
        Add-TaskDecision $rec "plan revision $($planInfo['revision']) -> $nextRevision ($($target.rel)); cleared: $clearedText" ($whyText ? $whyText : 'plan file digest changed')
        return @{ changed = $true; extra = @{ cleared = $cleared } }
    }
}

# Advisory only: ranks valid tasks by subject-word overlap; never creates, links or switches tasks.
function Invoke-TaskWhere {
    $summary = Get-TaskStoreSummary $root
    $wanted = Get-SubjectWords $Request
    $ranked = [System.Collections.Generic.List[object]]::new()
    foreach ($rec in $summary.records) {
        $offered = Get-SubjectWords "$($rec['title']) $($rec['request'])"
        $common = @($wanted | Where-Object { $offered.Contains($_) } | Sort-Object)
        $base = [Math]::Min($wanted.Count, $offered.Count)
        $ranked.Add([pscustomobject]@{ id = $rec['id']; overlap = ($base -gt 0 ? [double]$common.Count / $base : 0.0); shared = $common
                hits = $common.Count; open = (Test-TaskOpen $rec); updatedAt = $rec['updatedAt'] })
    }
    $best = $ranked | Sort-Object -Property @{ Expression = 'overlap'; Descending = $true }, @{ Expression = 'hits'; Descending = $true },
        @{ Expression = 'open'; Descending = $true }, @{ Expression = 'updatedAt'; Descending = $true }, 'id' | Select-Object -First 1
    $isContinue = $null -ne $best -and $best.overlap -ge 0.5 -and $best.hits -ge 2
    $explain = if ($wanted.Count -eq 0) { 'the request has no subject words' } elseif ($null -eq $best) { 'no valid task records to compare' }
    elseif ($isContinue) { "shares $($best.hits) of $($wanted.Count) subject words with $($best.open ? 'open task' : 'task') '$($best.id)'" }
    else { "closest task '$($best.id)' shares $($best.hits) of $($wanted.Count) subject words; continue needs overlap >= 0.5 and >= 2 shared" }
    if ($summary.invalid.Count -gt 0) { $explain += "; excluded $($summary.invalid.Count) invalid record(s)" }
    return [ordered]@{ ok = $true; action = 'where'; advisory = $true; verdict = ($isContinue ? 'continue' : 'new-task'); task = ($isContinue ? $best.id : $null)
        overlap = (($null -eq $best) ? 0 : [Math]::Round($best.overlap, 2)); shared = @(($null -eq $best) ? @() : $best.shared)
        considered = $summary.valid; invalid = $summary.invalid.Count; why = $explain }
}

function Write-TaskOutput($Result) {
    if ($Json) { [Console]::Out.WriteLine((ConvertTo-Json -InputObject $Result -Depth 10 -Compress -EscapeHandling EscapeNonAscii)); return }
    $lines = switch ($Result['action']) {
        'list' {
            foreach ($item in $Result['tasks']) { '{0}  r{1}  {2}  {3}  {4}' -f $item['id'], $item['revision'], $item['updatedAt'], ($item['open'] ? 'open' : 'closed'), $item['title'] }
            if ($Result['count'] -eq 0) { 'No task records.' }
            foreach ($bad in $Result['invalid']) { [Console]::Error.WriteLine("[FAIL] invalid task record '$($bad['file'])': $($bad['error'])") }
        }
        'where' { "$($Result['verdict']) (advisory): $($Result['why'])" }
        default {
            $rec = $Result['task']; $planInfo = $rec['plan']
            "[PASS] $($Result['action']) task '$($rec['id'])' revision $($rec['revision'])$(($Result['changed'] -or $Result['action'] -eq 'show') ? '' : ' (no change)')"
            "  plan: $(($null -eq $planInfo) ? 'none' : "$($planInfo['path']) revision $($planInfo['revision'])")$($Result.Contains('planStatus') ? " ($($Result['planStatus']))" : '')"
            "  stages: $((@($rec['stages'] | ForEach-Object { "$($_['name'])=$($_['status'])$(($null -ne $_['acceptance']) ? '+' + $_['acceptance']['state'] : '')" }) -join ', '))"
            if ($Result.Contains('cleared')) { "  cleared: $(@($Result['cleared']) -join ', ')" }
            "  path: $($Result['path'])"
        }
    }
    foreach ($line in @($lines)) { [Console]::Out.WriteLine($line) }
}

function Write-TaskFailure([string]$Code, [string]$Message) {
    $payload = [ordered]@{ ok = $false; action = $Action; error = [ordered]@{ code = $Code; message = $Message } }
    if ($Json) { [Console]::Out.WriteLine((ConvertTo-Json -InputObject $payload -Depth 4 -Compress -EscapeHandling EscapeNonAscii)) }
    else { [Console]::Error.WriteLine("[FAIL] $Message") }
    if ($Code -eq 'usage') { [Console]::Error.WriteLine($synopsis) }
}

$exitCode = 0; $lease = $null
try {
    Assert-TaskUsage
    $root = Resolve-TaskRoot
    $lease = Enter-FrontierStateLease $root
    $outcome = switch ($Action) {
        'create' { Invoke-TaskCreate } 'show' { Invoke-TaskShow } 'list' { Invoke-TaskList } 'link-session' { Invoke-TaskLinkSession }
        'link' { Invoke-TaskLink } 'stage' { Invoke-TaskStage } 'accept' { Invoke-TaskAccept } 'reconcile' { Invoke-TaskReconcile }
        'where' { Invoke-TaskWhere }
    }
    Write-TaskOutput $outcome
    if ($Action -eq 'list' -and @($outcome['invalid']).Count -gt 0) { $exitCode = 1 }
} catch {
    $failure = $_.Exception
    while ($null -ne $failure -and -not ($failure -is [InvalidOperationException] -and $failure.Data.Contains('code'))) { $failure = $failure.InnerException }
    $inner = $_.Exception; while ($null -ne $inner.InnerException) { $inner = $inner.InnerException }
    $code = ($null -ne $failure) ? [string]$failure.Data['code'] : 'internal'
    $exitCode = ($code -eq 'usage') ? 2 : 1
    Write-TaskFailure $code (($null -ne $failure) ? $failure.Message : "unexpected error: $($inner.Message)")
} finally { if ($null -ne $lease) { $lease.Dispose() } }
exit $exitCode
