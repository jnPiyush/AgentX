# Frontier CLI module 'loop-1': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# LOOP: Iterative refinement
# ---------------------------------------------------------------------------

function Invoke-LoopCmd {
    $action = if ($Script:SubArgs.Count -gt 0) { $Script:SubArgs[0] } else { 'status' }
    # Shift subargs past the action for loop subcommands
    $Script:SubArgs = @(if ($Script:SubArgs.Count -gt 1) { $Script:SubArgs[1..($Script:SubArgs.Count - 1)] } else { @() })
    $operation = $null
    try {
        if ($action -in @('start', 'baseline', 'adopt-scope', 'iterate', 'complete', 'cancel', 'rollback', 'verify', 'consume')) {
            . (Join-Path $Script:INSTALL_RUNTIME_DIR 'loop-engineering.ps1')
            $lockPath = Join-Path (Get-LoopStateDirectory) 'loop-operation.lock'
            $relative = [IO.Path]::GetRelativePath($Script:ROOT, $lockPath)
            if ($relative -match '^\.\.([\\/]|$)' -or [IO.Path]::IsPathRooted($relative)) { Assert-FrontierStatePath $lockPath }
            else { $null = Resolve-LoopEngineeringPath $Script:ROOT $relative }
            [void][IO.Directory]::CreateDirectory((Split-Path $lockPath -Parent))
            try { $operation = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None) }
            catch [IO.IOException] { throw 'Another loop mutation is running. Wait for its verification to finish; no loop state was changed.' }
        }
        switch ($action) {
            'start'    { Invoke-LoopStart }
            'baseline' { Invoke-LoopBaseline }
            'adopt-scope' { Invoke-LoopAdoptScope }
            'status'   { Invoke-LoopStatus }
            'affected' { Invoke-LoopAffected }
            'preflight' { Invoke-LoopEngineeringAction 'preflight' }
            'review-packet' { Invoke-LoopEngineeringAction 'review-packet' }
            'reviewer-check' { Invoke-LoopEngineeringAction 'reviewer-check' }
            'timing' { Invoke-LoopEngineeringAction 'timing' }
            'iterate'  { Invoke-LoopIterate }
            'complete'  { Invoke-LoopComplete }
            'cancel'    { Invoke-LoopCancel }
            'verify'    { Invoke-LoopVerify }
            'rollback'  { Invoke-LoopRollback }
            'gate'      { Invoke-LoopGateCheck }
            'applicability' { Invoke-LoopApplicability }
            'consume' { Invoke-LoopConsume }
            default     { Write-CliOutput "Unknown loop action: $action" }
        }
    } finally { if ($operation) { $operation.Dispose() } }
}

function ConvertTo-LoopArtifactPattern([string]$Glob) {
    $glob = ([string]$Glob).Replace('\', '/').Trim() -replace '^\./', ''
    if (-not $glob -or $glob.StartsWith('/') -or $glob -match '^[a-zA-Z]:' -or $glob -match '(^|/)\.\.(/|$)') {
        throw "Invalid declared artifact pattern '$Glob'; use workspace-relative globs."
    }
    $builder = [Text.StringBuilder]::new('^')
    for ($index = 0; $index -lt $glob.Length; $index++) {
        $char = $glob[$index]
        if ($char -eq '*' -and $index + 1 -lt $glob.Length -and $glob[$index + 1] -eq '*') {
            if ($index + 2 -lt $glob.Length -and $glob[$index + 2] -eq '/') { [void]$builder.Append('(?:.*/)?'); $index += 2 }
            else { [void]$builder.Append('.*'); $index++ }
        } elseif ($char -eq '*') { [void]$builder.Append('[^/]*') }
        elseif ($char -eq '?') { [void]$builder.Append('[^/]') }
        else { [void]$builder.Append([regex]::Escape([string]$char)) }
    }
    return $builder.Append('$').ToString().ToLowerInvariant()
}

function Get-LoopDeclaredArtifactPatterns {
    # frontier-artifacts.json declares PRD/TechSpec paths whose names the built-in rules do not recognize.
    $file = Join-Path $Script:ROOT 'frontier-artifacts.json'
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return @() }
    $stamp = "$file|$((Get-Item -LiteralPath $file).LastWriteTimeUtc.Ticks)"
    $cache = Get-Variable -Name LoopArtifactDeclarationCache -Scope Script -ValueOnly -ErrorAction SilentlyContinue
    if ($cache -and $cache.stamp -ceq $stamp) { return $cache.patterns }
    try {
        $declaration = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json -ErrorAction Stop
        if ($declaration.schemaVersion -ne 1 -or $declaration.coveredArtifacts -isnot [array]) { throw 'expected schemaVersion 1 and a coveredArtifacts array' }
        $patterns = @($declaration.coveredArtifacts | ForEach-Object { ConvertTo-LoopArtifactPattern $_ })
    } catch {
        throw "frontier-artifacts.json is invalid: $($_.Exception.Message)"
    }
    $Script:LoopArtifactDeclarationCache = [PSCustomObject]@{ stamp = $stamp; patterns = $patterns }
    return $patterns
}

function Test-LoopCoveredPath([string]$Path) {
    $normalized = $Path.Replace('\', '/').ToLowerInvariant()
    if ($normalized -match '(^|/)\.\.?($|/)') { return $true }
    if ($normalized -eq 'frontier-artifacts.json') { return $true }
    foreach ($pattern in @(Get-LoopDeclaredArtifactPatterns)) { if ($normalized -match $pattern) { return $true } }
    $exemptArtifact = $normalized -match '\.(md|mdc|txt|json|jsonc|json5|yaml|yml|toml|ini|cfg|config|xml|psd1|lock|env|properties|svg|png|jpg|jpeg|gif|webp|ico|pdf|docx|pptx|xlsx|csv|tsv|log|map|woff|woff2|ttf)$|(^|/)(\.gitignore|\.gitattributes|\.editorconfig|\.env)$'
    if ($normalized -match '(^|/)(prd|specs|techspecs)/[^/]+$|(^|/)(prd|spec|techspec)[-_.][^/]+$') { return $true }
    if ($normalized -match '(^|/)(\.frontier/runtime|\.github/hooks|scripts)/') { return -not $exemptArtifact }
    if ($normalized -match '(^|/)(tests?|__tests__)/(?:[^/]+/)*(e2e|integration)/(.*(\.(test|spec)\.[^/]+|-behavior\.ps1|tests?\.(cs|java))|(?:.*/)?test_[^/]+\.py)$|(^|/)(tests?|__tests__)/.*\.(e2e|integration)\.(test|spec)\.[^/]+$') { return $false }
    return -not $exemptArtifact
}

function Invoke-LoopApplicability {
    $operation = Get-Flag @('--operation') ''
    try {
        $rawPaths = Get-Flag @('--paths') '[]'
        $paths = ConvertFrom-Json -InputObject $rawPaths -NoEnumerate -ErrorAction Stop
        if ($paths -isnot [array] -or @($paths | Where-Object { $_ -isnot [string] }).Count -gt 0) { throw 'Paths must be a JSON string array.' }
        if ($operation -notin @('read', 'research', 'review', 'commit', 'check', 'mutate')) { throw 'Unknown operation.' }
        if ($operation -eq 'mutate' -and ($paths.Count -eq 0 -or @($paths | Where-Object { [string]::IsNullOrWhiteSpace($_) }).Count -gt 0)) { throw 'Mutation scope is required.' }
    } catch {
        Write-CliOutput "BLOCK: invalid applicability scope: $_"
        exit 1
    }
    $covered = @($paths | Where-Object { Test-LoopCoveredPath $_ })
    [Console]::Out.WriteLine(([ordered]@{ schemaVersion = 1; operation = $operation; paths = @($paths); coveredPaths = $covered; requiresEngineeringLoop = ($operation -eq 'mutate' -and $covered.Count -gt 0) } | ConvertTo-Json -Compress))
}

function Invoke-LoopGit([string[]]$Arguments, [AllowNull()][string]$InputText = $null) {
    $startInfo = [Diagnostics.ProcessStartInfo]::new('git')
    $startInfo.WorkingDirectory = $Script:ROOT
    $startInfo.UseShellExecute = $false
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $startInfo.RedirectStandardInput = $true
    $startInfo.Environment['GIT_TERMINAL_PROMPT'] = '0'
    foreach ($argument in $Arguments) { $startInfo.ArgumentList.Add($argument) }
    $process = [Diagnostics.Process]::Start($startInfo)
    try {
        if ($null -ne $InputText) { $process.StandardInput.Write($InputText) }
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(10000)) {
            $process.Kill($true)
            throw 'Git scope inspection timed out after 10000 ms.'
        }
        if ($process.ExitCode -ne 0) { throw $stderr.GetAwaiter().GetResult() }
        return $stdout.GetAwaiter().GetResult()
    } finally { $process.Dispose() }
}

function Get-LoopCoveredSnapshot([switch]$Staged) {
    $entries = @()
    if ($Staged) {
        $records = (Invoke-LoopGit @('diff', '--cached', '--raw', '--no-abbrev', '--no-renames', '-z', '--')) -split "`0"
        for ($index = 0; $index + 1 -lt $records.Count; $index += 2) {
            $header = $records[$index] -split ' '
            $path = $records[$index + 1]
            if ($header.Count -ne 5 -or $header[4] -eq 'U') { throw 'Unresolved index scope.' }
            if (Test-LoopCoveredPath $path) { $entries += [ordered]@{ path = $path; blob = $header[3]; mode = $header[1] } }
        }
    } else {
        try { [void](Invoke-LoopGit @('rev-parse', '--git-dir')) } catch { return @() }
        try { $base = (Invoke-LoopGit @('rev-parse', '--verify', 'HEAD')).Trim() }
        catch { $base = (Invoke-LoopGit @('hash-object', '-t', 'tree', '--stdin')).Trim() }
        $modeByPath = @{}
        $worktreeRecords = (Invoke-LoopGit @('diff', $base, '--raw', '--no-abbrev', '--no-renames', '-z', '--')) -split "`0"
        for ($index = 0; $index + 1 -lt $worktreeRecords.Count; $index += 2) {
            $header = $worktreeRecords[$index] -split ' '
            if ($header.Count -ne 5 -or $header[4] -eq 'U') { throw 'Unresolved worktree scope.' }
            $modeByPath[$worktreeRecords[$index + 1]] = $header[1]
        }
        $paths = @(@($modeByPath.Keys) +
            ((Invoke-LoopGit @('ls-files', '--others', '--exclude-standard', '-z')) -split "`0") | Where-Object { $_ } | Sort-Object -Unique)
        $zero = '0' * $base.Length
        foreach ($path in $paths) {
            if (-not (Test-LoopCoveredPath $path)) { continue }
            $fullPath = Join-Path $Script:ROOT $path
            $blob = $zero
            $mode = '000000'
            $item = Get-Item -LiteralPath $fullPath -Force -ErrorAction SilentlyContinue
            if ($item -and $item.LinkType -eq 'SymbolicLink') {
                $blob = (Invoke-LoopGit @('hash-object', '--stdin') -InputText ([string]$item.LinkTarget)).Trim()
                $mode = '120000'
            } elseif ($item -and -not $item.PSIsContainer) {
                $blob = (Invoke-LoopGit @('hash-object', "--path=$path", '--', $path)).Trim()
                $mode = if ($modeByPath.ContainsKey($path)) { $modeByPath[$path] } else { '100644' }
                if (-not $modeByPath.ContainsKey($path) -and -not $IsWindows -and
                    (Invoke-LoopGit @('config', '--get', 'core.filemode')).Trim() -eq 'true') {
                    $permissions = [IO.File]::GetUnixFileMode($fullPath)
                    if ($permissions -band ([IO.UnixFileMode]::UserExecute -bor [IO.UnixFileMode]::GroupExecute -bor [IO.UnixFileMode]::OtherExecute)) {
                        $mode = '100755'
                    }
                }
            }
            $entries += [ordered]@{ path = $path; blob = $blob; mode = $mode }
        }
    }
    return @($entries | Sort-Object { $_.path })
}

function Get-LoopCoveredScope($State) {
    $snapshot = @(Get-LoopCoveredSnapshot)
    if ($snapshot.Count -gt 0 -and -not $State.PSObject.Properties['coveredBaseline']) {
        throw 'Covered baseline is missing; unknown dirty changes cannot be included in scoped approval.'
    }
    $baseline = if ($State.PSObject.Properties['coveredBaseline']) { @($State.coveredBaseline) } else { @() }
    return @($snapshot | Where-Object {
        $current = $_
        @($baseline | Where-Object { $_.path -ceq $current.path -and $_.blob -ceq $current.blob -and $_.mode -ceq $current.mode }).Count -eq 0
    })
}

function ConvertTo-LoopScopeJson($Scope) {
    return ConvertTo-Json -InputObject @($Scope | ForEach-Object { [ordered]@{ path = $_.path; blob = $_.blob; mode = $_.mode } } | Sort-Object { $_.path }) -Compress
}

function Invoke-LoopAdoptScope {
    $state = Read-JsonFile $Script:LOOP_STATE_FILE
    $consumed = $state -and $state.PSObject.Properties['loopConsumed'] -and [bool]$state.loopConsumed
    if (-not $state -or $state.active -ne $true -or $state.status -cne 'active' -or $consumed) {
        throw 'Scope adoption requires the current active, unconsumed loop.'
    }
    if ($state.PSObject.Properties['coveredBaseline'] -or (Get-LoopLatestReviewEntry $state)) {
        throw 'Scope adoption is only for legacy loops without a baseline or reviewer verdict; existing bindings cannot be replaced.'
    }
    if (-not (Test-Flag @('--include-existing-changes'))) {
        throw 'Explicit --include-existing-changes authorization is required to adopt the current task mutations.'
    }
    $evidencePath = Get-Flag @('-e', '--evidence') ''
    if (-not $evidencePath -or -not (Test-Path -LiteralPath $evidencePath -PathType Leaf)) {
        throw 'Scope adoption requires fresh --evidence documenting authorization and the task scope.'
    }
    if (-not (Test-LoopEvidenceFreshness -EvidencePath $evidencePath -State $state -ContextLabel 'loop adopt-scope')) { exit 1 }
    $evidenceHash = (Get-FileHash -LiteralPath $evidencePath -Algorithm SHA256).Hash
    $acceptedHashes = if ($state.PSObject.Properties['acceptedEvidenceHashes']) { @($state.acceptedEvidenceHashes) } else { @() }
    if ($acceptedHashes -contains $evidenceHash) { throw 'Scope adoption evidence was already accepted.' }
    $baselineHash = (Get-FileHash -LiteralPath (Get-CodeQualityBaselineFilePath) -Algorithm SHA256).Hash
    if ($baselineHash -cne $state.codeQualityBaselineSha256) { throw 'The original code-quality baseline binding is invalid.' }
    $head = (Invoke-LoopGit @('rev-parse', '--verify', 'HEAD')).Trim()
    $snapshot = @(Get-LoopCoveredSnapshot)
    Assert-LoopEngineeringStillCurrent $state
    $archiveDir = Join-Path (Get-LoopEvidenceRoot) 'scope-adoption'
    [void][IO.Directory]::CreateDirectory($archiveDir)
    $archivePath = Join-Path $archiveDir (([guid]::NewGuid().ToString('N')) + '-' + [IO.Path]::GetFileName($evidencePath))
    Copy-Item -LiteralPath $evidencePath -Destination $archivePath -ErrorAction Stop
    if ((Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash -cne $evidenceHash) {
        throw 'Scope adoption evidence changed while being archived; no state was changed.'
    }
    $state | Add-Member -NotePropertyName coveredBaseline -NotePropertyValue @()
    $state | Add-Member -NotePropertyName scopeAdoption -NotePropertyValue ([ordered]@{
        schemaVersion = 1; timestamp = Get-Timestamp; head = $head
        includesExistingChanges = $true; snapshot = $snapshot
        evidencePath = $archivePath; evidenceSha256 = $evidenceHash
    })
    $state | Add-Member -NotePropertyName acceptedEvidenceHashes -NotePropertyValue (@($acceptedHashes) + @($evidenceHash)) -Force
    Write-JsonFile $Script:LOOP_STATE_FILE $state
    Write-CliOutput "Scope adopted for $($snapshot.Count) current covered mutation(s). Existing iteration history and baseline digests were preserved; fresh review is still required."
}

function Invoke-LoopConsume {
    $acceptancePath = Join-Path (Get-LoopStateDirectory) 'loop-commit-acceptance.json'
    $acceptance = Read-JsonFile $acceptancePath
    if (-not $acceptance) { return }
    try {
        $stateHash = (Get-FileHash -LiteralPath $Script:LOOP_STATE_FILE -Algorithm SHA256).Hash
        $tree = (Invoke-LoopGit @('rev-parse', 'HEAD^{tree}')).Trim()
        if ($acceptance.stateSha256 -cne $stateHash -or $acceptance.tree -cne $tree) { throw 'Commit does not match accepted loop evidence.' }
        $state = Read-JsonFile $Script:LOOP_STATE_FILE
        if ($state.status -cne 'complete' -or $state.loopConsumed) { throw 'Loop evidence is not consumable.' }
        $state | Add-Member -NotePropertyName loopConsumed -NotePropertyValue $true -Force
        Write-JsonFile $Script:LOOP_STATE_FILE $state
    } catch {
        Write-CliOutput "BLOCK: $_"
        exit 1
    } finally { Remove-Item -LiteralPath $acceptancePath -Force -ErrorAction SilentlyContinue }
}

function Get-LoopStateLastTouchedUtc {
    param($State)

    if (-not $State) { return $null }

    foreach ($propertyName in @('lastIterationAt', 'startedAt')) {
        if (-not ($State.PSObject.Properties.Name -contains $propertyName)) { continue }
        $rawValue = $State.$propertyName
        if (-not $rawValue) { continue }

        try {
            # ConvertFrom-Json materializes ISO-8601 'Z' timestamps as [datetime] with
            # Kind=Utc. Casting those back to [string] drops the UTC designator, and
            # re-parsing an offset-less string reinterprets it as local time -- which
            # inflates the computed age by the local UTC offset and permanently trips
            # the stuck threshold east of UTC+1:30.
            if ($rawValue -is [datetime]) {
                $parsedDate = [datetime]$rawValue
                if ($parsedDate.Kind -eq [System.DateTimeKind]::Unspecified) {
                    $parsedDate = [datetime]::SpecifyKind($parsedDate, [System.DateTimeKind]::Utc)
                }
                return ([datetimeoffset]$parsedDate).ToUniversalTime()
            }

            return ([datetimeoffset]::Parse(
                [string]$rawValue,
                [cultureinfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::RoundtripKind)).ToUniversalTime()
        } catch {
            continue
        }
    }

    return $null
}

function Get-LoopStateStaleReason {
    param(
        $State,
        [Nullable[int]]$ExpectedIssue = $null
    )

    if (-not $State) { return $null }

    if ($ExpectedIssue -and ($State.PSObject.Properties.Name -contains 'issueNumber') -and $State.issueNumber) {
        try {
            if ([int]$State.issueNumber -ne [int]$ExpectedIssue) {
                return "loop belongs to issue #$($State.issueNumber), not #$ExpectedIssue"
            }
        } catch {
            return 'loop issue number is invalid'
        }
    }

    $lastTouched = Get-LoopStateLastTouchedUtc $State
    if (-not $lastTouched) {
        return 'loop timestamp is missing or invalid'
    }

    $ageHours = ([datetimeoffset]::UtcNow - $lastTouched).TotalHours
    $isActive = ($State.PSObject.Properties.Name -contains 'active') -and $State.active -eq $true
    if (-not $isActive -and $ageHours -ge $Script:LOOP_STALE_AFTER_HOURS) {
        return ('loop last updated {0:N1} hours ago' -f $ageHours)
    }

    return $null
}

function Get-LoopTaskClass {
    param($State)

    if (-not $State) { return 'standard' }

    $explicitTaskClass = ''
    if ($State.PSObject.Properties.Name -contains 'taskClass' -and $State.taskClass) {
        $explicitTaskClass = ([string]$State.taskClass).Trim().ToLowerInvariant()
    }

    if ($explicitTaskClass -eq 'high-risk')         { return 'high-risk' }

    $fingerprint = @(
        if ($State.PSObject.Properties.Name -contains 'taskType') { [string]$State.taskType } else { '' }
        if ($State.PSObject.Properties.Name -contains 'prompt') { [string]$State.prompt } else { '' }
        if ($State.PSObject.Properties.Name -contains 'completionCriteria') { [string]$State.completionCriteria } else { '' }
    ) -join "`n"
    $normalized = $fingerprint.ToLowerInvariant()

    if ($normalized -match '\b(secur(?:ity|e|ed|ing)?|auth(?:entication|enticate(?:d|s)?|enticating|orization|orize(?:d|s)?|orizing)?|credential(?:s)?|password(?:s)?|passphrase(?:s)?|secret(?:s)?|jwt|oauth|oidc|api[- ]?key(?:s)?|cryptograph(?:y|ic|ically)?|encrypt(?:s|ed|ing|ion)?|decrypt(?:s|ed|ing|ion)?|cipher(?:s)?|payment(?:s)?|billing|financial|migrat(?:e|es|ed|ing|ion|ions)|database schema|production|releas(?:e|es|ed|ing)?|deploy(?:s|ed|ing|ment|ments)?|rollback(?:s)?|infrastructure|rbac|permission(?:s)?|compliance|privacy|pii|breaking change|hotfix(?:es)?)\b|\bsession[- ]?(handling|management|token|cookie|auth(?:entication|orization)?)\b') {
        return 'high-risk'
    }

    if ($explicitTaskClass -eq 'complex-delivery') { return 'complex-delivery' }
    if ($explicitTaskClass -eq 'standard')          { return 'standard' }
    if ($explicitTaskClass -eq 'auto-fix-review')   { return 'auto-fix-review' }
    if ($explicitTaskClass -eq 'agent-x')           { return 'agent-x' }

    # Role field (set via --role on loop start) takes precedence over keyword
    # detection so an explicit role always wins over text-matching heuristics.
    if ($State.PSObject.Properties.Name -contains 'role' -and $State.role) {
        switch -Regex (([string]$State.role).Trim().ToLowerInvariant()) {
            '^(auto-fix-reviewer|auto-fix|reviewer-auto)$' { return 'auto-fix-review' }
            '^(autonomous|frontier|frontier-auto|frontier orchestration fde|frontier e2e sdlc)$' { return 'agent-x' }
            '^(engineer|implementation)$'                  { return 'complex-delivery' }
        }
    }

    # Auto-fix and agent-x checks before the generic 'review' keyword so a prompt
    # like 'Review code and apply safe fixes' resolves to auto-fix-review, not standard.
    if ($normalized -match '\b(auto-fix|auto fix|apply safe fix|apply.*fixes|reviewer.*fix|fix.*review)\b') {
        return 'auto-fix-review'
    }

    if ($normalized -match '\b(autonomous|orchestrat|classify.*route)\b') {
        return 'agent-x'
    }

    if ($normalized -match '\b(bug|hotfix|regression|prd|product requirement|tech spec|technical spec|specification|adr|architecture doc|review|brainstorm|clarification|docs|documentation)\b') {
        return 'standard'
    }

    if ($normalized -match '\b(implement|implementation|build|create|ship|refactor|feature|endpoint|component|screen|prototype|wireframe|ux|ui|frontend|backend|model|training|data science|evaluation pipeline|notebook|agent|workflow|all_tests_passing|coverage)\b') {
        return 'complex-delivery'
    }

    return 'standard'
}

function Get-LoopDefaultMinIterations {
    param($State)

    if (-not $State) { return 0 }
    $defaultMin = switch (Get-LoopTaskClass $State) {
        'high-risk'        { $Script:LOOP_HIGH_RISK_MIN_ITERATIONS }
        'complex-delivery' { $Script:LOOP_COMPLEX_MIN_ITERATIONS  }
        'auto-fix-review'  { $Script:LOOP_AUTO_FIX_MIN_ITERATIONS  }
        'agent-x'          { $Script:LOOP_FRONTIER_MIN_ITERATIONS   }
        default            { $Script:LOOP_STANDARD_MIN_ITERATIONS  }
    }

    return $defaultMin
}

function Get-LoopEffectiveMinIterations {
    param($State)

    if (-not $State) { return 0 }
    $defaultMin = Get-LoopDefaultMinIterations $State
    $storedMin = 0
    if ($State.PSObject.Properties.Name -contains 'minIterations' -and $State.minIterations) {
        try { $storedMin = [int]$State.minIterations } catch { $storedMin = 0 }
    }
    return [Math]::Max($storedMin, $defaultMin)
}

<#
.SYNOPSIS
  Return the structured reviewer record on a history entry, or $null.

.DESCRIPTION
  A reviewer pass recorded with --verdict carries machine-checkable evidence
  (verdict plus HIGH/MEDIUM/LOW counts) rather than a free-text claim that the
  review happened. A summary alone cannot prove a reviewer ever ran.
#>
function Get-LoopReviewRecord {
    param($HistoryEntry)

    if (-not $HistoryEntry) { return $null }
    if (-not ($HistoryEntry.PSObject.Properties.Name -contains 'review')) { return $null }
    $review = $HistoryEntry.review
    if (-not $review) { return $null }
    if (-not ($review.PSObject.Properties.Name -contains 'verdict')) { return $null }
    if ([string]::IsNullOrWhiteSpace([string]$review.verdict)) { return $null }
    return $review
}

<#
.SYNOPSIS
  True when a history entry is the record 'loop complete' appends, rather than a
  work entry.

.DESCRIPTION
  Keyed on an explicit 'kind' marker, NOT on status: the agentic runner writes
  status='complete' for genuine work, so a status-based test would silently skip
  post-approval work and defeat the approval binding.
#>
function Test-LoopCompletionEntry {
    param($HistoryEntry)

    if (-not $HistoryEntry) { return $false }
    if (-not ($HistoryEntry.PSObject.Properties.Name -contains 'kind')) { return $false }
    return ([string]$HistoryEntry.kind -ceq 'completion')
}

<#
.SYNOPSIS
  Return the most recent history entry carrying a structured reviewer record.
#>
function Get-LoopLatestReviewEntry {
    param($State)

    if (-not $State -or -not ($State.PSObject.Properties.Name -contains 'history')) { return $null }
    $latest = $null
    foreach ($historyEntry in @($State.history)) {
        if (Get-LoopReviewRecord $historyEntry) { $latest = $historyEntry }
    }
    return $latest
}
