#!/usr/bin/env pwsh
#Requires -Version 7.4

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:pass = 0
$script:fail = 0
$script:repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$script:taskScript = Join-Path $script:repoRoot 'scripts' 'task-records.ps1'
$script:workspace = Join-Path $PSScriptRoot ('.task-records-behavior-' + [guid]::NewGuid().ToString('N'))
$script:outside = "$($script:workspace)-outside"
$script:tasksDir = Join-Path $script:workspace '.frontier' 'state' 'tasks'

# Schema 1 verbatim from technical-design.md section 4. Test-Json (PowerShell 7.4+) validates draft 2020-12,
# including $schema, $id, $defs and $ref, so no line was removed.
$script:recordSchema = @'
{
  "$schema": "https://json-schema.org/draft/2020-12/schema", "$id": "urn:frontier:task-record:1",
  "type": "object", "additionalProperties": false,
  "required": ["schemaVersion", "id", "title", "request", "plan", "sessions", "links", "stages", "decisions", "dropped",
    "revision", "createdAt", "updatedAt"],
  "$defs": {
    "ts": { "type": "string", "pattern": "^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}\\.[0-9]{3}Z$" },
    "rev": { "type": "integer", "minimum": 1 },
    "count": { "type": "integer", "minimum": 0 }
  },
  "properties": {
    "schemaVersion": { "const": 1 },
    "id": { "type": "string", "pattern": "^[a-z0-9][a-z0-9-]{2,63}$" },
    "title": { "type": "string", "minLength": 1, "maxLength": 120 },
    "request": { "type": "string", "minLength": 1, "maxLength": 4000 },
    "plan": { "type": ["object", "null"], "additionalProperties": false, "required": ["path", "sha256", "revision"],
      "properties": {
        "path": { "type": "string", "maxLength": 200, "pattern": "^[A-Za-z0-9._][A-Za-z0-9._/-]*\\.md$" },
        "sha256": { "type": "string", "pattern": "^[0-9a-f]{64}$" },
        "revision": { "$ref": "#/$defs/rev" } } },
    "sessions": { "type": "array", "maxItems": 50, "items": { "type": "object", "additionalProperties": false,
      "required": ["id", "linkedAt", "reason"], "properties": {
        "id": { "type": "string", "pattern": "^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$" },
        "linkedAt": { "$ref": "#/$defs/ts" },
        "reason": { "enum": ["created", "reopened", "edited", "linked"] } } } },
    "links": { "type": "object", "additionalProperties": false, "required": ["issue", "loopId"], "properties": {
      "issue": { "type": ["integer", "null"], "minimum": 1, "maximum": 2147483647 },
      "loopId": { "type": ["string", "null"], "pattern": "^[A-Za-z0-9][A-Za-z0-9._:+-]{0,63}$" } } },
    "stages": { "type": "array", "maxItems": 20, "items": { "type": "object", "additionalProperties": false,
      "required": ["name", "status", "acceptance"], "properties": {
        "name": { "type": "string", "pattern": "^[a-z][a-z0-9-]{1,39}$" },
        "status": { "enum": ["planned", "active", "done", "skipped"] },
        "acceptance": { "type": ["object", "null"], "additionalProperties": false,
          "required": ["state", "note", "planRevision", "at"], "properties": {
            "state": { "enum": ["accepted", "changes"] }, "note": { "type": "string", "maxLength": 300 },
            "planRevision": { "$ref": "#/$defs/rev" }, "at": { "$ref": "#/$defs/ts" } } } } } },
    "decisions": { "type": "array", "maxItems": 40, "items": { "type": "object", "additionalProperties": false,
      "required": ["at", "kind", "text", "why"], "properties": {
        "at": { "$ref": "#/$defs/ts" }, "kind": { "enum": ["decision", "issue", "pitfall"] },
        "text": { "type": "string", "minLength": 1, "maxLength": 300 }, "why": { "type": "string", "maxLength": 600 } } } },
    "dropped": { "type": "object", "additionalProperties": false, "required": ["sessions", "decisions"],
      "properties": { "sessions": { "$ref": "#/$defs/count" }, "decisions": { "$ref": "#/$defs/count" } } },
    "revision": { "$ref": "#/$defs/rev" }, "createdAt": { "$ref": "#/$defs/ts" }, "updatedAt": { "$ref": "#/$defs/ts" }
  }
}
'@

function Assert-True([bool]$Condition, [string]$Label) {
    if ($Condition) { $script:pass++; Write-Host "[PASS] $Label" } else { $script:fail++; Write-Host "[FAIL] $Label" }
}
function Assert-Equal($Actual, $Expected, [string]$Label) { Assert-True ($Actual -ceq $Expected) "$Label (expected '$Expected', actual '$Actual')" }
# A case that throws (for example on a missing field) counts as one failure and the run continues.
function Invoke-Case([string]$Name, [scriptblock]$Body) {
    Write-Host "-- $Name"
    try { & $Body } catch { Assert-True $false "$Name raised: $($_.Exception.Message)" }
}
function Start-Task([string[]]$Arguments) {
    $info = [System.Diagnostics.ProcessStartInfo]::new('pwsh')
    $info.WorkingDirectory = $script:repoRoot; $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
    # Repository-mode state under the temporary workspace, never the caller's private state binding.
    foreach ($name in @('FRONTIER_STATE_ROOT', 'FRONTIER_STATE_WORKSPACE', 'FRONTIER_STATE_AUTHORITY', 'FRONTIER_WORKSPACE_ROOT')) { [void]$info.Environment.Remove($name) }
    foreach ($item in @('-NoProfile', '-NonInteractive', '-File', $script:taskScript) + $Arguments + @('-WorkspaceRoot', $script:workspace, '-Json')) { $info.ArgumentList.Add([string]$item) }
    $process = [System.Diagnostics.Process]::Start($info)
    return [pscustomobject]@{ Process = $process; Out = $process.StandardOutput.ReadToEndAsync(); Err = $process.StandardError.ReadToEndAsync() }
}
function Complete-Task($Started) {
    if (-not $Started.Process.WaitForExit(120000)) { $Started.Process.Kill($true); throw 'task-records.ps1 did not exit within 120 s' }
    $stdout = $Started.Out.GetAwaiter().GetResult(); $null = $Started.Err.GetAwaiter().GetResult(); $json = $null
    if ($stdout.Trim()) { try { $json = $stdout | ConvertFrom-Json -AsHashtable } catch { $json = $null } }
    return [pscustomobject]@{ c = $Started.Process.ExitCode; j = $json; out = $stdout }
}
# No param block, so -Flag tokens stay in $args and are forwarded verbatim.
function Invoke-Task { return Complete-Task (Start-Task ([string[]]$args)) }
function Get-RecordPath([string]$Id) { return Join-Path $script:tasksDir "$Id.json" }
function Get-Hash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Get-TaskFailure($Result, [string]$Field) {
    $failure = ($Result.j -is [System.Collections.IDictionary]) ? $Result.j['error'] : $null
    return ($failure -is [System.Collections.IDictionary]) ? $failure[$Field] : $null
}
# ConvertFrom-Json turns ISO-like strings into DateTime, so exact string checks read System.Text.Json.
function Get-JsonString([string]$Text, [string[]]$Path) {
    $element = [System.Text.Json.JsonDocument]::Parse($Text, [System.Text.Json.JsonDocumentOptions]@{ MaxDepth = 16 }).RootElement
    foreach ($name in $Path) { $element = $element.GetProperty($name) }
    return $element.GetString()
}
function Test-Schema([string]$Text) { try { return [bool](Test-Json -Json $Text -Schema $script:recordSchema -ErrorAction SilentlyContinue) } catch { return $false } }
function Assert-Schema([string]$Id) { Assert-True (Test-Schema ([IO.File]::ReadAllText((Get-RecordPath $Id)))) "record '$Id' passes the schema 1 JSON Schema" }
function Assert-Ok($Result, [string]$Label) {
    $ok = $Result.c -eq 0 -and $Result.j -is [System.Collections.IDictionary] -and $Result.j['ok'] -eq $true
    Assert-True $ok ($ok ? "$Label exits 0" : "$Label exits 0 (exit $($Result.c): $($Result.out.Trim()))")
}
function Assert-Failure($Result, [int]$Exit, [string]$Code, [string]$Label, [string]$Message = '') {
    $actual = Get-TaskFailure $Result 'code'
    Assert-True ($Result.c -eq $Exit -and $actual -ceq $Code) "$Label exits $Exit with $Code (exit $($Result.c), code '$actual')"
    if ($Message) { Assert-Equal (Get-TaskFailure $Result 'message') $Message "$Label message" }
}

Write-Host ''
Write-Host 'Task records behavior tests'
Write-Host '==========================='

New-Item -ItemType Directory -Path $script:workspace -Force | Out-Null
try {
    & git -C $script:workspace init -q
    Assert-Equal $LASTEXITCODE 0 'git init prepares the temporary workspace'
    [IO.File]::WriteAllText((Join-Path $script:workspace 'plan.md'), "# Plan v1`n")
    [IO.File]::WriteAllText((Join-Path $script:workspace 'flow-plan.md'), "# Flow plan v1`n")

    Invoke-Case 'every action succeeds on its happy path' {
        $a = Invoke-Task create -Id demo-task -Title 'Adopt task records' -Request 'Add durable task records with plan revision binding for provenance' -Plan plan.md -Stages 'design,build' -Session s-1 -ExpectedRevision 0
        Assert-Ok $a 'create'
        Assert-True ($a.j.path -eq (Get-RecordPath 'demo-task')) 'create writes <state>/state/tasks/demo-task.json'
        Assert-True ($a.j.task.revision -eq 1 -and $a.j.task.plan.revision -eq 1 -and $a.j.task.sessions[0].reason -ceq 'created') 'create starts at revision 1 with plan revision 1 and a created session'
        Assert-Schema 'demo-task'
        $hash = Get-Hash (Get-RecordPath 'demo-task')
        $s = Invoke-Task show -Id demo-task
        Assert-Ok $s 'show'
        Assert-True ($s.j.changed -eq $false -and $s.j.planStatus -ceq 'current' -and $s.j.task.title -ceq 'Adopt task records') 'show reads the record in a new process with planStatus current'
        $w = Invoke-Task where -Request 'extend durable task records and plan revision checks'
        Assert-Ok $w 'where'
        Assert-True ($w.j.advisory -eq $true -and $w.j.verdict -ceq 'continue' -and $w.j.task -ceq 'demo-task') "where advises continuing demo-task ($($w.j.why))"
        $n = Invoke-Task where -Request 'design a marketing landing page with pricing tiers'
        Assert-True ($n.c -eq 0 -and $n.j.verdict -ceq 'new-task' -and $null -eq $n.j.task) 'where advises a new task for an unrelated request'
        $l = Invoke-Task list
        Assert-Ok $l 'list'
        Assert-True ($l.j['count'] -eq 1 -and $l.j.tasks[0].id -ceq 'demo-task' -and @($l.j.invalid).Count -eq 0) 'list summarizes the one valid record'
        Assert-Equal (Get-Hash (Get-RecordPath 'demo-task')) $hash 'show, where and list never write'
        $ls = Invoke-Task link-session -Id demo-task -Session s-2 -Reason reopened -ExpectedRevision 1
        Assert-Ok $ls 'link-session'
        Assert-True ($ls.j.task.revision -eq 2 -and @($ls.j.task.sessions).Count -eq 2 -and $ls.j.task.sessions[1].reason -ceq 'reopened') 'link-session adds one session and bumps the revision'
        $lk = Invoke-Task link -Id demo-task -Issue 42 -LoopId loop-1 -ExpectedRevision 2
        Assert-Ok $lk 'link'
        Assert-True ($lk.j.task.links.issue -eq 42 -and $lk.j.task.links.loopId -ceq 'loop-1') 'link binds an issue number and a loop reference'
        $un = Invoke-Task link -Id demo-task -Issue none -ExpectedRevision 3
        Assert-True ($un.c -eq 0 -and $null -eq $un.j.task.links.issue -and $un.j.task.links.loopId -ceq 'loop-1') 'link -Issue none clears only the issue'
        Assert-Ok (Invoke-Task stage -Id demo-task -Name design -Status active -ExpectedRevision 4) 'stage'
        $sk = Invoke-Task stage -Id demo-task -Name build -Status skipped -Why 'covered by design' -ExpectedRevision 5
        Assert-True ($sk.c -eq 0 -and $sk.j.task.stages[1].status -ceq 'skipped' -and $sk.j.task.decisions[0].why -ceq 'covered by design') 'stage -Status skipped -Why journals a decision'
        $ac = Invoke-Task accept -Id demo-task -Name design -State accepted -Note 'looks right' -ExpectedRevision 6
        Assert-Ok $ac 'accept'
        Assert-True ($ac.j.task.stages[0].acceptance.planRevision -eq 1 -and $ac.j.task.stages[0].status -ceq 'active') 'accept stores the plan revision and keeps the stage status'
        $rc = Invoke-Task reconcile -Id demo-task -ExpectedRevision 7
        Assert-Ok $rc 'reconcile'
        Assert-True ($rc.j.changed -eq $false -and $rc.j.task.revision -eq 7) 'reconcile on an unchanged plan writes nothing'
        Assert-Schema 'demo-task'
    }

    Invoke-Case 'usage errors exit 2 and leave the record unchanged' {
        $hash = Get-Hash (Get-RecordPath 'demo-task')
        Assert-Failure (Invoke-Task frobnicate) 2 'usage' 'unknown action' "usage: unknown action 'frobnicate'"
        Assert-Failure (Invoke-Task stage -Id demo-task -Name design -Status done) 2 'usage' 'mutation without -ExpectedRevision' 'usage: stage requires -ExpectedRevision'
        Assert-Failure (Invoke-Task show -Id demo-task -Bogus 1) 2 'usage' 'unknown flag'
        Assert-Failure (Invoke-Task show -Id demo-task -Title x) 2 'usage' 'flag that does not apply' 'usage: -Title does not apply to show'
        Assert-Failure (Invoke-Task link-session -Id demo-task -Session s-9 -ExpectedRevision x) 2 'usage' 'malformed -ExpectedRevision' 'usage: -ExpectedRevision must be a whole number from 0 to 2147483647'
        Assert-Failure (Invoke-Task stage -Id demo-task -Name design -Status skipped -ExpectedRevision 7) 2 'usage' 'skipped without -Why' 'usage: -Status skipped requires -Why'
        Assert-Equal (Get-Hash (Get-RecordPath 'demo-task')) $hash 'usage errors leave the record byte-identical'
    }

    Invoke-Case 'a stale revision is rejected without writing' {
        Assert-Ok (Invoke-Task create -Id stale-task -Title 'Stale probe' -Request 'Exercise compare and swap' -Stages design -ExpectedRevision 0) 'create stale-task'
        $hash = Get-Hash (Get-RecordPath 'stale-task')
        Assert-Failure (Invoke-Task stage -Id stale-task -Name design -Status active -ExpectedRevision 7) 1 'stale-revision' 'stage with expected revision 7' "stale revision for task 'stale-task': expected 7, current 1; re-read the task and retry"
        Assert-Equal (Get-Hash (Get-RecordPath 'stale-task')) $hash 'a stale write leaves the record byte-identical'
    }

    Invoke-Case 'two writers with the same expected revision: exactly one wins' {
        Assert-Ok (Invoke-Task create -Id race-task -Title 'Race probe' -Request 'Two concurrent writers' -ExpectedRevision 0) 'create race-task'
        $first = Start-Task @('link-session', '-Id', 'race-task', '-Session', 'race-a', '-ExpectedRevision', '1')
        $second = Start-Task @('link-session', '-Id', 'race-task', '-Session', 'race-b', '-ExpectedRevision', '1')
        $results = @((Complete-Task $first), (Complete-Task $second))
        Assert-Equal (@($results | ForEach-Object { $_.c } | Sort-Object) -join ',') '0,1' 'exactly one concurrent writer exits 0 and the other exits 1'
        $loser = @($results | Where-Object { $_.c -ne 0 } | ForEach-Object { Get-TaskFailure $_ 'code' })
        Assert-True ($loser.Count -eq 1 -and $loser[0] -cin @('stale-revision', 'store-busy')) "the rejected writer reports stale-revision or store-busy ($($loser -join ','))"
        $s = Invoke-Task show -Id race-task
        Assert-True ($s.j.task.revision -eq 2 -and @($s.j.task.sessions).Count -eq 1) 'the record ends at revision 2 with one linked session'
        Assert-Schema 'race-task'
    }

    Invoke-Case 'create on an existing id is rejected' {
        $hash = Get-Hash (Get-RecordPath 'demo-task')
        Assert-Failure (Invoke-Task create -Id demo-task -Title 'Again' -Request 'Again' -ExpectedRevision 0) 1 'task-exists' 'create on an existing id' "task 'demo-task' already exists"
        Assert-Equal (Get-Hash (Get-RecordPath 'demo-task')) $hash 'the existing record is left unchanged'
    }

    Invoke-Case 'sessions are capped at 50 and evictions are counted' {
        Assert-Ok (Invoke-Task create -Id cap-task -Title 'Session cap probe' -Request 'Fill the session list past its cap' -Session s-0 -ExpectedRevision 0) 'create cap-task'
        $failed = @(foreach ($i in 1..51) { $r = Invoke-Task link-session -Id cap-task -Session "s-$i" -ExpectedRevision $i; if ($r.c -ne 0) { "s-$i" } })
        Assert-Equal ($failed -join ',') '' '51 sequential link-session calls succeed'
        $s = Invoke-Task show -Id cap-task
        $ids = @($s.j.task.sessions | ForEach-Object { $_.id })
        Assert-True ($ids.Count -eq 50 -and $s.j.task.dropped.sessions -eq 2 -and $ids[0] -ceq 's-2' -and $ids[-1] -ceq 's-51') "52 distinct sessions keep the newest 50 and count 2 dropped ($($ids.Count) kept)"
        Assert-Equal $s.j.task.revision 52 'each added session bumps the revision'
        Assert-Schema 'cap-task'
    }

    Invoke-Case 'reserved and malformed ids are rejected' {
        foreach ($bad in @('con', 'nul')) { Assert-Failure (Invoke-Task create -Id $bad -Title 'Device' -Request 'Device name id' -ExpectedRevision 0) 1 'invalid-argument' "id '$bad'" }
        Assert-Failure (Invoke-Task create -Id Bad_Id -Title 'Bad' -Request 'Bad id' -ExpectedRevision 0) 1 'invalid-argument' "id 'Bad_Id'" "invalid id 'Bad_Id': use 3-64 lowercase letters, digits or hyphens"
    }

    Invoke-Case 'plan paths that escape the workspace are rejected' {
        $linkPath = Join-Path $script:workspace 'escape-link'
        New-Item -ItemType Directory -Path $script:outside -Force | Out-Null; [IO.File]::WriteAllText((Join-Path $script:outside 'x.md'), "# outside`n")
        $null = New-Item -ItemType ($IsWindows ? 'Junction' : 'SymbolicLink') -Path $linkPath -Target $script:outside
        try {
            foreach ($plan in @('../x.md', '/x.md', 'C:/x.md', 'a\..\..\x.md', 'escape-link/x.md')) {
                Assert-Failure (Invoke-Task create -Id esc-task -Title 'Escape' -Request 'Escape probe' -Plan $plan -ExpectedRevision 0) 1 'path-escape' "plan '$plan'" "path escapes workspace: '$plan'"
            }
        } finally { if ($IsWindows) { [IO.Directory]::Delete($linkPath) } else { [IO.File]::Delete($linkPath) } }
        Assert-True (-not (Test-Path -LiteralPath (Get-RecordPath 'esc-task'))) 'no record is written for an escaping plan'
    }

    Invoke-Case 'linking an already linked session is a byte-identical no-op' {
        Assert-Ok (Invoke-Task create -Id noop-task -Title 'Noop probe' -Request 'Link the same session twice' -Session s-1 -ExpectedRevision 0) 'create noop-task'
        $hash = Get-Hash (Get-RecordPath 'noop-task')
        $r = Invoke-Task link-session -Id noop-task -Session s-1 -ExpectedRevision 1
        Assert-True ($r.c -eq 0 -and $r.j.changed -eq $false -and $r.j.task.revision -eq 1) 'the repeated link-session returns changed false at revision 1'
        Assert-Equal (Get-Hash (Get-RecordPath 'noop-task')) $hash 'the no-op leaves the record byte-identical'
    }

    Invoke-Case 'date-like strings survive rewrites verbatim' {
        $loopId = '2026-11-27T10:00:00.000Z'; $title = 'Release 2026-11-27'
        Assert-Ok (Invoke-Task create -Id date-task -Title $title -Request 'Keep date-like strings verbatim' -ExpectedRevision 0) 'create date-task'
        Assert-Ok (Invoke-Task link -Id date-task -LoopId $loopId -ExpectedRevision 1) 'link a date-like loopId'
        Assert-Ok (Invoke-Task link-session -Id date-task -Session s-date -ExpectedRevision 2) 'rewrite the record once more'
        $shown = (Invoke-Task show -Id date-task).out
        $stored = [IO.File]::ReadAllText((Get-RecordPath 'date-task'))
        Assert-Equal (Get-JsonString $shown 'task', 'title') $title 'show returns the date-like title verbatim'
        Assert-Equal (Get-JsonString $shown 'task', 'links', 'loopId') $loopId 'show returns the date-like loopId verbatim'
        Assert-Equal (Get-JsonString $stored 'title') $title 'the stored record keeps the title verbatim'
        Assert-Equal (Get-JsonString $stored 'links', 'loopId') $loopId 'the stored record keeps the loopId verbatim'
        Assert-Schema 'date-task'
    }

    Invoke-Case 'acceptance is bound to the plan revision' {
        Assert-Ok (Invoke-Task create -Id flow-task -Title 'Gate flow' -Request 'Gate acceptance on the approved plan' -Plan flow-plan.md -Stages 'design,build' -ExpectedRevision 0) 'create flow-task'
        Assert-Ok (Invoke-Task accept -Id flow-task -Name design -State accepted -ExpectedRevision 1) 'accept design on plan revision 1'
        [IO.File]::WriteAllText((Join-Path $script:workspace 'flow-plan.md'), "# Flow plan v2`n")
        Assert-Equal (Invoke-Task show -Id flow-task).j.planStatus 'changed' 'show reports the edited plan as changed'
        Assert-Failure (Invoke-Task accept -Id flow-task -Name build -State accepted -ExpectedRevision 2) 1 'plan-changed' 'accept after a plan edit' 'plan changed since it was approved; run reconcile'
        $rc = Invoke-Task reconcile -Id flow-task -Why 're-approved v2' -ExpectedRevision 2
        Assert-Ok $rc 'reconcile after the plan edit'
        Assert-True ($rc.j.task.plan.revision -eq 2 -and @($rc.j.cleared) -ccontains 'design' -and $null -eq $rc.j.task.stages[0].acceptance) 'reconcile bumps plan.revision to 2 and clears the design acceptance'
        Assert-Equal $rc.j.task.decisions[-1].text 'plan revision 1 -> 2 (flow-plan.md); cleared: design' 'reconcile journals the revision change'
        $ok = Invoke-Task accept -Id flow-task -Name build -State accepted -ExpectedRevision 3
        Assert-True ($ok.c -eq 0 -and $ok.j.task.stages[1].acceptance.planRevision -eq 2) 'accept succeeds after reconcile on plan revision 2'
        Assert-Schema 'flow-task'
    }

    Invoke-Case 'every record written passes the schema 1 JSON Schema' {
        Assert-True (-not (Test-Schema '{}')) 'the embedded schema rejects an empty object'
        $demo = [IO.File]::ReadAllText((Get-RecordPath 'demo-task'))
        Assert-True (-not (Test-Schema ($demo.TrimEnd().TrimEnd('}') + ', "extra": 1 }'))) 'the embedded schema rejects an unknown field'
        $names = @(Get-ChildItem -LiteralPath $script:tasksDir -Filter '*.json' -File | ForEach-Object { $_.BaseName } | Sort-Object)
        Assert-Equal ($names -join ',') 'cap-task,date-task,demo-task,flow-task,noop-task,race-task,stale-task' 'the store holds exactly the records the cases created'
        foreach ($name in $names) { Assert-Schema $name }
        Assert-Equal (@(Get-ChildItem -LiteralPath $script:tasksDir -Filter '*.tmp' -File).Count) 0 'atomic writes leave no temporary files'
    }

    Invoke-Case 'a corrupt record fails closed and is never rewritten' {
        Assert-Ok (Invoke-Task create -Id corrupt-task -Title 'Corrupt probe' -Request 'Break the record on disk' -ExpectedRevision 0) 'create corrupt-task'
        Assert-Schema 'corrupt-task'
        $path = Get-RecordPath 'corrupt-task'; [IO.File]::WriteAllText($path, '{ broken', [Text.UTF8Encoding]::new($false)); $hash = Get-Hash $path
        $s = Invoke-Task show -Id corrupt-task
        Assert-Failure $s 1 'record-invalid' 'show of a corrupt record'
        Assert-True ([string](Get-TaskFailure $s 'message') -like "task record '*corrupt-task.json' is unreadable or invalid: *; it was left unchanged") 'record-invalid names the file and says it was left unchanged'
        Assert-Failure (Invoke-Task link-session -Id corrupt-task -Session s-1 -ExpectedRevision 1) 1 'record-invalid' 'a mutation of a corrupt record'
        $l = Invoke-Task list
        Assert-True ($l.c -eq 1 -and @($l.j.invalid).Count -eq 1 -and [string]$l.j.invalid[0].file -like '*corrupt-task.json') 'list exits 1 and reports exactly one invalid record'
        $w = Invoke-Task where -Request 'corrupt record probe'
        Assert-True ($w.c -eq 0 -and $w.j.invalid -eq 1) 'where still answers and counts the invalid record'
        Assert-Equal (Get-Hash $path) $hash 'the corrupt record is byte-identical afterwards'
    }

    Invoke-Case 'missing tasks, stages and plans report their codes' {
        Assert-Failure (Invoke-Task show -Id ghost-task) 1 'unknown-task' 'show of a missing task' "unknown task 'ghost-task'"
        Assert-Failure (Invoke-Task stage -Id ghost-task -Name design -Status active -ExpectedRevision 1) 1 'unknown-task' 'a mutation of a missing task' "unknown task 'ghost-task'"
        Assert-True (-not (Test-Path -LiteralPath (Get-RecordPath 'ghost-task'))) 'no record is written for a missing task'
        Assert-Ok (Invoke-Task create -Id loose-task -Title 'Unbound probe' -Request 'A task without a plan' -Stages design -ExpectedRevision 0) 'create loose-task without a plan'
        Assert-Equal (Invoke-Task show -Id loose-task).j.planStatus 'unbound' 'show reports a task without a plan as unbound'
        Assert-Failure (Invoke-Task accept -Id loose-task -Name qa -State accepted -ExpectedRevision 1) 1 'unknown-stage' 'accept on an unknown stage' "unknown stage 'qa' for task 'loose-task'"
        Assert-Failure (Invoke-Task accept -Id loose-task -Name design -State accepted -ExpectedRevision 1) 1 'plan-unbound' 'accept without a bound plan' "no plan bound to task 'loose-task'; run reconcile -Plan <path>"
        Assert-Failure (Invoke-Task reconcile -Id loose-task -ExpectedRevision 1) 1 'plan-unbound' 'reconcile without -Plan on an unbound task' "no plan bound to task 'loose-task'; run reconcile -Plan <path>"
        [IO.File]::WriteAllText((Join-Path $script:workspace 'gone-plan.md'), "# Gone plan`n")
        Assert-Ok (Invoke-Task create -Id gone-task -Title 'Missing plan probe' -Request 'Delete the bound plan' -Plan gone-plan.md -Stages design -ExpectedRevision 0) 'create gone-task with a plan'
        Remove-Item -LiteralPath (Join-Path $script:workspace 'gone-plan.md')
        Assert-Equal (Invoke-Task show -Id gone-task).j.planStatus 'unavailable' 'show reports a deleted plan as unavailable'
        $hash = Get-Hash (Get-RecordPath 'gone-task')
        Assert-Failure (Invoke-Task accept -Id gone-task -Name design -State accepted -ExpectedRevision 1) 1 'plan-missing' 'accept after the plan was deleted' "plan file not found: 'gone-plan.md'"
        Assert-Failure (Invoke-Task reconcile -Id gone-task -ExpectedRevision 1) 1 'plan-missing' 'reconcile after the plan was deleted' "plan file not found: 'gone-plan.md'"
        Assert-Equal (Get-Hash (Get-RecordPath 'gone-task')) $hash 'rejected accept and reconcile leave the record byte-identical'
        Assert-Schema 'loose-task'; Assert-Schema 'gone-task'
    }

    Invoke-Case 'stage lists are capped at 20' {
        $twenty = @(1..20 | ForEach-Object { "st-$_" }) -join ','
        Assert-Failure (Invoke-Task create -Id stages-task -Title 'Stage cap probe' -Request 'Too many stages' -Stages "$twenty,st-21" -ExpectedRevision 0) 1 'limit-reached' 'create with 21 stages' 'stage limit reached (20)'
        Assert-True (-not (Test-Path -LiteralPath (Get-RecordPath 'stages-task'))) 'no record is written for 21 stages'
        Assert-Ok (Invoke-Task create -Id stages-task -Title 'Stage cap probe' -Request 'Exactly twenty stages' -Stages $twenty -ExpectedRevision 0) 'create with 20 stages'
        $hash = Get-Hash (Get-RecordPath 'stages-task')
        Assert-Failure (Invoke-Task stage -Id stages-task -Name st-21 -Status planned -ExpectedRevision 1) 1 'limit-reached' 'stage adding a 21st stage' 'stage limit reached (20)'
        Assert-Equal (Get-Hash (Get-RecordPath 'stages-task')) $hash 'the rejected stage leaves the record byte-identical'
        Assert-Schema 'stages-task'
    }

    # A hand-edited full journal is a valid record; the next decision must evict the oldest one.
    Invoke-Case 'decisions are capped at 40 and evictions are counted' {
        Assert-Ok (Invoke-Task create -Id log-task -Title 'Decision cap probe' -Request 'Fill the decision journal past its cap' -Stages design -ExpectedRevision 0) 'create log-task'
        $path = Get-RecordPath 'log-task'; $text = [IO.File]::ReadAllText($path)
        $seed = @(1..40 | ForEach-Object { '{"at":"2026-11-27T00:00:00.000Z","kind":"decision","text":"seed ' + $_ + '","why":""}' }) -join ','
        $seeded = $text.Replace('"decisions": []', '"decisions": [' + $seed + ']')
        Assert-True ($seeded -cne $text) 'the record is seeded with a full journal of 40 decisions'
        [IO.File]::WriteAllText($path, $seeded, [Text.UTF8Encoding]::new($false))
        $r = Invoke-Task stage -Id log-task -Name design -Status active -Why 'newest decision' -ExpectedRevision 1
        Assert-Ok $r 'stage -Why on a full journal'
        $texts = @($r.j.task.decisions | ForEach-Object { $_.text })
        Assert-True ($texts.Count -eq 40 -and $texts[0] -ceq 'seed 2' -and $r.j.task.decisions[-1].why -ceq 'newest decision') "a 41st decision keeps the newest 40 ($($texts.Count) kept, first '$($texts[0])')"
        Assert-Equal $r.j.task.dropped.decisions 1 'the evicted decision is counted in dropped.decisions'
        Assert-Schema 'log-task'
    }

    # Records escape non-ASCII text (6 bytes per character), so each 600-character -Why adds about 3.7 KB
    # and the cap is reached well before the decision journal starts evicting.
    Invoke-Case 'a write past 131072 bytes is rejected as record-too-large' {
        $wide = [string]::new([char]0x00E9, 600)
        Assert-Ok (Invoke-Task create -Id big-task -Title 'Size cap probe' -Request ([string]::new([char]0x00E9, 4000)) -Stages design -ExpectedRevision 0) 'create big-task with a 4000-character request'
        $revision = 1; $last = $null; $before = ''
        while ($revision -le 40) {
            $before = Get-Hash (Get-RecordPath 'big-task')
            $last = Invoke-Task stage -Id big-task -Name design -Status active -Why $wide -ExpectedRevision $revision
            if ($last.c -ne 0) { break }
            $revision++
        }
        Assert-Failure $last 1 'record-too-large' "stage write at revision $revision" 'task record would exceed 131072 bytes; shorten text fields'
        Assert-Equal (Get-Hash (Get-RecordPath 'big-task')) $before 'the oversized write leaves the record byte-identical'
        Assert-True ((Get-Item -LiteralPath (Get-RecordPath 'big-task')).Length -le 131072) 'the stored record stays within 131072 bytes'
        Assert-Equal (@(Get-ChildItem -LiteralPath $script:tasksDir -Filter '*.tmp' -File).Count) 0 'the rejected write leaves no temporary file'
        Assert-Schema 'big-task'
    }

    # Runs last: it fills the store to the record cap.
    Invoke-Case 'create stops at 500 task records' {
        $template = [IO.File]::ReadAllText((Get-RecordPath 'stale-task'))
        $existing = @(Get-ChildItem -LiteralPath $script:tasksDir -Filter '*.json' -File).Count
        foreach ($i in ($existing + 1)..500) {
            $fillId = 'fill-{0:d3}' -f $i
            [IO.File]::WriteAllText((Get-RecordPath $fillId), $template.Replace('"id": "stale-task"', "`"id`": `"$fillId`""), [Text.UTF8Encoding]::new($false))
        }
        Assert-Equal (@(Get-ChildItem -LiteralPath $script:tasksDir -Filter '*.json' -File).Count) 500 'the store holds 500 records'
        Assert-Failure (Invoke-Task create -Id over-task -Title 'Record cap probe' -Request 'One record too many' -ExpectedRevision 0) 1 'limit-reached' 'create at 500 records' 'task record limit reached (500)'
        Assert-True (-not (Test-Path -LiteralPath (Get-RecordPath 'over-task'))) 'no 501st record is written'
    }
} finally {
    Remove-Item -LiteralPath $script:workspace -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $script:outside -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
Write-Host "Task records behavior tests: $script:pass passed, $script:fail failed"
exit (($script:fail -gt 0) ? 1 : 0)
