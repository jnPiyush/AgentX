# Provider API formats: part of agentic-runner.ps1, dot-sourced in order by it.

# ---------------------------------------------------------------------------
# LLM API caller -- routes to Copilot API or GitHub Models based on ApiMode
# ---------------------------------------------------------------------------

function Get-ProviderExecutionToken([string]$ProviderId, [string]$GitHubToken) {
    switch ($ProviderId) {
        'anthropic-api' {
            return Get-RunnerProviderEnvValue -Config $Script:RunnerConfig -ProviderId 'anthropic-api' -SettingName 'apiKeyEnvVar' -DefaultName 'ANTHROPIC_API_KEY'
        }
        'openai-api' {
            return Get-RunnerProviderEnvValue -Config $Script:RunnerConfig -ProviderId 'openai-api' -SettingName 'apiKeyEnvVar' -DefaultName 'OPENAI_API_KEY'
        }
        default {
            return $GitHubToken
        }
    }
}

function Resolve-ProviderApiUrl([string]$ProviderId) {
    switch ($ProviderId) {
        'anthropic-api' {
            $configured = Get-RunnerProviderConfigString -Config $Script:RunnerConfig -ProviderId 'anthropic-api' -SettingName 'baseUrl' -DefaultValue ''
            if ([string]::IsNullOrWhiteSpace($configured)) {
                $configured = Get-FrontierEnvironmentValue 'ANTHROPIC_BASE_URL'
            }

            if ([string]::IsNullOrWhiteSpace($configured)) {
                return $Script:ANTHROPIC_API_URL
            }

            return ($configured.TrimEnd('/') + '/v1/messages') -replace '/v1/messages/v1/messages$', '/v1/messages'
        }
        'openai-api' {
            $configured = Get-RunnerProviderConfigString -Config $Script:RunnerConfig -ProviderId 'openai-api' -SettingName 'baseUrl' -DefaultValue ''
            if ([string]::IsNullOrWhiteSpace($configured)) {
                $configured = Get-FrontierEnvironmentValue 'OPENAI_BASE_URL'
            }

            if ([string]::IsNullOrWhiteSpace($configured)) {
                return $Script:OPENAI_API_URL
            }

            return ($configured.TrimEnd('/') + '/chat/completions') -replace '/chat/completions/chat/completions$', '/chat/completions'
        }
        default {
            return ''
        }
    }
}

function ConvertTo-AnthropicToolSchema([array]$Tools) {
    $converted = @()
    foreach ($tool in $Tools) {
        $functionSpec = if ($tool.function) { $tool.function } else { $null }
        if (-not $functionSpec) { continue }

        $inputSchema = if ($functionSpec.parameters) { $functionSpec.parameters } else { @{ type = 'object'; properties = @{} } }
        $converted += @{
            name = [string]$functionSpec.name
            description = [string]$functionSpec.description
            input_schema = $inputSchema
        }
    }

    return @($converted)
}

function ConvertTo-AnthropicMessage([array]$Messages) {
    $systemParts = New-Object System.Collections.Generic.List[string]
    $converted = New-Object System.Collections.Generic.List[object]

    foreach ($message in $Messages) {
        $role = [string](Get-MessageFieldValue -Message $message -Name 'role')
        $content = Get-MessageFieldValue -Message $message -Name 'content'

        if ($role -eq 'system') {
            if ($content) {
                $systemParts.Add([string]$content)
            }
            continue
        }

        if ($role -eq 'tool') {
            $toolCallId = [string](Get-MessageFieldValue -Message $message -Name 'tool_call_id')
            $toolResultContent = if ($content) { [string]$content } else { '' }
            $converted.Add(@{
                role = 'user'
                content = @(
                    @{
                        type = 'tool_result'
                        tool_use_id = $toolCallId
                        content = $toolResultContent
                    }
                )
            })
            continue
        }

        if ($role -eq 'assistant') {
            $replayBlocks = @(Get-MessageFieldValue -Message $message -Name 'response_items' | Where-Object { $null -ne $_ })
            if ($replayBlocks.Count -gt 0 -and (Get-MessageReplayTransport $message) -eq 'anthropic') {
                $converted.Add(@{
                    role = 'assistant'
                    content = $replayBlocks
                })
                continue
            }

            $blocks = New-Object System.Collections.Generic.List[object]
            if ($content) {
                $blocks.Add(@{
                    type = 'text'
                    text = [string]$content
                })
            }

            # A text-only message has no tool_calls; @($null) would still iterate once.
            foreach ($toolCall in @(Get-MessageFieldValue -Message $message -Name 'tool_calls')) {
                if ($null -eq $toolCall) { continue }
                $toolArgs = @{}
                try {
                    $toolArgs = $toolCall.function.arguments | ConvertFrom-Json -AsHashtable
                } catch {
                    $toolArgs = @{}
                }

                $blocks.Add(@{
                    type = 'tool_use'
                    id = [string]$toolCall.id
                    name = [string]$toolCall.function.name
                    input = $toolArgs
                })
            }

            $converted.Add(@{
                role = 'assistant'
                content = $blocks.ToArray()
            })
            continue
        }

        $converted.Add(@{
            role = 'user'
            content = if ($content) { [string]$content } else { '' }
        })
    }

    return [PSCustomObject]@{
        system = ($systemParts -join "`n`n")
        messages = $converted.ToArray()
    }
}

function ConvertFrom-AnthropicResponse($Response) {
    $textParts = New-Object System.Collections.Generic.List[string]
    $toolCalls = New-Object System.Collections.Generic.List[object]

    foreach ($block in @($Response.content)) {
        if ($block.type -eq 'text' -and $block.text) {
            $textParts.Add([string]$block.text)
            continue
        }

        if ($block.type -eq 'tool_use') {
            $toolCalls.Add([PSCustomObject]@{
                id = [string]$block.id
                type = 'function'
                function = [PSCustomObject]@{
                    name = [string]$block.name
                    arguments = ($block.input | ConvertTo-Json -Depth 20 -Compress)
                }
            })
        }
    }

    $message = [PSCustomObject]@{
        role = 'assistant'
        content = ($textParts -join "`n`n")
        tool_calls = @($toolCalls.ToArray())
    }
    # Signed thinking blocks must be replayed unmodified before the matching tool results.
    $rawBlocks = @($Response.content | Where-Object { $null -ne $_ })
    if (@($rawBlocks | Where-Object { [string]$_.type -in @('thinking', 'redacted_thinking') }).Count -gt 0) {
        $message | Add-Member -NotePropertyName response_items -NotePropertyValue $rawBlocks
        $message | Add-Member -NotePropertyName response_items_transport -NotePropertyValue 'anthropic'
    }
    $choice = [PSCustomObject]@{
        message = $message
        finish_reason = [string]$Response.stop_reason
    }

    return [PSCustomObject]@{
        choices = @($choice)
        usage = ConvertFrom-AnthropicUsage (Get-MessageFieldValue $Response 'usage')
    }
}
