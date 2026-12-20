# Claude Code transport: part of agentic-runner.ps1, dot-sourced in order by it.

function ConvertTo-ClaudeCodeModelId([string]$ModelId) {
    if ([string]::IsNullOrWhiteSpace($ModelId)) {
        return 'claude-opus-4-8'
    }

    $normalized = $ModelId.Trim().ToLowerInvariant()
    if ($normalized -match '^claude-(opus|haiku)-') {
        return $normalized -replace '\.', '-'
    }

    return $normalized
}

function Get-ClaudeCodeAllowedTool([array]$Tools) {
    # Claude's native Read/Write/Edit/Grep/Glob/Bash execute inside the Claude
    # process and never pass through Invoke-Tool, Test-SandboxPath, boundary
    # rules, or the terminal allowlist. Keep the bridge text-only until those
    # tools can be exposed through a guarded MCP adapter.
    return '""'
}

function Test-AgentToolAllowed {
    param([string]$ToolName, [hashtable]$AgentDef)

    $capabilities = @{
        repository_context = @('repository_context', 'codebase', 'search', 'read', 'search/codebase')
        file_read = @('file_read', 'codebase', 'search', 'read', 'read/readFile', 'search/codebase')
        grep_search = @('grep_search', 'codebase', 'search', 'search/textSearch', 'search/codebase')
        list_dir = @('list_dir', 'codebase', 'search', 'read', 'read/listDirectory', 'search/codebase')
        file_write = @('file_write', 'editFiles', 'edit', 'edit/editFiles', 'edit/createFile')
        file_edit = @('file_edit', 'editFiles', 'edit', 'edit/editFiles')
    }
    if (-not $AgentDef -or -not $capabilities.ContainsKey($ToolName)) { return $false }
    $declaredTools = @(Get-MessageFieldValue $AgentDef 'tools')
    if (-not @($declaredTools | Where-Object { $_ -in $capabilities[$ToolName] }).Count) { return $false }
    if ($ToolName -in @('file_write', 'file_edit')) {
        $rules = Read-BoundaryRuleSet $AgentDef
        if ($rules.canModifySpecified -and $rules.canModify.Count -eq 0) { return $false }
    }
    return $true
}

function Get-AgentProviderToolSchema {
    param(
        [string]$AgentName,
        [array]$Tools,
        [hashtable]$AgentDef = $null
    )

    if (-not $AgentDef -and $AgentName) { $AgentDef = Read-AgentDef -agentName $AgentName -root (Resolve-Path (Join-Path $PSScriptRoot '..' '..' '..')).Path }
    return @($Tools | Where-Object {
        $functionNode = Get-MessageFieldValue $_ 'function'
        Test-AgentToolAllowed -ToolName ([string](Get-MessageFieldValue $functionNode 'name')) -AgentDef $AgentDef
    })
}

function ConvertTo-ClaudeCodeSystemPrompt([array]$Messages) {
    $systemParts = New-Object System.Collections.Generic.List[string]

    foreach ($message in @($Messages)) {
        $role = [string](Get-MessageFieldValue -Message $message -Name 'role')
        if ($role -ne 'system') {
            continue
        }

        $content = Get-MessageFieldValue -Message $message -Name 'content'
        if ($content) {
            $systemParts.Add([string]$content)
        }
    }

    if ($systemParts.Count -eq 0) {
        return @"
You are continuing an Frontier session inside the current workspace.
This bridge is text-only. Do not claim to inspect, edit, or run commands; Claude Code's native tools are disabled because they cannot pass through Frontier workspace and command guards.
Return only the next assistant response for the conversation.
"@
    }

    $systemParts.Add("This Claude Code bridge is text-only. Do not claim to inspect, edit, or run commands; native tools are disabled because they cannot pass through Frontier guards.`n`nReturn only the next assistant response for the conversation. Do not wrap your answer in JSON unless explicitly asked by the user.")
    return ($systemParts -join "`n`n")
}

function ConvertTo-ClaudeCodePrompt([array]$Messages) {
    $parts = New-Object System.Collections.Generic.List[string]

    foreach ($message in @($Messages)) {
        $role = [string](Get-MessageFieldValue -Message $message -Name 'role')
        if ($role -eq 'system') {
            continue
        }

        $content = Get-MessageFieldValue -Message $message -Name 'content'
        $contentText = if ($content) { [string]$content } else { '' }

        switch ($role) {
            'user' {
                $parts.Add("[USER]`n$contentText")
            }
            'assistant' {
                $parts.Add("[ASSISTANT]`n$contentText")
                # A text-only message has no tool_calls; @($null) would still iterate once.
                foreach ($toolCall in @(Get-MessageFieldValue -Message $message -Name 'tool_calls')) {
                    if ($null -eq $toolCall) { continue }
                    $argsText = ''
                    try {
                        $argsText = ($toolCall.function.arguments | ConvertFrom-Json -AsHashtable | ConvertTo-Json -Depth 10 -Compress)
                    } catch {
                        $argsText = [string]$toolCall.function.arguments
                    }
                    $parts.Add("[ASSISTANT TOOL REQUEST] $([string]$toolCall.function.name) $argsText")
                }
            }
            'tool' {
                $toolCallId = [string](Get-MessageFieldValue -Message $message -Name 'tool_call_id')
                if ($toolCallId) {
                    $parts.Add("[TOOL RESULT $toolCallId]`n$contentText")
                } else {
                    $parts.Add("[TOOL RESULT]`n$contentText")
                }
            }
            default {
                $parts.Add("[$role]`n$contentText")
            }
        }
    }

    $parts.Add(@"
[INSTRUCTION]
Continue this Frontier conversation from the transcript above.
This bridge is text-only: do not inspect, edit, run commands, or claim that you did. Return the next assistant response using only the transcript content above.
"@)

    return ($parts -join "`n`n")
}

function Get-ClaudeCodeResponseText($Node) {
    if ($null -eq $Node) {
        return ''
    }

    if ($Node -is [string]) {
        return $Node.Trim()
    }

    if ($Node -is [array]) {
        $parts = @()
        foreach ($item in $Node) {
            $text = Get-ClaudeCodeResponseText -Node $item
            if (-not [string]::IsNullOrWhiteSpace($text)) {
                $parts += $text
            }
        }
        return ($parts -join "`n`n").Trim()
    }

    if ($Node -is [hashtable] -or $Node -is [pscustomobject]) {
        foreach ($propertyName in @('result', 'content', 'message', 'text', 'completion', 'output')) {
            if ($null -ne $Node.PSObject.Properties[$propertyName]) {
                $text = Get-ClaudeCodeResponseText -Node $Node.$propertyName
                if (-not [string]::IsNullOrWhiteSpace($text)) {
                    return $text.Trim()
                }
            }
        }
    }

    return ([string]$Node).Trim()
}

function ConvertFrom-ClaudeCodeResponse([string]$OutputText) {
    $trimmed = if ($OutputText) { $OutputText.Trim() } else { '' }
    if ([string]::IsNullOrWhiteSpace($trimmed)) {
        throw 'Claude Code returned an empty response.'
    }

    $parsed = $null
    try {
        $parsed = $trimmed | ConvertFrom-Json -Depth 30
    } catch {
        $parsed = $null
    }

    if ($null -eq $parsed) {
        return [PSCustomObject]@{
            choices = @(
                [PSCustomObject]@{
                    message = [PSCustomObject]@{
                        role = 'assistant'
                        content = $trimmed
                        tool_calls = @()
                    }
                    finish_reason = 'stop'
                }
            )
        }
    }

    if ($null -ne $parsed.PSObject.Properties['is_error'] -and [bool]$parsed.is_error) {
        $errorText = Get-ClaudeCodeResponseText -Node $parsed
        throw "Claude Code error: $errorText"
    }

    if ($null -ne $parsed.PSObject.Properties['error']) {
        $errorText = Get-ClaudeCodeResponseText -Node $parsed.error
        if (-not [string]::IsNullOrWhiteSpace($errorText)) {
            throw "Claude Code error: $errorText"
        }
    }

    $content = Get-ClaudeCodeResponseText -Node $parsed
    if ([string]::IsNullOrWhiteSpace($content)) {
        $content = $trimmed
    }

    return [PSCustomObject]@{
        choices = @(
            [PSCustomObject]@{
                message = [PSCustomObject]@{
                    role = 'assistant'
                    content = $content
                    tool_calls = @()
                }
                finish_reason = 'stop'
            }
        )
        usage = ConvertFrom-AnthropicUsage (Get-MessageFieldValue $parsed 'usage')
    }
}

function Invoke-ClaudeCodePrintMode(
    [string]$ModelId,
    [array]$Messages,
    [array]$Tools,
    [hashtable]$RequestOptions = @{}
) {
    $promptFile = [System.IO.Path]::GetTempFileName()
    $systemPromptFile = [System.IO.Path]::GetTempFileName()

    try {
        $promptText = ConvertTo-ClaudeCodePrompt -Messages $Messages
        $systemPrompt = ConvertTo-ClaudeCodeSystemPrompt -Messages $Messages
        Set-Content -Path $promptFile -Value $promptText -Encoding utf8 -NoNewline
        Set-Content -Path $systemPromptFile -Value $systemPrompt -Encoding utf8 -NoNewline

        $arguments = @(
            '-p'
            '--bare'
            '--output-format', 'json'
            '--input-format', 'text'
            '--append-system-prompt-file', $systemPromptFile
            '--model', (ConvertTo-ClaudeCodeModelId -ModelId $ModelId)
            '--permission-mode', 'dontAsk'
            '--tools', (Get-ClaudeCodeAllowedTool -Tools $Tools)
            '--max-turns', [string]$Script:CLAUDE_CODE_MAX_TURNS
            '--no-session-persistence'
        )

        if ($null -ne $RequestOptions['effort'] -and -not [string]::IsNullOrWhiteSpace([string]$RequestOptions['effort'])) {
            $arguments += @('--effort', [string]$RequestOptions['effort'])
        }

        $commandResult = Invoke-RunnerCommandWithInput -FileName 'claude' -Arguments $arguments -InputText $promptText `
            -TimeoutSeconds $Script:MODEL_CALL_TIMEOUT_SECONDS
        if ($commandResult.exitCode -ne 0) {
            $errorOutput = if ($commandResult.output) { $commandResult.output.Trim() } else { 'Unknown Claude Code failure.' }
            throw "Claude Code CLI error (exit $($commandResult.exitCode)): $errorOutput"
        }

        return ConvertFrom-ClaudeCodeResponse -OutputText $commandResult.output
    } finally {
        foreach ($tempFile in @($promptFile, $systemPromptFile)) {
            if ($tempFile -and (Test-Path $tempFile)) {
                Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
