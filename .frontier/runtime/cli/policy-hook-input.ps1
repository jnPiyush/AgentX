# Frontier CLI module 'policy-hook-input': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

# ---------------------------------------------------------------------------
# POLICY-HOOK: Copilot lifecycle policy bridge
# ---------------------------------------------------------------------------

function Get-HookInputValue($InputObject, [string]$Name) {
    if (-not $InputObject) { return $null }
    $property = $InputObject.PSObject.Properties[$Name]
    if ($property) { return $property.Value }
    return $null
}

function Write-HookResponse([string]$Message, [string]$AdditionalContext = '') {
    $response = [ordered]@{
        continue = $true
        systemMessage = $Message
    }
    if ($AdditionalContext) {
        $response.hookSpecificOutput = @{
            hookEventName = 'SessionStart'
            additionalContext = $AdditionalContext
        }
    }
    [Console]::Out.WriteLine(($response | ConvertTo-Json -Depth 5 -Compress))
}

function Get-RepositorySessionContext($HookInput) {
    # Session startup never runs discovery inline: it reads the small primer, schedules a
    # detached refresh when stale, and injects at most once per session and graph version.
    if (-not (Test-Path -LiteralPath $Script:CONFIG_FILE -PathType Leaf)) { return '' }
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'repository/context.ps1')
    $state = Get-FrontierRepositoryPrimer $Script:ROOT
    $scheduled = $false
    try { $scheduled = Start-FrontierRepositoryContextRefresh -WorkspaceRoot $Script:ROOT -State $state }
    catch { [Console]::Error.WriteLine("[frontier-context] Background refresh not started: $($_.Exception.Message)") }
    $context = Format-FrontierRepositoryPrimer $state $scheduled
    $fingerprint = if ($null -ne $state.primer) { [string]$state.primer['fingerprint'] } else { 'pending' }
    $session = [string](Get-HookInputValue $HookInput 'session_id')
    if (-not $session) { $session = [string](Get-HookInputValue $HookInput 'sessionId') }
    $source = [string](Get-HookInputValue $HookInput 'source')
    $resetContext = $source -in @('resume', 'compact', 'clear')
    if (-not $session -or -not $state.directory) { return $context }

    $claimPath = Join-Path $state.directory 'session-context.json'
    $claimItem = Get-Item -LiteralPath $claimPath -Force -ErrorAction SilentlyContinue
    if ($claimItem -and ($claimItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Repository context session record must not be a symbolic link.'
    }
    $key = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($session)))
    return Invoke-WithJsonLock -jsonPath $claimPath -agent 'repository-context' -fn {
        $record = if (Test-Path -LiteralPath $claimPath) {
            Get-Content -LiteralPath $claimPath -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable -Depth 5
        } else { @{ schemaVersion = 1; sessions = @{} } }
        if ($record -isnot [System.Collections.IDictionary] -or $record['schemaVersion'] -ne 1 -or $record['sessions'] -isnot [System.Collections.IDictionary]) {
            throw 'Invalid repository context session record; existing data was preserved.'
        }
        $claims = $record['sessions']
        if (-not $resetContext -and $claims.Contains($key) -and $claims[$key].fingerprint -eq $fingerprint) { return '' }
        $claims[$key] = @{ fingerprint = $fingerprint; at = [DateTime]::UtcNow.ToString('o') }
        if ($claims.Count -gt 64) {
            foreach ($old in @($claims.Keys | Sort-Object { [datetime]$claims[$_].at } | Select-Object -First ($claims.Count - 64))) {
                [void]$claims.Remove($old)
            }
        }
        $temporary = "$claimPath.$([guid]::NewGuid().ToString('N')).tmp"
        try {
            Write-JsonFile $temporary $record
            [IO.File]::Move($temporary, $claimPath, $true)
        } finally {
            if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
        }
        return $context
    }
}

function Invoke-RepositoryContextCmd {
    $valueFlags = @('-q', '--query', '--query64', '-a', '--agent', '--max-chars', '--tokens', '--detail', '--hops', '--subsystem', '--subsystem64')
    $switchFlags = @('--hook', '--start-refresh', '--refresh', '--sync', '--json')
    for ($index = 0; $index -lt $Script:SubArgs.Count; $index++) {
        $flag = [string]$Script:SubArgs[$index]
        if ($flag -in $valueFlags) {
            if (++$index -ge $Script:SubArgs.Count) { throw "Missing value for $flag." }
            if ($flag -in @('--max-chars', '--tokens', '--hops')) {
                $integer = 0
                if (-not [int]::TryParse([string]$Script:SubArgs[$index], [ref]$integer)) { throw "$flag requires an integer." }
            }
        } elseif ($flag -notin $switchFlags) { throw "Unsupported repository context argument '$flag'." }
    }
    if (Test-Flag @('--hook')) {
        $hookInput = [Console]::In.ReadToEnd() | ConvertFrom-Json -Depth 10
        if ($hookInput -isnot [PSCustomObject]) { throw 'Repository-context hooks require a JSON object on stdin.' }
        $context = Get-RepositorySessionContext $hookInput
        if (Get-HookInputValue $hookInput 'hook_event_name') {
            Write-HookResponse -Message '' -AdditionalContext $context
        } else {
            [Console]::Out.WriteLine((@{ additionalContext = $context } | ConvertTo-Json -Compress))
        }
        return
    }
    if (-not (Test-Path -LiteralPath $Script:CONFIG_FILE -PathType Leaf)) {
        throw "Repository context is a Frontier workspace capability; $Script:ROOT is not initialized. Run 'Frontier: Initialize Local Runtime' or the Frontier workspace installer first."
    }
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'repository/context.ps1')
    if (Test-Flag @('--start-refresh')) {
        $scheduled = Start-FrontierRepositoryContextRefresh -WorkspaceRoot $Script:ROOT -Force
        if ($Script:JsonOutput) { [Console]::Out.WriteLine((@{ scheduled = $scheduled } | ConvertTo-Json -Compress)) }
        else { Write-CliOutput $(if ($scheduled) { 'Repository context refresh started in the background.' } else { 'Repository context refresh was not started.' }) }
        return
    }
    $query = Get-DecodedFlag @('-q', '--query') @('--query64') ''
    $agent = Get-Flag @('-a', '--agent') ''
    $tokenBudget = Get-Flag @('--tokens') ''
    $maxChars = [int](Get-Flag @('--max-chars') $(if ($tokenBudget) { '16000' } else { '4000' }))
    $contextParameters = @{
        WorkspaceRoot = $Script:ROOT; Query = $query; Agent = $agent; MaxChars = $maxChars
        Detail = Get-Flag @('--detail') 'map'
        GraphHops = [int](Get-Flag @('--hops') '1')
        Subsystem = Get-DecodedFlag @('--subsystem') @('--subsystem64') ''
    }
    if ($tokenBudget) { $contextParameters.TokenBudget = [int]$tokenBudget }
    $refresh = Test-Flag @('--refresh')
    if ($refresh -or (Test-Flag @('--sync'))) {
        $packet = Get-FrontierRepositoryContext @contextParameters -Refresh:$refresh
    } else {
        # Default reads never block on discovery; a debounced background worker keeps the graph current.
        $packet = Get-FrontierRepositoryContext @contextParameters -Cached
        $state = Get-FrontierRepositoryPrimer $Script:ROOT
        $scheduled = $false
        try { if ($packet.status -ne 'incompatible') { $scheduled = Start-FrontierRepositoryContextRefresh -WorkspaceRoot $Script:ROOT -State $state -Stale:($packet.status -eq 'stale') } }
        catch { [Console]::Error.WriteLine("[frontier-context] Background refresh not started: $($_.Exception.Message)") }
        $packet | Add-Member -NotePropertyName refreshScheduled -NotePropertyValue $scheduled
        $checkedAt = if ($null -ne $state.primer) { (ConvertTo-FrontierRepositoryUtc $state.primer['checkedAt']).ToString('o') } else { $null }
        $packet | Add-Member -NotePropertyName checkedAt -NotePropertyValue $checkedAt
        if ($packet.status -eq 'missing') {
            Set-FrontierRepositoryRefreshNotice -Packet $packet -State $state -Scheduled $scheduled -MaxChars $maxChars
        }
    }
    if ($Script:JsonOutput) {
        [Console]::Out.WriteLine(($packet | ConvertTo-Json -Depth 8 -Compress))
    } else {
        Write-CliOutput $packet.context
    }
}

function Invoke-ContextParsersCmd {
    . (Join-Path $Script:INSTALL_RUNTIME_DIR 'repository/symbols.ps1')
    $action = if ($Script:SubArgs.Count) { $Script:SubArgs[0] } else { 'status' }
    if (@($Script:SubArgs | Where-Object { $_ -ne '--json' }).Count -gt 1) {
        throw 'Usage: frontier context-parsers status|restore'
    }
    if ($action -notin @('status', 'restore')) { throw 'Usage: frontier context-parsers status|restore' }
    if ($action -eq 'restore') {
        $npm = Get-Command npm -ErrorAction Stop
        & $npm.Source ci --prefix (Join-Path $Script:INSTALL_RUNTIME_DIR 'repository/parser') --ignore-scripts --omit=dev --no-fund
        if ($LASTEXITCODE -ne 0) { throw 'Managed graph parser restore failed; no parser capability is assumed.' }
    }
    $capabilities = Get-FrontierRepositoryParserCapabilities $Script:ROOT
    [Console]::Out.WriteLine(($capabilities | ConvertTo-Json -Depth 6 -Compress))
}

function Stop-HookToolCall([string]$Message) {
    [Console]::Error.WriteLine($Message)
    exit 2
}

function Test-WildcardPathPrefixMatch([string]$Pattern, [string]$Target) {
    $patternSegments = @(($Pattern.Replace('\', '/') -split '/') | Where-Object { $_ })
    $targetSegments = @(($Target.Replace('\', '/') -split '/') | Where-Object { $_ })
    if ($patternSegments.Count -gt $targetSegments.Count) { return $false }
    for ($index = 0; $index -lt $patternSegments.Count; $index++) {
        try {
            $wildcard = [WildcardPattern]::new($patternSegments[$index], [Management.Automation.WildcardOptions]::IgnoreCase)
        } catch {
            return $true
        }
        if (-not $wildcard.IsMatch($targetSegments[$index])) { return $false }
    }
    return $true
}

function ConvertTo-HookPathCandidate([string]$Candidate) {
    if (-not $Candidate) { return $null }
    $normalized = $Candidate.Trim()
    $normalized = [regex]::Replace($normalized, '`(.)', '$1')
    $normalized = $normalized -replace '(?i)^(?:Microsoft\.PowerShell\.Core\\)?FileSystem::', ''
    $canonicalRoot = [IO.Path]::GetFullPath($Script:ROOT).TrimEnd('\', '/')
    foreach ($workspaceToken in @('${env:FRONTIER_WORKSPACE_ROOT}', '$env:FRONTIER_WORKSPACE_ROOT', '${PWD}', '$PWD')) {
        $normalized = $normalized.Replace($workspaceToken, $canonicalRoot, [StringComparison]::OrdinalIgnoreCase)
    }
    if ($normalized -match '\$' -and $normalized -match '(?i)(?:^|[\\/])\.frontier(?:[\\/]|$)') {
        throw 'Protected-state path contains an unsupported dynamic expression.'
    }
    if ($normalized -match '\[' -and $normalized -notmatch '\]') {
        if ($normalized -match '(?i)(?:^|[\\/])\.frontier(?:[\\/]|$)') {
            throw 'Protected-state path contains an invalid wildcard expression.'
        }
    }
    return $normalized
}

function Resolve-HookPathComponents([string]$Path) {
    $fullPath = [IO.Path]::GetFullPath($Path)
    $pathRoot = [IO.Path]::GetPathRoot($fullPath)
    $segments = @(($fullPath.Substring($pathRoot.Length) -split '[\\/]') | Where-Object { $_ })
    $currentPath = $pathRoot
    for ($index = 0; $index -lt $segments.Count; $index++) {
        $segment = $segments[$index]
        if ([WildcardPattern]::ContainsWildcardCharacters($segment)) {
            for ($remaining = $index; $remaining -lt $segments.Count; $remaining++) {
                $currentPath = Join-Path $currentPath $segments[$remaining]
            }
            return $currentPath
        }
        $nextPath = Join-Path $currentPath $segment
        $item = Get-Item -LiteralPath $nextPath -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            $target = $item.ResolveLinkTarget($true)
            if (-not $target) { throw "Cannot resolve reparse point: $nextPath" }
            $currentPath = $target.FullName
        } else {
            $currentPath = $nextPath
        }
    }
    return $currentPath
}

function Get-StructuredHookPathCandidates($InputObject) {
    $pathCandidates = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    if (-not $InputObject) { return @() }
    $pendingValues = [Collections.Generic.Stack[object]]::new()
    $pendingValues.Push($InputObject)
    while ($pendingValues.Count -gt 0) {
        $value = $pendingValues.Pop()
        if ($null -eq $value -or $value -is [string]) { continue }
        if ($value -is [Collections.IEnumerable] -and $value -isnot [Management.Automation.PSCustomObject]) {
            foreach ($item in $value) { $pendingValues.Push($item) }
            continue
        }
        foreach ($property in $value.PSObject.Properties) {
            $propertyName = $property.Name.ToLowerInvariant()
            if ($property.Value -is [string] -and $propertyName -in @('path', 'filepath', 'file_path', 'source', 'target', 'destination', 'oldpath', 'newpath')) {
                [void]$pathCandidates.Add([string]$property.Value)
            } elseif ($property.Value -is [string] -and $propertyName -in @('input', 'patch')) {
                foreach ($match in [regex]::Matches($property.Value, '(?m)^\*\*\* (?:Add|Update|Delete) File: (.+)\r?$|^\*\*\* Move to: (.+)\r?$')) {
                    [void]$pathCandidates.Add(($match.Groups[1].Value + $match.Groups[2].Value).Trim())
                }
            } else {
                $pendingValues.Push($property.Value)
            }
        }
    }
    return @($pathCandidates)
}

function ConvertFrom-HookPathExpression($Expression) {
    if ($Expression -is [Management.Automation.Language.StringConstantExpressionAst]) {
        return [PSCustomObject]@{ Safe = $true; Value = [string]$Expression.Value }
    }
    if ($Expression -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
        foreach ($nestedExpression in @($Expression.NestedExpressions)) {
            if ($nestedExpression -isnot [Management.Automation.Language.VariableExpressionAst]) {
                return [PSCustomObject]@{ Safe = $false; Value = $null }
            }
            if ([string]$nestedExpression.VariablePath.UserPath -notin @('PWD', 'env:FRONTIER_WORKSPACE_ROOT')) {
                return [PSCustomObject]@{ Safe = $false; Value = $null }
            }
        }
        return [PSCustomObject]@{ Safe = $true; Value = (ConvertTo-HookPathCandidate $Expression.Extent.Text.Trim('"', "'")) }
    }
    if ($Expression -is [Management.Automation.Language.VariableExpressionAst] -and [string]$Expression.VariablePath.UserPath -in @('PWD', 'env:FRONTIER_WORKSPACE_ROOT')) {
        return [PSCustomObject]@{ Safe = $true; Value = [IO.Path]::GetFullPath($Script:ROOT) }
    }
    return [PSCustomObject]@{ Safe = $false; Value = $null }
}

function Add-OpaqueHookPathCandidates($CommandAst, [Collections.Generic.List[string]]$PathCandidates) {
    foreach ($element in @($CommandAst.CommandElements | Select-Object -Skip 1)) {
        $unsupportedDynamic = @($element.FindAll({
            param($node)
            ($node -is [Management.Automation.Language.VariableExpressionAst] -and
                [string]$node.VariablePath.UserPath -notin @('PWD', 'env:FRONTIER_WORKSPACE_ROOT')) -or
            $node -is [Management.Automation.Language.SubExpressionAst]
        }, $true)).Count -gt 0
        if ($unsupportedDynamic) { return $false }

        $resolved = ConvertFrom-HookPathExpression $element
        $values = [Collections.Generic.List[string]]::new()
        if ($resolved.Safe) {
            $values.Add([string]$resolved.Value)
        } elseif ($element -is [Management.Automation.Language.StringConstantExpressionAst]) {
            $values.Add([string]$element.Value)
        } else {
            $values.Add([string]$element.Extent.Text)
        }
        foreach ($value in @($values)) {
            if (-not $value) { continue }
            $trimmed = $value.Trim().Trim('"', "'")
            $optionValue = [regex]::Match($trimmed, '^(?:--?|/)[^:=\s]+[:=](.+)$')
            if ($optionValue.Success) {
                $PathCandidates.Add($optionValue.Groups[1].Value.Trim().Trim('"', "'"))
            } elseif ($trimmed -and -not $trimmed.StartsWith('-')) {
                $PathCandidates.Add($trimmed)
            }
            foreach ($match in [regex]::Matches($value, '["'']([^"'']+)["'']')) {
                $PathCandidates.Add([string]$match.Groups[1].Value)
            }
        }
    }
    return $true
}

function Test-TrustedFrontierCommand {
    param(
        [string]$Command,
        [ValidateSet('loop-start', 'repository-context', 'cursor-read')][string]$Operation = 'loop-start'
    )
    $tokens = $null
    $parseErrors = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($Command, [ref]$tokens, [ref]$parseErrors)
    if (@($parseErrors).Count -gt 0) { return $false }
    if ($ast.BeginBlock -or $ast.ProcessBlock -or -not $ast.EndBlock -or $ast.EndBlock.Statements.Count -ne 1) { return $false }
    $statement = $ast.EndBlock.Statements[0]
    if ($statement -isnot [Management.Automation.Language.PipelineAst] -or $statement.PipelineElements.Count -ne 1) { return $false }
    $commands = @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true))
    if ($commands.Count -ne 1 -or @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FileRedirectionAst] }, $true)).Count -gt 0) {
        return $false
    }
    $commandAst = $commands[0]
    foreach ($element in $commandAst.CommandElements) {
        if ($element -is [Management.Automation.Language.StringConstantExpressionAst]) { continue }
        if ($element -is [Management.Automation.Language.ConstantExpressionAst] -and $element.Value -is [ValueType]) { continue }
        if ($element -is [Management.Automation.Language.CommandParameterAst] -and $null -eq $element.Argument) { continue }
        return $false
    }
    if (@($commandAst.CommandElements | Where-Object {
        @($_.FindAll({
            param($node)
            $node -is [Management.Automation.Language.VariableExpressionAst] -or
            $node -is [Management.Automation.Language.SubExpressionAst]
        }, $true)).Count -gt 0
    }).Count -gt 0) { return $false }

    $elements = @($commandAst.CommandElements | ForEach-Object {
        if ($_ -is [Management.Automation.Language.StringConstantExpressionAst]) { [string]$_.Value }
        else { [string]$_.Extent.Text.Trim('"', "'") }
    })
    $commandName = [string]$commandAst.GetCommandName()
    $launcherIndex = 0
    if (($commandName -split '[\\/]')[-1] -match '(?i)^pwsh(?:\.exe)?$') {
        $wrapper = Get-Command -Name $commandName -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $wrapper -or $wrapper.CommandType -ne [Management.Automation.CommandTypes]::Application) { return $false }
        $wrapperFile = Get-Item -LiteralPath $wrapper.Source -Force
        if ($wrapperFile.Attributes -band [IO.FileAttributes]::ReparsePoint) { $wrapperFile = $wrapperFile.ResolveLinkTarget($true) }
        $expectedWrapper = Join-Path $PSHOME $(if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' })
        $wrapperComparison = if ($IsWindows) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
        if (-not $wrapperFile.FullName.Equals([IO.Path]::GetFullPath($expectedWrapper), $wrapperComparison)) { return $false }
        $fileIndexes = @(for ($index = 1; $index -lt $elements.Count; $index++) {
            if ($elements[$index] -match '(?i)^-File$') { $index }
        })
        if ($fileIndexes.Count -ne 1) { return $false }
        $fileIndex = $fileIndexes[0]
        if ($fileIndex -lt 0 -or $fileIndex + 2 -ge $elements.Count) { return $false }
        $safeWrapperSwitches = @('-NoProfile', '-NonInteractive', '-NoLogo')
        if ($fileIndex -gt 1 -and @($elements[1..($fileIndex - 1)] | Where-Object { $_ -notin $safeWrapperSwitches }).Count -gt 0) { return $false }
        $launcherIndex = $fileIndex + 1
    }
    $argumentCount = if ($Operation -in @('loop-start', 'cursor-read')) { 2 } else { 1 }
    if ($launcherIndex + $argumentCount -ge $elements.Count) { return $false }
    try {
        $launcher = if ([IO.Path]::IsPathRooted($elements[$launcherIndex])) {
            [IO.Path]::GetFullPath($elements[$launcherIndex])
        } else {
            [IO.Path]::GetFullPath((Join-Path $Script:ROOT $elements[$launcherIndex]))
        }
        $trustedLaunchers = @(
            [IO.Path]::GetFullPath((Join-Path $Script:ROOT '.frontier/runtime/frontier.ps1'))
        )
    } catch {
        return $false
    }
    $comparison = if ($IsWindows) { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    if (@($trustedLaunchers | Where-Object { $launcher.Equals($_, $comparison) }).Count -eq 0) { return $false }
    if ($Operation -eq 'repository-context') { return $elements[$launcherIndex + 1] -ceq 'context' }
    if ($Operation -eq 'cursor-read') {
        if ($elements[$launcherIndex + 1] -cne 'cursor') { return $false }
        return ($elements.Count -eq $launcherIndex + 4 -and $elements[$launcherIndex + 2] -ceq 'read') -or
            ($elements.Count -eq $launcherIndex + 3 -and $elements[$launcherIndex + 2] -cin @('status', 'runtime'))
    }
    return $elements[$launcherIndex + 1] -ceq 'loop' -and $elements[$launcherIndex + 2] -ceq 'start'
}
