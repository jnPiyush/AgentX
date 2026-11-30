#Requires -Version 7.4
# Task record store used by scripts/task-records.ps1: caps, validators, strict JSON
# reads, atomic writes, the store lock, plan digests and subject words.
# Dot-source after .frontier/runtime/workspace-state.ps1. Records are schema version 1.

$script:TaskIdPattern = '^[a-z0-9][a-z0-9-]{2,63}\z'
$script:TaskDevicePattern = '^(con|prn|aux|nul|com[0-9]|lpt[0-9])\z'
$script:TaskTsPattern = '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\.[0-9]{3}Z\z'
$script:TaskSessionPattern = '^[A-Za-z0-9][A-Za-z0-9._-]{0,127}\z'
$script:TaskLoopPattern = '^[A-Za-z0-9][A-Za-z0-9._:+-]{0,63}\z'
$script:TaskStagePattern = '^[a-z][a-z0-9-]{1,39}\z'
$script:TaskRecordLimit = 500
$script:TaskMaxRecordBytes = 131072
$script:TaskMaxPlanBytes = 1048576
$script:TaskStopWords = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
        'the', 'and', 'for', 'with', 'that', 'this', 'from', 'into', 'your', 'our', 'can', 'you', 'please', 'how', 'what',
        'when', 'where', 'build', 'create', 'make', 'add', 'use', 'using', 'task', 'tasks', 'need', 'want', 'should',
        'would', 'about', 'also', 'then', 'them', 'they', 'will', 'just', 'like', 'some', 'more', 'all', 'any', 'are',
        'was', 'has', 'have', 'does', 'not', 'but', 'its', 'is', 'on', 'in', 'of', 'to', 'or', 'be', 'as', 'at', 'by',
        'we', 'it', 'an', 'new', 'fix', 'update', 'change'), [StringComparer]::Ordinal)

# Callers map Data['code'] to the CLI error code; a dot-sourced class could not be used as a type literal.
function New-TaskError([string]$Code, [string]$Message) {
    $exception = [InvalidOperationException]::new(($Message -replace '\p{Cc}', '?'))
    $exception.Data['code'] = $Code
    return $exception
}
function New-TaskInvalidError([string]$RecordPath, [string]$Detail) {
    return New-TaskError 'record-invalid' "task record '$RecordPath' is unreadable or invalid: $Detail; it was left unchanged"
}
function Get-TaskTimestamp { return [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", [Globalization.CultureInfo]::InvariantCulture) }

function Assert-TaskId([string]$Id) {
    if ($Id -cnotmatch $script:TaskIdPattern) { throw (New-TaskError 'invalid-argument' "invalid id '$Id': use 3-64 lowercase letters, digits or hyphens") }
    if ($Id -match $script:TaskDevicePattern) { throw (New-TaskError 'invalid-argument' "invalid id '$Id': reserved device name") }
    return $Id
}

# State paths come only from the resolver and must not traverse links.
function Get-TaskStoreDir([string]$Root) { $dir = Join-FrontierStatePath $Root @('state', 'tasks'); Assert-FrontierStatePath $dir; return $dir }
function Get-TaskRecordPath([string]$Dir, [string]$Id) { $path = Join-Path $Dir "$Id.json"; Assert-FrontierStatePath $path; return $path }

function Test-TaskInt($Value, [long]$Min, [long]$Max = [int]::MaxValue) {
    return ($Value -is [int] -or $Value -is [long]) -and $Value -ge $Min -and $Value -le $Max
}
function Test-TaskMatch($Value, [string]$Pattern) { return $Value -is [string] -and $Value -cmatch $Pattern }
function Test-TaskTimestamp($Value) {
    $parsed = [DateTime]::MinValue
    return (Test-TaskMatch $Value $script:TaskTsPattern) -and [DateTime]::TryParseExact($Value, "yyyy-MM-dd'T'HH:mm:ss.fff'Z'",
        [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$parsed)
}
# Single-line text rejects every control character; multi-line text keeps tab and LF only.
function Test-TaskText($Value, [int]$Min, [int]$Max, [switch]$SingleLine) {
    if ($Value -isnot [string] -or $Value.Length -lt $Min -or $Value.Length -gt $Max) { return $false }
    return $Value -notmatch ($SingleLine ? '\p{Cc}' : '[\x00-\x08\x0B-\x1F]')
}
function Test-TaskShape($Value, [string[]]$Keys) {
    if ($Value -isnot [System.Collections.IDictionary] -or $Value.Count -ne $Keys.Count) { return $false }
    foreach ($key in $Value.Keys) { if ($key -cnotin $Keys) { return $false } }
    return $true
}
function Test-TaskPlanPath($Value) {
    if (-not (Test-TaskMatch $Value '^[A-Za-z0-9._][A-Za-z0-9._/-]*\.md\z') -or $Value.Length -gt 200) { return $false }
    foreach ($segment in $Value.Split('/')) {
        if ($segment -in @('', '.', '..') -or $segment.Split('.')[0] -match $script:TaskDevicePattern) { return $false }
    }
    return $true
}

function Test-TaskItems($List, [int]$Max, [string[]]$Keys, [string]$UniqueKey, [scriptblock]$Rule) {
    if ($List -isnot [System.Collections.IList] -or $List.Count -gt $Max) { return $false }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($item in $List) {
        if (-not (Test-TaskShape $item $Keys) -or -not (& $Rule $item)) { return $false }
        if ($UniqueKey -and -not $seen.Add([string]$item[$UniqueKey])) { return $false }
    }
    return $true
}

# Mirrors the schema 1 JSON Schema plus the extra rules; returns problem strings (none when valid).
function Test-TaskRecord($Record, [string]$Stem = '') {
    $fields = @('schemaVersion', 'id', 'title', 'request', 'plan', 'sessions', 'links', 'stages', 'decisions', 'dropped',
        'revision', 'createdAt', 'updatedAt')
    if (-not (Test-TaskShape $Record $fields)) { return 'the record must be an object with exactly the schema 1 fields' }
    $planInfo = $Record['plan']; $linkInfo = $Record['links']; $dropInfo = $Record['dropped']
    $checks = [ordered]@{
        'schemaVersion must be 1' = Test-TaskInt $Record['schemaVersion'] 1 1
        'id is not a valid task id' = (Test-TaskMatch $Record['id'] $script:TaskIdPattern) -and $Record['id'] -notmatch $script:TaskDevicePattern
        'id does not match the file name' = -not $Stem -or $Record['id'] -ceq $Stem
        'title must be 1-120 characters without control characters' = Test-TaskText $Record['title'] 1 120 -SingleLine
        'request must be 1-4000 characters without control characters other than tab and LF' = Test-TaskText $Record['request'] 1 4000
        'plan is invalid' = ($null -eq $planInfo -or ((Test-TaskShape $planInfo @('path', 'sha256', 'revision')) -and
                (Test-TaskPlanPath $planInfo['path']) -and (Test-TaskMatch $planInfo['sha256'] '^[0-9a-f]{64}\z') -and
                (Test-TaskInt $planInfo['revision'] 1)))
        'sessions are invalid' = Test-TaskItems $Record['sessions'] 50 @('id', 'linkedAt', 'reason') 'id' {
            param($s) (Test-TaskMatch $s['id'] $script:TaskSessionPattern) -and (Test-TaskTimestamp $s['linkedAt']) -and
            (Test-TaskMatch $s['reason'] '^(created|reopened|edited|linked)\z') }
        'links are invalid' = ((Test-TaskShape $linkInfo @('issue', 'loopId')) -and
            ($null -eq $linkInfo['issue'] -or (Test-TaskInt $linkInfo['issue'] 1)) -and
            ($null -eq $linkInfo['loopId'] -or (Test-TaskMatch $linkInfo['loopId'] $script:TaskLoopPattern)))
        'stages are invalid' = Test-TaskItems $Record['stages'] 20 @('name', 'status', 'acceptance') 'name' {
            param($s) (Test-TaskMatch $s['name'] $script:TaskStagePattern) -and
            (Test-TaskMatch $s['status'] '^(planned|active|done|skipped)\z') -and ($null -eq $s['acceptance'] -or (
                (Test-TaskShape $s['acceptance'] @('state', 'note', 'planRevision', 'at')) -and
                (Test-TaskMatch $s['acceptance']['state'] '^(accepted|changes)\z') -and (Test-TaskText $s['acceptance']['note'] 0 300) -and
                (Test-TaskInt $s['acceptance']['planRevision'] 1) -and (Test-TaskTimestamp $s['acceptance']['at']))) }
        'decisions are invalid' = Test-TaskItems $Record['decisions'] 40 @('at', 'kind', 'text', 'why') '' {
            param($d) (Test-TaskTimestamp $d['at']) -and (Test-TaskMatch $d['kind'] '^(decision|issue|pitfall)\z') -and
            (Test-TaskText $d['text'] 1 300) -and (Test-TaskText $d['why'] 0 600) }
        'dropped counters are invalid' = ((Test-TaskShape $dropInfo @('sessions', 'decisions')) -and
            (Test-TaskInt $dropInfo['sessions'] 0) -and (Test-TaskInt $dropInfo['decisions'] 0))
        'revision must be an integer of at least 1' = Test-TaskInt $Record['revision'] 1
        'createdAt and updatedAt must be UTC yyyy-MM-ddTHH:mm:ss.fffZ timestamps' = ((Test-TaskTimestamp $Record['createdAt']) -and
            (Test-TaskTimestamp $Record['updatedAt']))
    }
    return @($checks.Keys | Where-Object { -not $checks[$_] })
}

# ConvertFrom-Json would turn ISO-like strings into DateTime, so records map JsonDocument nodes directly.
function ConvertFrom-TaskJsonElement([System.Text.Json.JsonElement]$Element) {
    switch ($Element.ValueKind) {
        'Object' {
            $map = [System.Collections.Specialized.OrderedDictionary]::new([StringComparer]::Ordinal)
            foreach ($property in $Element.EnumerateObject()) {
                if ($map.Contains($property.Name)) { throw "duplicate key '$($property.Name)'" }
                $map[$property.Name] = ConvertFrom-TaskJsonElement $property.Value
            }
            return $map
        }
        'Array' {
            $list = [System.Collections.Generic.List[object]]::new()
            foreach ($entry in $Element.EnumerateArray()) { $list.Add((ConvertFrom-TaskJsonElement $entry)) }
            return , $list
        }
        'String' { return $Element.GetString() }
        'Number' { $number = 0L; if ($Element.TryGetInt64([ref]$number)) { return $number }; return $Element.GetDouble() }
        'True' { return $true } 'False' { return $false }
    }
    return $null
}

function Read-TaskRecord([string]$Path) {
    try {
        $item = Get-Item -LiteralPath $Path -Force
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0 -or $item.LinkType -eq 'HardLink') { throw 'the record file is a link' }
        $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]'ReadWrite, Delete')
        try {
            if ($stream.Length -gt $script:TaskMaxRecordBytes) { throw "the file exceeds $($script:TaskMaxRecordBytes) bytes" }
            $buffer = [IO.MemoryStream]::new(); $stream.CopyTo($buffer)
        } finally { $stream.Dispose() }
        if ($buffer.Length -gt $script:TaskMaxRecordBytes) { throw "the file exceeds $($script:TaskMaxRecordBytes) bytes" }
        $text = [Text.UTF8Encoding]::new($false, $true).GetString($buffer.ToArray())
        $document = [System.Text.Json.JsonDocument]::Parse($text, [System.Text.Json.JsonDocumentOptions]@{ MaxDepth = 16 })
        try { $record = ConvertFrom-TaskJsonElement $document.RootElement } finally { $document.Dispose() }
        $problems = @(Test-TaskRecord $record ([IO.Path]::GetFileNameWithoutExtension($Path)))
        if ($problems.Count -gt 0) { throw $problems[0] }
        return @{ ok = $true; record = $record; error = '' }
    } catch {
        $cause = $_.Exception; while ($null -ne $cause.InnerException) { $cause = $cause.InnerException }
        return @{ ok = $false; record = $null; error = $cause.Message }
    }
}

function Write-TaskRecord([string]$Path, $Record) {
    $problems = @(Test-TaskRecord $Record ([IO.Path]::GetFileNameWithoutExtension($Path)))
    if ($problems.Count -gt 0) { throw "refusing to write an invalid task record: $($problems[0])" }
    $text = (ConvertTo-Json -InputObject $Record -Depth 8 -EscapeHandling EscapeNonAscii).Replace("`r`n", "`n") + "`n"
    $bytes = [Text.UTF8Encoding]::new($false).GetBytes($text)
    if ($bytes.Length -gt $script:TaskMaxRecordBytes) { throw (New-TaskError 'record-too-large' "task record would exceed $($script:TaskMaxRecordBytes) bytes; shorten text fields") }
    $tmp = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        [IO.File]::WriteAllBytes($tmp, $bytes)
        for ($attempt = 1; ; $attempt++) {
            try { [IO.File]::Move($tmp, $Path, $true); break }
            catch [IO.IOException], [UnauthorizedAccessException] { if ($attempt -ge 10) { throw }; Start-Sleep -Milliseconds 50 }
        }
    } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
}

# Serializes writers across processes; the OS releases the handle if a holder dies.
function Invoke-TaskStoreLocked([string]$StoreRoot, [scriptblock]$Body) {
    $storeDir = Get-TaskStoreDir $StoreRoot
    $null = [IO.Directory]::CreateDirectory($storeDir)
    $lockPath = Join-Path $storeDir '.lock'
    Assert-FrontierStatePath $lockPath
    $deadline = [DateTime]::UtcNow.AddSeconds(5)
    $lockHandle = $null
    while ($null -eq $lockHandle) {
        try { $lockHandle = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None) }
        catch [IO.IOException] { if ([DateTime]::UtcNow -ge $deadline) { throw (New-TaskError 'store-busy' 'task store is busy; retry') }; Start-Sleep -Milliseconds 50 }
    }
    try {
        $cutoff = [DateTime]::UtcNow.AddHours(-1)
        Get-ChildItem -LiteralPath $storeDir -Filter '*.json.*.tmp' -File -Force | Where-Object { $_.LastWriteTimeUtc -lt $cutoff } | Remove-Item -Force
        return & $Body $storeDir
    } finally { $lockHandle.Dispose() }
}

# Builds a schema 1 record with keys in schema order.
function New-TaskRecord([string]$Id, [string]$Title, [string]$Request, $PlanTarget, [string[]]$StageNames, [string]$SessionId, $Links) {
    $now = Get-TaskTimestamp
    $record = [ordered]@{
        schemaVersion = 1; id = $Id; title = $Title; request = $Request; plan = $null
        sessions = [System.Collections.Generic.List[object]]::new(); links = [ordered]@{ issue = $Links['issue']; loopId = $Links['loopId'] }
        stages = [System.Collections.Generic.List[object]]::new(); decisions = [System.Collections.Generic.List[object]]::new()
        dropped = [ordered]@{ sessions = 0; decisions = 0 }; revision = 1; createdAt = $now; updatedAt = $now
    }
    if ($null -ne $PlanTarget) { $record['plan'] = [ordered]@{ path = $PlanTarget.rel; sha256 = (Get-PlanDigest $PlanTarget); revision = 1 } }
    foreach ($stageName in $StageNames) { $record['stages'].Add([ordered]@{ name = $stageName; status = 'planned'; acceptance = $null }) }
    if ($SessionId) { $record['sessions'].Add([ordered]@{ id = $SessionId; linkedAt = $now; reason = 'created' }) }
    return $record
}

function Resolve-PlanPath([string]$Root, [string]$Path) {
    $escape = New-TaskError 'path-escape' "path escapes workspace: '$Path'"
    $relative = $Path.Replace('\', '/')
    if ([IO.Path]::IsPathRooted($Path) -or $relative.StartsWith('/') -or $relative -match '^[A-Za-z]:' -or
        $relative.Split('/') -contains '..') { throw $escape }
    if (-not (Test-TaskPlanPath $relative)) {
        throw (New-TaskError 'invalid-argument' "invalid plan '$Path': use a workspace-relative .md path of letters, digits, '.', '_', '-' and '/'")
    }
    $full = [IO.Path]::GetFullPath((Join-Path $Root $relative))
    if (-not (Test-FrontierPathWithin $Root $full)) { throw $escape }
    $current = $Root
    foreach ($segment in $relative.Split('/')) {
        $current = Join-Path $current $segment
        $item = Get-Item -LiteralPath $current -Force -ErrorAction SilentlyContinue
        if ($null -ne $item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw $escape }
    }
    return @{ rel = $relative; full = $full }
}

# SHA-256 of the plan read as UTF-8 with CRLF -> LF, matching Get-LfHash in templates.ps1.
function Get-PlanDigest([hashtable]$Target) {
    $info = [IO.FileInfo]::new($Target.full)
    if (-not $info.Exists) { throw (New-TaskError 'plan-missing' "plan file not found: '$($Target.rel)'") }
    if ($info.Length -gt $script:TaskMaxPlanBytes) { throw (New-TaskError 'invalid-argument' "invalid plan '$($Target.rel)': the file exceeds $($script:TaskMaxPlanBytes) bytes") }
    $text = [IO.File]::ReadAllText($info.FullName).Replace("`r`n", "`n")
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.UTF8Encoding]::new($false).GetBytes($text))).ToLowerInvariant()
}

# unbound, current, changed, or unavailable when the bound plan is missing, escapes, is oversized or
# cannot be read; any other error propagates.
function Get-TaskPlanStatus([string]$Root, $Record) {
    $planInfo = $Record['plan']
    if ($null -eq $planInfo) { return 'unbound' }
    try { $digest = Get-PlanDigest (Resolve-PlanPath $Root $planInfo['path']) }
    catch [IO.IOException], [UnauthorizedAccessException] { return 'unavailable' }
    catch { if ($_.Exception.Data.Contains('code')) { return 'unavailable' }; throw }
    return ($digest -ceq $planInfo['sha256']) ? 'current' : 'changed'
}

function Get-SubjectWords([string]$Text) {
    $words = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($hit in [regex]::Matches($Text.ToLowerInvariant(), '[a-z0-9][a-z0-9-]{1,30}')) {
        $word = $hit.Value
        if ($script:TaskStopWords.Contains($word)) { continue }
        if ($word.Length -gt 3 -and $word.EndsWith('s') -and -not $word.EndsWith('ss')) { $word = $word.Substring(0, $word.Length - 1) }
        $null = $words.Add($word)
    }
    return , $words
}

function Get-TaskStoreSummary([string]$Root) {
    $dir = Get-TaskStoreDir $Root
    $records = [System.Collections.Generic.List[object]]::new()
    $invalid = [System.Collections.Generic.List[object]]::new()
    if (Test-Path -LiteralPath $dir -PathType Container) {
        foreach ($file in @(Get-ChildItem -LiteralPath $dir -Filter '*.json' -File -Force | Sort-Object Name)) {
            $loaded = Read-TaskRecord $file.FullName
            if ($loaded.ok) { $records.Add($loaded.record) } else { $invalid.Add([ordered]@{ file = $file.FullName; error = $loaded.error }) }
        }
    }
    return @{ dir = $dir; valid = $records.Count; invalid = @($invalid); records = @($records) }
}

function Test-TaskOpen($Record) {
    $all = @($Record['stages'])
    return $all.Count -eq 0 -or @($all | Where-Object { $_['status'] -cin @('planned', 'active') }).Count -gt 0
}
function Find-TaskItem($List, [string]$Key, [string]$Value) {
    foreach ($item in $List) { if ($item[$Key] -ceq $Value) { return $item } }
    return $null
}

# Sessions and decisions evict their oldest entry at the cap and count it in 'dropped'.
function Add-TaskCapped($Record, [string]$Field, $Item, [int]$Cap) {
    $list = $Record[$Field]
    while ($list.Count -ge $Cap) { $list.RemoveAt(0); $Record['dropped'][$Field] = [long]$Record['dropped'][$Field] + 1 }
    $list.Add($Item)
}
function Add-TaskDecision($Record, [string]$Text, [string]$Detail) {
    $line = ($Text.Length -gt 300) ? $Text.Substring(0, 297) + '...' : $Text
    Add-TaskCapped $Record 'decisions' ([ordered]@{ at = (Get-TaskTimestamp); kind = 'decision'; text = $line; why = $Detail }) 40
}
