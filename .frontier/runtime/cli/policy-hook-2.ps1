# Frontier CLI module 'policy-hook-2': function definitions only, dot-sourced in a fixed order by frontier-cli.ps1.

function Get-TerminalHookPathAnalysis([string]$Command) {
    $tokens = $null
    $parseErrors = $null
    $ast = [Management.Automation.Language.Parser]::ParseInput($Command, [ref]$tokens, [ref]$parseErrors)
    if (@($parseErrors).Count -gt 0) { return [PSCustomObject]@{ Safe = $false; Candidates = @() } }
    $commandAliases = @{
        'cat' = 'Get-Content'; 'type' = 'Get-Content'; 'gc' = 'Get-Content'
        'sc' = 'Set-Content'; 'ac' = 'Add-Content'; 'clc' = 'Clear-Content'
        'rm' = 'Remove-Item'; 'del' = 'Remove-Item'; 'erase' = 'Remove-Item'; 'rd' = 'Remove-Item'; 'ri' = 'Remove-Item'; 'rmdir' = 'Remove-Item'
        'cp' = 'Copy-Item'; 'copy' = 'Copy-Item'; 'cpi' = 'Copy-Item'
        'mv' = 'Move-Item'; 'move' = 'Move-Item'; 'mi' = 'Move-Item'
        'ren' = 'Rename-Item'; 'rni' = 'Rename-Item'; 'ni' = 'New-Item'
    }
    $trustedCommands = @('Get-Content', 'Set-Content', 'Add-Content', 'Clear-Content', 'Remove-Item', 'Out-File', 'Move-Item', 'Copy-Item', 'Rename-Item', 'New-Item')
    $pathParameters = @('path', 'literalpath', 'filepath', 'destination', 'newname')
    $resolvedMutation = $true
    $pathCandidates = [Collections.Generic.List[string]]::new()
    foreach ($redirection in @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.FileRedirectionAst] }, $true))) {
        $resolved = ConvertFrom-HookPathExpression $redirection.Location
        if (-not $resolved.Safe) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
        $pathCandidates.Add([string]$resolved.Value)
    }
    foreach ($commandAst in @($ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true))) {
        $commandName = [string]$commandAst.GetCommandName()
        if (-not $commandName) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
        if ($commandName -match '(?i)^cmd(?:\.exe)?/(?:c|k)') {
            return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) }
        }
        $commandLeaf = ($commandName -split '[\\/]')[-1]
        $canonicalName = if ($commandAliases.ContainsKey($commandLeaf.ToLowerInvariant())) { $commandAliases[$commandLeaf.ToLowerInvariant()] } else { $commandLeaf }
        if ($canonicalName -notin $trustedCommands) {
            $resolvedMutation = $false
            $arguments = (@($commandAst.CommandElements | Select-Object -Skip 1 | ForEach-Object { $_.Extent.Text }) -join ' ')
            $opaqueRuntimeExecution = switch -Regex ($commandLeaf.ToLowerInvariant()) {
                '^(node|node\.exe|python|python3|py|python\.exe|python3\.exe|py\.exe)$' { $arguments -notmatch '^\s*--version\s*$'; break }
                '^(pwsh|powershell|pwsh\.exe|powershell\.exe)$' { $arguments -notmatch '^\s*--version\s*$'; break }
                '^(bash|sh)$' { $true; break }
                '^(iex|invoke-expression|invoke-command|start-process|npx|npx\.cmd|perl|ruby|wsl|wsl\.exe)$' { $true; break }
                '^cmd(?:\.exe)?$' { $arguments -match '(?i)(^|\s)/(?:c|k)'; break }
                '^dotnet(?:\.exe)?$' { $arguments -notmatch '^\s*--version\s*$'; break }
                default { $false }
            }
            if ($opaqueRuntimeExecution) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
            if (-not (Add-OpaqueHookPathCandidates $commandAst $pathCandidates)) {
                return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) }
            }
            continue
        }
        $trustedCommand = Get-Command "Microsoft.PowerShell.Management\$canonicalName" -CommandType Cmdlet -ErrorAction SilentlyContinue
        if (-not $trustedCommand) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
        $metadata = [Management.Automation.CommandMetadata]::new($trustedCommand)
        $parameters = @($metadata.Parameters.Values)
        $boundPathCount = 0
        $elements = @($commandAst.CommandElements)
        $positionalIndex = 0
        for ($index = 1; $index -lt $elements.Count; $index++) {
            $element = $elements[$index]
            if ($element -is [Management.Automation.Language.CommandParameterAst]) {
                $parameterToken = $element.ParameterName
                $parameterMatches = @($parameters | Where-Object {
                    $_.Name.StartsWith($parameterToken, [StringComparison]::OrdinalIgnoreCase) -or
                    @($_.Aliases | Where-Object { $_.StartsWith($parameterToken, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
                } | Sort-Object Name -Unique)
                if ($parameterMatches.Count -ne 1) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
                $parameter = $parameterMatches[0]
                $argument = $element.Argument
                $isSwitch = $parameter.ParameterType -eq [Management.Automation.SwitchParameter]
                if (-not $argument -and -not $isSwitch -and $index + 1 -lt $elements.Count -and $elements[$index + 1] -isnot [Management.Automation.Language.CommandParameterAst]) {
                    $index++
                    $argument = $elements[$index]
                }
                if ($parameter.Name.ToLowerInvariant() -in $pathParameters) {
                    if (-not $argument) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
                    $resolved = ConvertFrom-HookPathExpression $argument
                    if (-not $resolved.Safe) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
                    $pathCandidates.Add([string]$resolved.Value)
                    $boundPathCount++
                }
                continue
            }
            $positionMatches = @($parameters | Where-Object {
                @($_.Attributes | Where-Object { $_ -is [Management.Automation.ParameterAttribute] -and $_.Position -eq $positionalIndex }).Count -gt 0
            } | Sort-Object Name -Unique)
            if ($positionMatches.Count -ne 1) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
            $positionParameter = $positionMatches[0]
            if ($positionParameter.Name.ToLowerInvariant() -in $pathParameters) {
                $resolved = ConvertFrom-HookPathExpression $element
                if (-not $resolved.Safe) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
                $pathCandidates.Add([string]$resolved.Value)
                $boundPathCount++
            }
            $positionalIndex++
        }
        if ($boundPathCount -eq 0) { return [PSCustomObject]@{ Safe = $false; Candidates = @($pathCandidates) } }
    }
    return [PSCustomObject]@{ Safe = $true; Candidates = @($pathCandidates); ResolvedMutation = $resolvedMutation }
}

function Test-HookScopeRequiresLoop([string[]]$Paths) {
    if (@($Paths).Count -eq 0) { return $true }
    foreach ($path in $Paths) {
        try {
            $candidate = ConvertTo-HookPathCandidate $path
            if (-not $candidate -or $candidate -match '\$') { return $true }
            $absolute = if ([IO.Path]::IsPathRooted($candidate)) { $candidate } else { Join-Path $Script:ROOT $candidate }
            $resolved = Resolve-HookPathComponents $absolute
            if ((Test-Path -LiteralPath $resolved -PathType Leaf) -and
                (Get-Item -LiteralPath $resolved -Force).LinkType -eq 'HardLink') { return $true }
            $relative = [IO.Path]::GetRelativePath($Script:ROOT, [IO.Path]::GetFullPath($resolved))
            if (Test-LoopCoveredPath $relative) { return $true }
            if ([WildcardPattern]::ContainsWildcardCharacters($candidate)) { return $true }
            if (Test-Path -LiteralPath $resolved -PathType Container) {
                if (@(Get-ChildItem -LiteralPath $resolved -Recurse -File -Force | Where-Object {
                    $_.LinkType -eq 'HardLink' -or (Test-LoopCoveredPath ([IO.Path]::GetRelativePath($Script:ROOT, $_.FullName)))
                }).Count -gt 0) { return $true }
            } elseif (-not [IO.Path]::GetExtension($resolved)) { return $true }
        } catch { return $true }
    }
    return $false
}

function Test-HookPathCandidatesTargetProtectedState([string[]]$PathCandidates) {
    if (@($PathCandidates).Count -eq 0) { return $false }
    $protectedRelativePaths = foreach ($fileName in @('loop-state.json', 'tests-baseline.json', 'code-quality-baseline.json')) {
        ".frontier/state/$fileName"
    }
    $protectedRelativePaths += '.frontier/sessions'
    $protectedRelativePaths += '.frontier/workspace-binding.json'
    $protectedRelativePaths += '.git/config'
    $protectedRelativePaths += '.git/hooks'

    foreach ($relativePath in $protectedRelativePaths) {
        $protectedPath = if ($relativePath.StartsWith('.git/')) { Join-Path $Script:ROOT $relativePath } else { Join-Path $Script:FRONTIER_STATE_DIR $relativePath.Substring('.frontier/'.Length) }

        $aliases = @($protectedPath, (Join-Path $Script:ROOT $relativePath))
        foreach ($statePath in @($aliases | Select-Object -Unique)) {
            if ($IsWindows -and (Test-Path -LiteralPath $statePath -PathType Leaf)) {
                $volume = Split-Path -Qualifier $statePath
                foreach ($listedPath in @(& fsutil hardlink list $statePath 2>$null)) {
                    $aliasPath = [string]$listedPath
                    if ($aliasPath.StartsWith('\')) { $aliasPath = "$volume$aliasPath" }
                    $aliases += $aliasPath
                }
            }
        }

        foreach ($aliasPath in @($aliases | Select-Object -Unique)) {
            if (-not $aliasPath) { continue }
            $fullAlias = [IO.Path]::GetFullPath((Resolve-HookPathComponents ([string]$aliasPath)))
            $normalizedAlias = $fullAlias.Replace('\', '/').ToLowerInvariant()
            $workspaceAlias = $null
            $rootPrefix = [IO.Path]::GetFullPath($Script:ROOT).TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
            if ($fullAlias.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
                $workspaceAlias = $fullAlias.Substring($rootPrefix.Length).Replace('\', '/').ToLowerInvariant()
            }
            foreach ($candidate in $PathCandidates) {
                try {
                    $normalizedCandidate = ConvertTo-HookPathCandidate $candidate
                    if (-not $normalizedCandidate) { continue }
                    $candidatePath = if ([IO.Path]::IsPathRooted($normalizedCandidate)) { $normalizedCandidate } else { Join-Path $Script:ROOT $normalizedCandidate }
                    $resolvedCandidatePath = Resolve-HookPathComponents $candidatePath
                    if ([WildcardPattern]::ContainsWildcardCharacters($resolvedCandidatePath)) {
                        if ($workspaceAlias -and (Test-WildcardPathPrefixMatch $normalizedCandidate $workspaceAlias)) { return $true }
                        $fullCandidatePattern = [IO.Path]::GetFullPath($resolvedCandidatePath).Replace('\', '/')
                        if (Test-WildcardPathPrefixMatch $fullCandidatePattern $normalizedAlias) { return $true }
                        continue
                    }
                    $fullCandidate = [IO.Path]::GetFullPath($resolvedCandidatePath)
                    if ($fullCandidate.Equals($fullAlias, [StringComparison]::OrdinalIgnoreCase)) { return $true }
                    if ($relativePath -in @('.frontier/sessions', '.git/hooks') -and
                        $fullCandidate.StartsWith($fullAlias.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { return $true }
                    $candidatePrefix = $fullCandidate.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
                    if ($fullAlias.StartsWith($candidatePrefix, [StringComparison]::OrdinalIgnoreCase)) { return $true }
                    $candidateItem = Get-Item -LiteralPath $candidatePath -Force -ErrorAction SilentlyContinue
                    if ($candidateItem -and $candidateItem.LinkType -eq 'SymbolicLink') {
                        $resolvedTarget = $candidateItem.ResolveLinkTarget($true)
                        if ($resolvedTarget) {
                            $fullTarget = [IO.Path]::GetFullPath($resolvedTarget.FullName)
                            if ($fullTarget.Equals($fullAlias, [StringComparison]::OrdinalIgnoreCase)) { return $true }
                            $targetPrefix = $fullTarget.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
                            if ($fullAlias.StartsWith($targetPrefix, [StringComparison]::OrdinalIgnoreCase)) { return $true }
                        }
                    }
                    if (-not $IsWindows -and $candidateItem) {
                        $findCommand = Get-Command find -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
                        if ($findCommand -and @(& $findCommand.Source $candidatePath -samefile $aliasPath -print 2>$null).Count -gt 0) { return $true }
                    }
                } catch {
                    if ($candidate -match '(?i)(?:^|[\\/])\.frontier(?:[\\/]|$)') { return $true }
                    continue
                }
            }
        }
    }
    return $false
}

function Invoke-PolicyHookCmd {
    $rawInput = [Console]::In.ReadToEnd()
    try {
        $hookInput = $rawInput | ConvertFrom-Json -Depth 30 -ErrorAction Stop
    } catch {
        Stop-HookToolCall 'Frontier policy hook received malformed JSON input.'
    }
    $eventName = [string](Get-HookInputValue $hookInput 'hook_event_name')
    if (-not $eventName) { Stop-HookToolCall 'Frontier policy hook input is missing hook_event_name.' }
    $loopState = Read-JsonFile $Script:LOOP_STATE_FILE
    if ($eventName -eq 'PreToolUse') {
        $toolName = [string](Get-HookInputValue $hookInput 'tool_name')
        if (-not $toolName) { Stop-HookToolCall 'Frontier PreToolUse input is missing tool_name.' }
        if ($toolName -match '(?i)(mcp_github|github).*(create_or_update_file|push_files|delete_file)$') {
            Stop-HookToolCall 'Frontier local-files-first policy blocks direct remote file mutation. Edit local files and let the user review them before commit or push.'
        }
        $isFileMutation = $toolName -match '(?i)(^|[/._-])(apply_patch|create_file|replace_string_in_file|multi_replace_string_in_file|editfiles|edit_notebook_file|createfile|delete_file|rename_file|move_file)$'
        $isTerminalTool = $toolName -match '(?i)(runcommands|run_in_terminal|terminal_exec)$'
        $toolInput = Get-HookInputValue $hookInput 'tool_input'
        if ($isFileMutation) {
            $mutationPaths = @(Get-StructuredHookPathCandidates $toolInput)
            if (Test-HookPathCandidatesTargetProtectedState $mutationPaths) {
                Stop-HookToolCall 'Frontier policy blocks direct access to gate-bearing loop state. Use frontier loop commands instead.'
            }
        }
        if ($isTerminalTool) {
            $command = [string](Get-HookInputValue $toolInput 'command')
            $unescapedCommand = $command -replace '`', ''
            if ($unescapedCommand -match '(?i)\b(?:core\.hooksPath|GIT_CONFIG_\w+|GIT_DIR|GIT_WORK_TREE|HUSKY)\b') {
                Stop-HookToolCall 'Frontier policy blocks terminal overrides of Git verification configuration and environment.'
            }
            $gitTokens = $null
            $gitErrors = $null
            $gitAst = [Management.Automation.Language.Parser]::ParseInput($command, [ref]$gitTokens, [ref]$gitErrors)
            $gitCommands = @($gitAst.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true) |
                Where-Object { (([string]$_.GetCommandName()) -split '[\\/]')[-1] -match '(?i)^git(?:\.exe)?$' })
            if ($gitCommands.Count -gt 0 -or $unescapedCommand -match '(?i)(?:^|[\s;&|(''"])(?:\S*[\\/])?git(?:\.exe)?(?:[\s''"]|$)') {
                # Escapes and stop-parsing hide the argument values Git actually receives.
                if ($command -match '`' -or $command -match '--%') {
                    Stop-HookToolCall 'Frontier policy requires Git commands without escape characters or stop-parsing tokens.'
                }
            }
            foreach ($gitCommand in $gitCommands) {
                $gitElements = @($gitCommand.CommandElements | Select-Object -Skip 1)
                if (@($gitElements | Where-Object {
                    $_ -isnot [Management.Automation.Language.StringConstantExpressionAst] -and
                    -not ($_ -is [Management.Automation.Language.CommandParameterAst] -and
                        ($null -eq $_.Argument -or $_.Argument -is [Management.Automation.Language.StringConstantExpressionAst]))
                }).Count -gt 0) {
                    Stop-HookToolCall 'Frontier policy requires literal Git arguments; computed arguments can hide the operation Git receives.'
                }
                # Parsed values, not raw text, so quoting cannot hide the subcommand or keys.
                $gitArgs = @($gitElements | ForEach-Object {
                    if ($_ -is [Management.Automation.Language.StringConstantExpressionAst]) { $_.Value } else { $_.Extent.Text }
                })
                if (@($gitArgs | Where-Object { $_ -match '(?i)\b(?:alias|include|includeif)\.' }).Count -gt 0) {
                    Stop-HookToolCall 'Frontier policy blocks Git alias and include configuration from agent terminals.'
                }
                if ($gitArgs -contains 'config' -and
                    @($gitArgs | Where-Object { $_ -in @('--get', '--get-all', '--get-regexp', '--list', '-l') }).Count -eq 0) {
                    Stop-HookToolCall 'Frontier policy blocks Git configuration writes from agent terminals; use git config --get to read values.'
                }
            }
            if ($unescapedCommand -match '(?i)\bfrontier(?:-cli)?(?:\.ps1|\.sh)?\b' -and $unescapedCommand -match '(?i)\badopt-scope\b') {
                Stop-HookToolCall 'Loop scope adoption is a user-only operation; run it from your own terminal.'
            }
            if ($command -match '(?i)\bfrontier(?:-cli)?(?:\.ps1|\.sh)?\b' -and
                $command -match '(?i)--(?:input-decision|input-id|plan-version|plan-digest|interaction|autonomous)\b') {
                Stop-HookToolCall 'Frontier input decisions and autonomous authorization belong to the user or a trusted host input channel, not an agent terminal tool.'
            }
            if ($command -match '(?i)^\s*cmd(?:\.exe)?\s+/d\s+/\?\s*$') { return }
            $isTrustedLoopStart = Test-TrustedFrontierCommand $command
            $isTrustedContext = (Test-TrustedFrontierCommand $command -Operation 'repository-context') -or
                (Test-TrustedFrontierCommand $command -Operation 'cursor-read')
            $pathAnalysis = Get-TerminalHookPathAnalysis $command
            if ((-not $isTrustedLoopStart -and -not $isTrustedContext -and -not $pathAnalysis.Safe) -or (Test-HookPathCandidatesTargetProtectedState @($pathAnalysis.Candidates))) {
                Stop-HookToolCall 'Frontier policy blocks direct access to gate-bearing loop state. Use frontier loop commands instead.'
            }
            $readOnlyCommandPattern = '(?i)^\s*(Get-(Content|ChildItem|Item|Location|FileHash|Command)(\s+.*)?|Test-Path(\s+.*)?|Select-String(\s+.*)?|Resolve-Path(\s+.*)?|rg(\s+.*)?|cat(\s+.*)?|ls(\s+.*)?|head(\s+.*)?|tail(\s+.*)?|pwd\s*|stat(\s+.*)?|node\s+--version|npm\s+--version|python(?:3)?\s+--version|py\s+--version|dotnet\s+--version|pwsh\s+--version)\s*$'
            $hasShellComposition = $command -match '[;&|<>`\r\n]' -or
                $command -match '(\$\(|@\()' -or
                $command -match '(?i)(^|\s)--output(?:=|\s)' -or
                $command -match '(?i)(^|\s)--(?:pre|hostname-bin)(?:=|\s|$)' -or
                $command -match '(?i)^\s*git\s+(?:diff|log|show)\b.*(?:^|\s)--(?:no-)?(?:ext|textc)[a-z-]*(?:=|\s|$)'
            $isFileMutation = -not $isTrustedContext -and ($hasShellComposition -or $command -notmatch $readOnlyCommandPattern)
            if ($command -match '(?i)^\s*(?:\S*[\\/])?git(?:\.exe)?\s+.*\bcommit\b' -and
                $command -notmatch '(?i)^\s*git\s+commit\b') {
                Stop-HookToolCall 'Frontier policy requires plain git commit without global overrides so verification hooks remain authoritative.'
            }
            if ($hasShellComposition) {
                $composedTokens = $null
                $composedErrors = $null
                $composedAst = [Management.Automation.Language.Parser]::ParseInput($command, [ref]$composedTokens, [ref]$composedErrors)
                foreach ($composedCommand in @($composedAst.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true))) {
                    if ($composedCommand.GetCommandName() -match '(?i)(?:^|[\\/])git(?:\.exe)?$' -and
                        @($composedCommand.CommandElements | Select-Object -Skip 1 | Where-Object { $_.Extent.Text.Trim("'", '"') -ieq 'commit' }).Count -gt 0) {
                        Stop-HookToolCall 'Frontier policy requires a standalone Git commit so verification flags cannot be hidden in shell composition.'
                    }
                }
            }
            if (-not $hasShellComposition -and $command -match '(?i)^\s*git\s+commit\b') {
                $commitTokens = $null
                $commitErrors = $null
                $commitAst = [Management.Automation.Language.Parser]::ParseInput($command, [ref]$commitTokens, [ref]$commitErrors)
                $commitCommand = $commitAst.Find({ param($node) $node -is [Management.Automation.Language.CommandAst] }, $true)
                $commitArguments = @($commitCommand.CommandElements | Select-Object -Skip 2)
                $messageOperand = $false
                foreach ($argument in $commitArguments) {
                    if ($messageOperand) { $messageOperand = $false; continue }
                    $argumentText = $argument.Extent.Text.Trim("'", '"')
                    if ($argumentText -eq '--%' -or $argumentText -match '(?i)^--no-v' -or $argumentText -match '^-[A-Za-z]*n[A-Za-z]*$') {
                        Stop-HookToolCall 'Frontier policy blocks commits that disable verification hooks.'
                    }
                    $messageOperand = $argumentText -in @('-m', '--message', '-F', '--file', '-C', '--reuse-message', '-c', '--reedit-message')
                }
                $isFileMutation = $false
            }
            if ($isTrustedLoopStart) { return }
            if ($isFileMutation -and -not (Get-HookInputValue $pathAnalysis 'ResolvedMutation')) {
                $mutationPaths = @()
            } else {
                $mutationPaths = @($pathAnalysis.Candidates)
            }
        }
        if (-not $isFileMutation) { return }
        if (-not (Test-HookScopeRequiresLoop $mutationPaths)) { return }
        if (-not $loopState) {
            if (Test-Path -LiteralPath $Script:CONFIG_FILE -PathType Leaf) {
                Stop-HookToolCall 'Frontier quality-loop state is missing or invalid. Run frontier loop start before editing files.'
            }
            Write-HookResponse 'Frontier local runtime is not initialized, so quality-loop enforcement is degraded. Run Frontier: Initialize Local Runtime before formal delivery work.'
            return
        }
        $isActive = (Get-HookInputValue $loopState 'active') -eq $true
        $status = [string](Get-HookInputValue $loopState 'status')
        if (-not $isActive -or $status -ne 'active') {
            if ($isTerminalTool -and $isTrustedLoopStart) { return }
            Stop-HookToolCall "Frontier quality loop is not active (status: $status). Run frontier loop start for the current task before editing files."
        }
        return
    }
    if ($eventName -eq 'SessionStart') {
        $message = ''
        if ($loopState -and (Get-HookInputValue $loopState 'active') -eq $true) {
            $issue = Get-HookInputValue $loopState 'issueNumber'
            $message = "Frontier resumed with an active quality loop$(if ($issue) { " for issue #$issue" } else { '' })."
        }
        $context = ''
        try { $context = Get-RepositorySessionContext $hookInput }
        catch { $message += " Repository context unavailable: $($_.Exception.Message). Run frontier context to diagnose." }
        if ($message -or $context) { Write-HookResponse -Message $message.Trim() -AdditionalContext $context }
        return
    }
    if ($eventName -eq 'Stop' -and $loopState -and (Get-HookInputValue $loopState 'active') -eq $true) {
        Write-HookResponse 'Frontier quality loop is still active. Record evidence and complete or cancel it before claiming the task is done.'
    }
}
