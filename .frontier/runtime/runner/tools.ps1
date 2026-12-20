# Tools and workspace sandbox: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# Tool definitions (JSON Schema format for GitHub Models API)
# ---------------------------------------------------------------------------

function Get-ToolSchemaList {
    return @(
        @{
            type = 'function'
            function = @{
                name = 'repository_context'
                description = 'Retrieve hierarchical source pointers or verified live evidence from the local graph. Exact identifiers, lexical rank and bounded graph neighbors guide selection. Cached maps are unverified; evidence reports stale or blocked sources. No external calls.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        query = @{ type = 'string'; maxLength = 4096; description = 'Task, symbol or area to locate.' }
                        maxChars = @{ type = 'integer'; minimum = 512; maximum = 16000; description = 'Context character limit (default 4000).' }
                        tokenBudget = @{ type = 'integer'; minimum = 256; maximum = 8000; description = 'Chars/4-estimated budget; still bounded by maxChars. Omitted maxChars becomes 16000 when supplied.' }
                        detail = @{ type = 'string'; enum = @('map', 'evidence'); description = 'map gives signatures; evidence reads safe current source spans.' }
                        graphHops = @{ type = 'integer'; minimum = 0; maximum = 2; description = 'Dependency expansion depth (default 1).' }
                        subsystem = @{ type = 'string'; maxLength = 256; description = 'Optional repository-relative directory prefix.' }
                    }
                    required = @('query')
                    additionalProperties = $false
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'file_read'
                description = 'Read contents of a file. Returns full text or a line range.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        filePath = @{ type = 'string'; description = 'Relative path from workspace root.' }
                        startLine = @{ type = 'integer'; description = 'First line (1-based). Omit for full file.' }
                        endLine = @{ type = 'integer'; description = 'Last line (1-based). Omit for full file.' }
                    }
                    required = @('filePath')
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'file_write'
                description = 'Create or overwrite a file with given content.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        filePath = @{ type = 'string'; description = 'Relative path from workspace root.' }
                        content = @{ type = 'string'; description = 'Full file content to write.' }
                    }
                    required = @('filePath', 'content')
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'file_edit'
                description = 'Replace an exact string in a file. The oldString must match precisely.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        filePath = @{ type = 'string'; description = 'Relative path from workspace root.' }
                        oldString = @{ type = 'string'; description = 'Exact text to find.' }
                        newString = @{ type = 'string'; description = 'Replacement text.' }
                    }
                    required = @('filePath', 'oldString', 'newString')
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'grep_search'
                description = 'Search for a text pattern across workspace files. Returns matching lines.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        pattern = @{ type = 'string'; description = 'Text or regex pattern to search for.' }
                        includePattern = @{ type = 'string'; description = 'Glob to filter files (e.g., "*.ts").' }
                        maxResults = @{ type = 'integer'; description = 'Max results (default 20).' }
                    }
                    required = @('pattern')
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'list_dir'
                description = 'List contents of a directory in the workspace.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        dirPath = @{ type = 'string'; description = 'Relative path (default: root).' }
                    }
                    required = @()
                }
            }
        }
        @{
            type = 'function'
            function = @{
                name = 'terminal_exec'
                description = 'Reserved. Autonomous shell execution is disabled until an externally sandboxed adapter is available.'
                parameters = @{
                    type = 'object'
                    properties = @{
                        command = @{ type = 'string'; description = 'Shell command to execute.' }
                        timeoutMs = @{ type = 'integer'; description = 'Timeout in ms (default 30000).' }
                    }
                    required = @('command')
                }
            }
        }
    )
}

# ---------------------------------------------------------------------------
# Tool execution
# ---------------------------------------------------------------------------

function Test-AgentTerminalCommandAllowed {
    param(
        [string]$AgentName,
        [string]$Command
    )

    return [PSCustomObject]@{
        allowed = $false
        reason = 'Autonomous terminal execution is disabled. Shell commands cannot be confined by the Frontier file-path sandbox and can rewrite loop state, git metadata, or gate implementations. Use an externally sandboxed operator/DevOps surface instead.'
    }
}

# ---------------------------------------------------------------------------
# Workspace path sandbox
# ---------------------------------------------------------------------------
# Shares its rule set with vscode-extension/src/utils/pathSandbox.ts: reject raw
# traversal, confine every resolved path to the workspace root, and deny
# credential directories and credential file shapes.
#
# SCOPE: this governs the FILE tools (file_read/file_write/file_edit/list_dir/
# grep_search). terminal_exec is disabled because a shell cannot be contained by
# these path checks. Do not read this as process-level isolation.
#
# The TypeScript sandbox additionally denies any basename merely CONTAINING
# 'secret' or 'password'. That heuristic suits the narrow callers it guards, but
# it would block ordinary source files here (secretRedactor.ts among them), so
# the runner deliberately matches credential file shapes instead.
# ---------------------------------------------------------------------------

. (Join-Path $PSScriptRoot '..' 'workspace-sandbox.ps1')

function Test-RunnerLoopCoveredPath([string]$Path, [string]$WorkspaceRoot = '') {
    $normalized = $Path.Replace('\', '/').ToLowerInvariant()
    if ($normalized -match '(^|/)\.\.?($|/)') { return $true }
    if ($normalized -eq 'frontier-artifacts.json') { return $true }
    $declarationFile = if ($WorkspaceRoot) { Join-Path $WorkspaceRoot 'frontier-artifacts.json' } else { '' }
    if ($declarationFile -and (Test-Path -LiteralPath $declarationFile -PathType Leaf)) {
        # Invalid declarations fail closed: the mutation is treated as covered.
        try {
            $declaration = Get-Content -LiteralPath $declarationFile -Raw | ConvertFrom-Json -ErrorAction Stop
            if ($declaration.schemaVersion -ne 1 -or $declaration.coveredArtifacts -isnot [array]) { return $true }
            foreach ($glob in @($declaration.coveredArtifacts)) {
                $globText = ([string]$glob).Replace('\', '/').Trim() -replace '^\./', ''
                if (-not $globText -or $globText.StartsWith('/') -or $globText -match '^[a-zA-Z]:' -or $globText -match '(^|/)\.\.(/|$)') { return $true }
                $pattern = '^' + (([regex]::Escape($globText) -replace '\\\*\\\*/', '(?:.*/)?' -replace '\\\*\\\*', '.*' -replace '\\\*', '[^/]*' -replace '\\\?', '[^/]')) + '$'
                if ($normalized -match $pattern.ToLowerInvariant()) { return $true }
            }
        } catch { return $true }
    }
    $exemptArtifact = $normalized -match '\.(md|mdc|txt|json|jsonc|json5|yaml|yml|toml|ini|cfg|config|xml|psd1|lock|env|properties|svg|png|jpg|jpeg|gif|webp|ico|pdf|docx|pptx|xlsx|csv|tsv|log|map|woff|woff2|ttf)$|(^|/)(\.gitignore|\.gitattributes|\.editorconfig|\.env)$'
    if ($normalized -match '(^|/)(prd|specs|techspecs)/[^/]+$|(^|/)(prd|spec|techspec)[-_.][^/]+$') { return $true }
    if ($normalized -match '(^|/)(\.frontier/runtime|\.github/hooks|scripts)/') { return -not $exemptArtifact }
    if ($normalized -match '(^|/)(tests?|__tests__)/(?:[^/]+/)*(e2e|integration)/(.*(\.(test|spec)\.[^/]+|-behavior\.ps1|tests?\.(cs|java))|(?:.*/)?test_[^/]+\.py)$|(^|/)(tests?|__tests__)/.*\.(e2e|integration)\.(test|spec)\.[^/]+$') { return $false }
    return -not $exemptArtifact
}

function Invoke-Tool([string]$name, [hashtable]$params, [string]$workspaceRoot, [string]$agentName = '', [hashtable]$agentDef = $null,
    [array]$RepositoryReceipts = @(), [string]$ContextModel = '') {
    $isWrite = $name -in @('file_write', 'file_edit')
    if ($isWrite) {
        $writeGuard = Test-SandboxPath -Path ([string]$params.filePath) -WorkspaceRoot $workspaceRoot
        if (-not $writeGuard.allowed) { return @{ error = $true; text = "[PATH BLOCKED] $($writeGuard.reason): $($params.filePath)" } }
    }
    if ($name -ne 'terminal_exec' -and ($agentName -or $agentDef -or $isWrite)) {
        if (-not $agentDef -and $agentName) { $agentDef = Read-AgentDef -agentName $agentName -root $workspaceRoot }
        if (-not (Test-AgentToolAllowed -ToolName $name -AgentDef $agentDef)) {
            return @{ error = $true; text = "[AGENT POLICY BLOCKED] Tool '$name' is not permitted by the role definition." }
        }
        if ($isWrite) {
            $rules = Read-BoundaryRuleSet $agentDef
            foreach ($candidatePath in @($writeGuard.resolvedPath, $writeGuard.actualPath)) {
                if (-not (Test-BoundaryAllowed -FilePath $candidatePath -Rules $rules -WorkspaceRoot $workspaceRoot)) {
                    return @{ error = $true; text = "[BOUNDARY BLOCKED] Agent '$agentName' is not allowed to modify '$($params.filePath)'." }
                }
            }
        }
    }
    if ($isWrite -and (Test-RunnerLoopCoveredPath ([IO.Path]::GetRelativePath($workspaceRoot, $writeGuard.actualPath)) $workspaceRoot)) {
        $state = Read-LoopState -WorkspaceRoot $workspaceRoot
        if (-not $state -or -not $state.active -or $state.status -cne 'active' -or
            (Get-LoopStateSyncStaleReason -State $state)) {
            return @{ error = $true; text = '[LOOP BLOCKED] Covered mutations require a healthy active engineering loop before editing.' }
        }
    }
    switch ($name) {
        'repository_context' {
            try {
                if (-not (Test-FrontierRepositoryWorkspace $workspaceRoot)) {
                    return @{ error = $true; text = 'Repository context is available only in initialized Frontier workspaces. Use grep_search and list_dir.' }
                }
                $queryParameters = ConvertTo-FrontierRepositoryQueryParameters $params
                $packet = Get-FrontierRepositoryContext -WorkspaceRoot $workspaceRoot -Agent $agentName `
                    @queryParameters -SeenItems $RepositoryReceipts -Model $ContextModel -Cached
                $scheduled = $false
                if ($packet.status -ne 'incompatible') { $scheduled = Start-RunnerRepositoryContextRefresh $workspaceRoot -Force:($packet.status -eq 'stale') }
                if ($packet.status -eq 'missing') {
                    Set-FrontierRepositoryRefreshNotice -Packet $packet -State (Get-FrontierRepositoryPrimer $workspaceRoot) `
                        -Scheduled $scheduled -MaxChars ([int]$packet.budget.effectiveChars)
                    return @{ error = $false; text = $packet.context }
                }
                return @{
                    error = ($packet.status -eq 'incompatible'); text = $packet.context
                    repositoryItems = @(if ($packet.PSObject.Properties['items']) { $packet.items })
                    repositoryBudget = $(if ($packet.PSObject.Properties['budget']) { $packet.budget })
                }
            } catch {
                return @{ error = $true; text = "Repository context unavailable: $($_.Exception.Message)" }
            }
        }
        'file_read' {
            $guard = Test-SandboxPath -Path ([string]$params.filePath) -WorkspaceRoot $workspaceRoot
            if (-not $guard.allowed) { return @{ error = $true; text = "[PATH BLOCKED] $($guard.reason): $($params.filePath)" } }
            $fp = $guard.resolvedPath
            if (-not (Test-Path -LiteralPath $fp)) { return @{ error = $true; text = "File not found: $($params.filePath)" } }
            try {
                # Wrapped: Get-Content returns a bare string for a single-line file,
                # and .Count on a string throws under Set-StrictMode.
                $lines = @(Get-Content -LiteralPath $fp -Encoding utf8)
                $start = if ($params.ContainsKey('startLine') -and $params.startLine) { [Math]::Max(0, [int]$params.startLine - 1) } else { 0 }
                $end   = if ($params.ContainsKey('endLine') -and $params.endLine) { [Math]::Min($lines.Count, [int]$params.endLine) } else { $lines.Count }
                $slice = $lines[$start..($end - 1)]
                $header = "File: $($params.filePath) (lines $($start+1)-$end of $($lines.Count))"
                $text = "$header`n$($slice -join "`n")"
                if ($text.Length -gt $Script:MAX_TOOL_RESULT_CHARS) {
                    $text = $text.Substring(0, $Script:MAX_TOOL_RESULT_CHARS) + "`n[... truncated]"
                }
                return @{ error = $false; text = $text }
            } catch {
                return @{ error = $true; text = "Error reading file: $_" }
            }
        }
        'file_write' {
            $guard = Test-SandboxPath -Path ([string]$params.filePath) -WorkspaceRoot $workspaceRoot
            if (-not $guard.allowed) { return @{ error = $true; text = "[PATH BLOCKED] $($guard.reason): $($params.filePath)" } }
            $fp = $guard.resolvedPath
            try {
                $dir = Split-Path $fp -Parent
                [IO.Directory]::CreateDirectory($dir) | Out-Null
                Set-Content -LiteralPath $fp -Value $params.content -Encoding utf8 -NoNewline
                return @{ error = $false; text = "File written: $($params.filePath) ($($params.content.Length) chars)" }
            } catch {
                return @{ error = $true; text = "Error writing file: $_" }
            }
        }
        'file_edit' {
            $guard = Test-SandboxPath -Path ([string]$params.filePath) -WorkspaceRoot $workspaceRoot
            if (-not $guard.allowed) { return @{ error = $true; text = "[PATH BLOCKED] $($guard.reason): $($params.filePath)" } }
            $fp = $guard.resolvedPath
            if (-not (Test-Path -LiteralPath $fp)) { return @{ error = $true; text = "File not found: $($params.filePath)" } }
            try {
                $raw = Get-Content -LiteralPath $fp -Raw -Encoding utf8
                $idx = $raw.IndexOf($params.oldString)
                if ($idx -eq -1) { return @{ error = $true; text = "oldString not found in $($params.filePath)" } }
                $secondIdx = $raw.IndexOf($params.oldString, $idx + 1)
                if ($secondIdx -ne -1) { return @{ error = $true; text = "oldString matches multiple locations. Add more context." } }
                $updated = $raw.Substring(0, $idx) + $params.newString + $raw.Substring($idx + $params.oldString.Length)
                Set-Content -LiteralPath $fp -Value $updated -Encoding utf8 -NoNewline
                return @{ error = $false; text = "Edited $($params.filePath): replaced $($params.oldString.Length) chars" }
            } catch {
                return @{ error = $true; text = "Error editing file: $_" }
            }
        }
        'grep_search' {
            $maxResults = if ($params.ContainsKey('maxResults') -and $params.maxResults) { [int]$params.maxResults } else { 20 }
            $include = if ($params.ContainsKey('includePattern') -and $params.includePattern) { $params.includePattern } else { '*' }
            try {
                $results = @()
                # Enumerated results are checked for containment only. The wildcard
                # and 8.3 rules exist to constrain AGENT-SUPPLIED input; applying
                # them to real filenames here would silently drop legitimate files
                # (and every file when the workspace itself sits under a short-name
                # path such as C:\Users\PIYUSH~1).
                $searchRootFull = [IO.Path]::GetFullPath($workspaceRoot).TrimEnd([IO.Path]::DirectorySeparatorChar)
                try { $searchRegex = [regex]::new([string]$params.pattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase, [TimeSpan]::FromSeconds(2)) }
                catch { return @{ error = $true; text = "Invalid search pattern: $($_.Exception.Message)" } }
                # Excluded and linked directories are pruned before descent; traversal stops at the result limit.
                $pendingDirs = [Collections.Generic.Stack[IO.DirectoryInfo]]::new()
                $pendingDirs.Push([IO.DirectoryInfo]::new($searchRootFull))
                while ($pendingDirs.Count -gt 0 -and $results.Count -lt $maxResults) {
                    $dir = $pendingDirs.Pop()
                    try {
                        $dirFiles = @($dir.EnumerateFiles($include) | Sort-Object Name)
                        $subDirs = @($dir.EnumerateDirectories() | Where-Object {
                            $_.Name -notin $Script:SEARCH_EXCLUDED_DIRECTORIES -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint)
                        } | Sort-Object Name -Descending)
                    } catch { continue }
                    foreach ($sub in $subDirs) { $pendingDirs.Push($sub) }
                    foreach ($f in $dirFiles) {
                        if ($results.Count -ge $maxResults) { break }
                        if ($f.Length -gt $Script:SEARCH_MAX_FILE_BYTES) { continue }
                        if (-not (Test-SandboxContainment -Resolved $f.FullName -RootFull $searchRootFull).allowed -or
                            -not (Test-SandboxLinkChain -Resolved $f.FullName -RootFull $searchRootFull).allowed) { continue }
                        $lineNum = 0
                        try {
                            foreach ($line in [IO.File]::ReadLines($f.FullName)) {
                                $lineNum++
                                if ($searchRegex.IsMatch($line)) {
                                    $rel = [System.IO.Path]::GetRelativePath($workspaceRoot, $f.FullName)
                                    $results += "${rel}:${lineNum}: $($line.Trim())"
                                    if ($results.Count -ge $maxResults) { break }
                                }
                            }
                        } catch { continue }
                    }
                }
                if ($results.Count -eq 0) { return @{ error = $false; text = "No matches for: $($params.pattern)" } }
                $text = $results -join "`n"
                if ($text.Length -gt $Script:MAX_TOOL_RESULT_CHARS) {
                    $text = $text.Substring(0, $Script:MAX_TOOL_RESULT_CHARS) + "`n[... truncated]"
                }
                return @{ error = $false; text = $text }
            } catch {
                return @{ error = $true; text = "Search error: $_" }
            }
        }
        'list_dir' {
            $dp = $workspaceRoot
            if ($params.ContainsKey('dirPath') -and $params.dirPath) {
                $guard = Test-SandboxPath -Path ([string]$params.dirPath) -WorkspaceRoot $workspaceRoot
                if (-not $guard.allowed) { return @{ error = $true; text = "[PATH BLOCKED] $($guard.reason): $($params.dirPath)" } }
                $dp = $guard.resolvedPath
            }
            if (-not (Test-Path -LiteralPath $dp)) { return @{ error = $true; text = "Directory not found: $($params.dirPath)" } }
            try {
                $entries = Get-ChildItem -LiteralPath $dp | ForEach-Object { if ($_.PSIsContainer) { "$($_.Name)/" } else { $_.Name } }
                return @{ error = $false; text = ($entries -join "`n") }
            } catch {
                return @{ error = $true; text = "Error listing dir: $_" }
            }
        }
        'terminal_exec' {
            $agentCommandPolicy = Test-AgentTerminalCommandAllowed -AgentName $agentName -Command ([string]$params.command)
            return @{ error = $true; text = "[AGENT POLICY BLOCKED] $($agentCommandPolicy.reason)" }
        }
        default {
            return @{ error = $true; text = "Unknown tool: $name" }
        }
    }
}
